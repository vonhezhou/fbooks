import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:fbooks/application/library/publication_file_actions.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/data/reader/local_document_bundle.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

final _logger = Logger('library.file_export');

String _safeName(String title) {
  final cleaned = title
      .replaceAll(RegExp(r'[\x00-\x1f\x7f\\/:*?"<>|]'), '_')
      .trim()
      .replaceAll(RegExp(r'[. ]+$'), '');
  return 'book-${String.fromCharCodes(cleaned.runes.take(70))}';
}

String _extension(PublicationFormat format, String file) {
  final original = path.extension(file).toLowerCase();
  return switch (format) {
    PublicationFormat.comicArchive => '.cbz',
    PublicationFormat.epub => '.epub',
    PublicationFormat.pdf => '.pdf',
    PublicationFormat.text => '.txt',
    PublicationFormat.markdown => '.md',
    PublicationFormat.html => '.html',
    PublicationFormat.fb2 => original == '.zip' ? '.fb2.zip' : '.fb2',
    PublicationFormat.mobi =>
      ['.mobi', '.azw', '.azw3'].contains(original) ? original : '.mobi',
    PublicationFormat.audio =>
      ['.mp3', '.m4a', '.m4b'].contains(original)
          ? original
          : throw const FormatException('Unknown audio file extension'),
    PublicationFormat.comicDirectory => throw UnsupportedError(
      'Comic directories must be imported first',
    ),
  };
}

class LocalPublicationFileExporter implements PublicationFileExporter {
  LocalPublicationFileExporter({
    Future<Directory> Function()? directory,
    DateTime Function()? now,
  }) : _directory = directory ?? _defaultDirectory,
       _now = now ?? DateTime.now;
  final Future<Directory> Function() _directory;
  final DateTime Function() _now;
  final _active = <String>{};
  static Future<Directory> _defaultDirectory() async => Directory(
    path.join((await getTemporaryDirectory()).path, 'fbooks-publication-share'),
  );

  Future<void> _prune(Directory root) async {
    await for (final entity in root.list(followLinks: false)) {
      if (entity is! Directory ||
          _active.contains(entity.path) ||
          !path.basename(entity.path).startsWith('request-')) {
        continue;
      }
      final marker = File(path.join(entity.path, 'created.txt'));
      try {
        if (await FileSystemEntity.type(marker.path, followLinks: false) !=
            FileSystemEntityType.file) {
          continue;
        }
        final created = DateTime.tryParse(await marker.readAsString());
        if (created != null &&
            _now().difference(created) > const Duration(days: 7)) {
          await entity.delete(recursive: true);
        }
      } on FileSystemException catch (error) {
        _logger.warning('Share cache cleanup failed: ${error.runtimeType}.');
      }
    }
  }

  List<Uri> _locations(Publication book, List<AudioTrack> tracks) {
    if (book.format == PublicationFormat.audio && tracks.isNotEmpty) {
      return tracks.map((track) {
        if (track.location == null) {
          throw const FileSystemException('An audio track is unavailable');
        }
        return track.location!;
      }).toList();
    }
    final primary = book.assets
        .where((asset) => asset.kind.isReadableLocalFile)
        .firstOrNull;
    if (primary == null) {
      throw const FileSystemException('No local publication file is available');
    }
    return [primary.location];
  }

  Future<File> _file(Uri location) async {
    if (location.scheme != 'file') {
      throw const FileSystemException('A local file is required');
    }
    final original = File.fromUri(location);
    if (!await original.exists()) {
      throw const FileSystemException('The local file is missing');
    }
    final resolved = File(await original.resolveSymbolicLinks());
    if (await FileSystemEntity.type(resolved.path) !=
        FileSystemEntityType.file) {
      throw const FileSystemException('A regular file is required');
    }
    return resolved;
  }

  @override
  Future<Uri> resolveForReveal(
    Publication publication,
    List<AudioTrack> tracks,
  ) async {
    // 多轨有声书定位首轨；不以导入来源或封面替代缺失的主文件。
    final locations =
        publication.format == PublicationFormat.audio && tracks.isNotEmpty
        ? [
            tracks.first.location ??
                (throw const FileSystemException(
                  'The first audio track is unavailable',
                )),
          ]
        : _locations(publication, tracks);
    return (await _file(locations.first)).uri;
  }

  Future<void> _discard(Directory directory) async {
    try {
      if (await directory.exists()) await directory.delete(recursive: true);
    } on FileSystemException catch (error) {
      _logger.warning('Share cache cleanup failed: ${error.runtimeType}.');
    }
  }

  @override
  Future<PreparedPublicationExport> prepare(
    Publication publication,
    List<AudioTrack> tracks,
    PublicationExportKind kind,
  ) async {
    final root = await _directory();
    await root.create(recursive: true);
    await _prune(root);
    final staging = await root.createTemp('request-');
    _active.add(staging.path);
    try {
      await File(path.join(staging.path, 'created.txt'))
          .writeAsString(_now().toUtc().toIso8601String());
      final base = _safeName(publication.title);
      late File output;
      late String mime;
      if (kind == PublicationExportKind.metadata) {
        output = File(path.join(staging.path, '$base.metadata.json'));
        mime = 'application/json';
        await output.writeAsString(
          const JsonEncoder.withIndent('  ').convert({
            'version': 1,
            'title': publication.title,
            'authors': publication.authors,
            'format': publication.format.name,
            'description': publication.description,
            'publishedAt': publication.publishedAt?.toIso8601String(),
            'tags': publication.tags,
            'publisher': publication.publisher,
            'language': publication.language,
            'identifier': publication.identifier,
            'series': publication.series,
            'seriesNumber': publication.seriesNumber,
            'rating': publication.rating,
          }),
        );
      } else {
        final locations = _locations(publication, tracks);
        final files = <File>[];
        for (final location in locations) {
          files.add(await _file(location));
        }
        final inputs = files.map((file) => file.path).toList();
        if (files.length > 1) {
          output = File(path.join(staging.path, '$base.zip'));
          mime = 'application/zip';
          final target = output.path;
          await Isolate.run(() async {
            final zip = ZipFileEncoder()..create(target);
            try {
              for (var i = 0; i < inputs.length; i++) {
                final ext = _extension(PublicationFormat.audio, inputs[i]);
                await zip.addFile(
                  File(inputs[i]),
                  '${(i + 1).toString().padLeft(3, '0')}$ext',
                );
              }
            } finally {
              await zip.close();
            }
          });
        } else {
          final input = files.single;
          final document =
              publication.format == PublicationFormat.markdown ||
              publication.format == PublicationFormat.html;
          final header = await input.open();
          late List<int> magic;
          try {
            magic = await header.read(4);
          } finally {
            await header.close();
          }
          final bundled =
              document &&
              magic.length == 4 &&
              magic[0] == 0x50 &&
              magic[1] == 0x4b &&
              magic[2] == 3 &&
              magic[3] == 4;
          if (bundled) {
            output = File(path.join(staging.path, '$base.zip'));
            mime = 'application/zip';
            final target = output.path;
            final source = input.path;
            final markdown = publication.format == PublicationFormat.markdown;
            await Isolate.run(() async {
              final decoded = decodeLocalDocumentBundle(
                await File(source).readAsBytes(),
                isMarkdown: markdown,
              );
              final zip = Archive();
              for (final entry in decoded.files.entries) {
                zip.addFile(
                  ArchiveFile(entry.key, entry.value.length, entry.value),
                );
              }
              try {
                await File(target).writeAsBytes(ZipEncoder().encode(zip));
              } finally {
                zip.clear();
              }
            });
          } else {
            final extension = _extension(publication.format, input.path);
            output = await input.copy(
              path.join(staging.path, '$base$extension'),
            );
            mime =
                publication.format == PublicationFormat.fb2 &&
                    extension == '.fb2.zip'
                ? 'application/fb2+zip'
                : PublicationFormatDetector.mediaTypeFor(
                    publication.format,
                    fileName: output.path,
                  );
          }
        }
      }
      return PreparedPublicationExport(
        location: output.uri,
        fileName: path.basename(output.path),
        mimeType: mime,
        release: (retain) async {
          _active.remove(staging.path);
          if (!retain) await _discard(staging);
        },
      );
    } catch (_) {
      _active.remove(staging.path);
      await _discard(staging);
      rethrow;
    }
  }
}
