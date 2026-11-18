import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/reader/comic_page_index.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

class ImageFolderPicker implements LocalImageFolderPicker {
  ImageFolderPicker({
    String? operatingSystem,
    Future<String?> Function()? chooseDirectory,
    Future<Directory> Function()? temporary,
    this.channel = const MethodChannel('fbooks/document_folder'),
  }) : _os = operatingSystem ?? Platform.operatingSystem,
       _chooseDirectory =
           chooseDirectory ??
           (() => FilePicker.platform.getDirectoryPath(lockParentWindow: true)),
       _temporary = temporary ?? getTemporaryDirectory;
  final String _os;
  final Future<String?> Function() _chooseDirectory;
  final Future<Directory> Function() _temporary;
  final MethodChannel channel;

  @override
  Future<LocalPublicationCandidate?> pick({Uri? directory}) async {
    String? token;
    Uri? selected;
    String? title;
    Directory? staging;
    var retained = false;
    try {
      if (_os == 'ios' || _os == 'android') {
        final picked = await channel.invokeMapMethod<String, dynamic>('pick', {
          'mode': 'imageFolder',
          'directory': directory?.toString(),
        });
        if (picked == null) return null;
        token = picked['token'] as String;
        selected = Uri.parse(picked['directory'] as String);
        title = picked['name'] as String?;
      } else {
        final chosen = directory?.toFilePath() ?? await _chooseDirectory();
        if (chosen == null) return null;
        selected = Directory(await Directory(chosen).resolveSymbolicLinks())
            .uri;
      }
      if (_os != 'android' && selected.scheme != 'file') {
        throw const FormatException('A local image directory is required');
      }
      final root = selected.scheme == 'file'
          ? await Directory.fromUri(selected).resolveSymbolicLinks()
          : null;
      title ??= root == null ? 'Images' : path.basename(root);
      final images = <String>[];
      Future<void> scan(String relative) async {
        final List<({String name, bool directory})> children;
        if (_os == 'android') {
          final rows = await channel.invokeListMethod<dynamic>('list', {
            'token': token,
            'path': relative,
          });
          if (rows == null) {
            throw const FileSystemException('Directory is unavailable');
          }
          children = rows
              .map(
                (row) => (
                  name: (row as Map)['name'] as String,
                  directory: row['directory'] == true,
                ),
              )
              .toList();
        } else {
          children = [];
          await for (final child in Directory(
            path.join(root!, path.fromUri(Uri(path: relative))),
          ).list(followLinks: false)) {
            if (child is Link) continue;
            children.add((
              name: path.basename(child.path),
              directory: child is Directory,
            ));
          }
        }
        for (final child in children) {
          final name = child.name;
          if (name.isEmpty ||
              name == '.' ||
              name == '..' ||
              name.contains('/') ||
              name.contains('\\') ||
              name.contains('\x00')) {
            throw const FormatException('Invalid directory entry');
          }
          if (name.startsWith('.') || name == '__MACOSX') continue;
          final entry = relative.isEmpty ? name : '$relative/$name';
          if (child.directory) {
            await scan(entry);
          } else if (ComicPageIndex.fromEntryNames([entry]).isNotEmpty) {
            images.add(entry);
          }
        }
      }

      await scan('');
      if (images.isEmpty) {
        throw const FormatException('The folder contains no supported images');
      }
      images.sort();
      final names = ComicPageIndex.fromEntryNames(images)
          .map((page) => page.name)
          .toList();
      if (names.toSet().length != names.length) {
        throw const FormatException('Duplicate image path');
      }
      final temporary = staging = await (await _temporary()).createTemp(
        'fbooks-image-folder-',
      );
      final content = Directory(path.join(temporary.path, 'content'));
      await content.create();
      for (final name in names) {
        final Uint8List bytes;
        if (_os == 'android') {
          final value = await channel.invokeMethod<Uint8List>('read', {
            'token': token,
            'path': name,
          });
          if (value == null) {
            throw const FileSystemException('An image is unavailable');
          }
          bytes = value;
        } else {
          final file = File(path.join(root!, path.fromUri(Uri(path: name))));
          if (await FileSystemEntity.type(file.path, followLinks: false) !=
              FileSystemEntityType.file) {
            throw const FileSystemException('Image changed during import');
          }
          final resolved = await file.resolveSymbolicLinks();
          if (!path.isWithin(root, resolved)) {
            throw const FormatException('Image is outside the chosen folder');
          }
          bytes = await File(resolved).readAsBytes();
        }
        if (bytes.isEmpty) throw const FormatException('An image is empty');
        final target = File(
          path.join(content.path, path.fromUri(Uri(path: name))),
        );
        await target.parent.create(recursive: true);
        await target.writeAsBytes(bytes);
      }
      final stagingPath = temporary.path;
      final identity = await _packInIsolate(stagingPath, names);
      final filename = title
          .replaceAll(RegExp(r'[\x00-\x1f\\/:*?"<>|]'), '_')
          .trim();
      retained = true;
      return LocalPublicationCandidate(
        fileName: '${filename.isEmpty ? 'Images' : filename}.cbz',
        location: File(path.join(temporary.path, 'images.cbz')).uri,
        sourceLocation: selected,
        contentIdentity: Uri.parse('fbooks-image-folder://sha256/$identity'),
        access: LocalPublicationAccess(() => temporary.delete(recursive: true)),
      );
    } finally {
      try {
        if (token != null) {
          await LocalPublicationAccess(
            () => channel.invokeMethod<void>('release', token),
          ).release();
        }
      } finally {
        if (!retained && staging != null) await staging.delete(recursive: true);
      }
    }
  }
}

Future<String> _packInIsolate(String staging, List<String> names) =>
    Isolate.run(() => _pack(staging, names));

Future<String> _pack(String staging, List<String> names) async {
  final zip = ZipFileEncoder()..create(path.join(staging, 'images.cbz'));
  final fingerprints = <List<Object>>[];
  try {
    for (final name in names) {
      final file = File(
        path.join(staging, 'content', path.fromUri(Uri(path: name))),
      );
      final digest = await sha256.bind(file.openRead()).first;
      fingerprints.add([name, await file.length(), digest.toString()]);
      await zip.addFile(file, name);
    }
  } finally {
    await zip.close();
  }
  return sha256.convert(utf8.encode(jsonEncode(fingerprints))).toString();
}
