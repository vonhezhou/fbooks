import 'dart:io';

import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/data/reader/local_document_bundle.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

class AndroidDocumentFolderPicker implements LocalDocumentFolderPicker {
  AndroidDocumentFolderPicker({
    this.channel = const MethodChannel('fbooks/document_folder'),
    Future<Directory> Function()? temporary,
  }) : _temporary = temporary ?? getTemporaryDirectory;

  final MethodChannel channel;
  final Future<Directory> Function() _temporary;

  @override
  Future<LocalPublicationCandidate?> pick({
    PublicationFormat? format,
    Uri? directory,
    Uri? entry,
  }) async {
    final selection = await channel.invokeMapMethod<String, dynamic>('pick', {
      'extensions': PublicationFormatDetector.documentFolderExtensions
          .where(
            (extension) =>
                format == null ||
                PublicationFormatDetector.fromFileName('entry.$extension') ==
                    format,
          )
          .toList(),
    });
    if (selection == null) return null;
    final token = selection['token'] as String;
    final scope = LocalPublicationAccess(
      () => channel.invokeMethod<void>('release', token),
    );
    Directory? staging;
    var retained = false;
    try {
      final name = selection['entry'] as String;
      final detected = PublicationFormatDetector.fromFileName(name);
      if (path.posix.isAbsolute(name) ||
          path.posix.normalize(name) != name ||
          name.startsWith('../') ||
          name.contains('\\') ||
          detected != PublicationFormat.markdown &&
              detected != PublicationFormat.html ||
          format != null && detected != format) {
        throw const FormatException(
          'Choose an entry document within the selected directory',
        );
      }
      final root = staging = await (await _temporary()).createTemp(
        'fbooks-android-document-',
      );
      Future<Uint8List?> read(String relative) => channel
          .invokeMethod<Uint8List>('read', {'token': token, 'path': relative});
      // 建立本地入口仅供既有边界检查；内容和相对资源均经同一 SAF 授权读取。
      final localEntry = File(
        path.join(root.path, path.fromUri(Uri(path: name))),
      );
      await localEntry.parent.create(recursive: true);
      await localEntry.create();
      final bundle = await createLocalDocumentBundle(
        rootPath: root.path,
        entryPath: localEntry.path,
        temporaryPath: path.join(root.path, 'bundle'),
        readResource: read,
      );
      retained = true;
      return LocalPublicationCandidate(
        fileName: path.posix.basename(name),
        location: File(bundle).uri,
        sourceLocation: Uri.parse(selection['source'] as String),
        access: LocalPublicationAccess(() => root.delete(recursive: true)),
      );
    } finally {
      try {
        await scope.release();
      } finally {
        if (!retained && staging != null) await staging.delete(recursive: true);
      }
    }
  }
}
