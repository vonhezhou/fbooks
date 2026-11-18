import 'dart:io';
import 'dart:typed_data';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:crypto/crypto.dart';
import 'package:fbooks/application/library/local_publication_drop_importer.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as path;

final _logger = Logger('library.desktop_drop');

class DesktopPublicationDropImporter implements LocalPublicationDropImporter {
  DesktopPublicationDropImporter(
    this.importer,
    this.folderPicker, {
    Future<bool> Function(Uint8List)? startAccess,
    Future<bool> Function(Uint8List)? stopAccess,
  }) : _startAccess =
           startAccess ??
           ((bookmark) => DesktopDrop.instance
               .startAccessingSecurityScopedResource(bookmark: bookmark)),
       _stopAccess =
           stopAccess ??
           ((bookmark) => DesktopDrop.instance
               .stopAccessingSecurityScopedResource(bookmark: bookmark));

  final LocalPublicationImporter importer;
  final LocalDocumentFolderPicker folderPicker;
  final Future<bool> Function(Uint8List) _startAccess;
  final Future<bool> Function(Uint8List) _stopAccess;

  @override
  Future<LocalPublicationImportResult?> import(
    List<LocalPublicationDrop> drops,
  ) async {
    final imported = <Publication>[];
    final duplicates = <LocalPublicationCandidate>[];
    final unsupported = <LocalPublicationCandidate>[];
    for (final drop in drops) {
      final bookmark = drop.appleBookmark;
      final scoped = bookmark != null && bookmark.isNotEmpty;
      if (scoped && !await _startAccess(bookmark)) {
        throw const FileSystemException('Unable to access dropped item');
      }
      LocalPublicationCandidate? selected;
      try {
        final location = drop.location;
        if (location.scheme != 'file') {
          throw const FormatException('Dropped item must be a local file');
        }
        final filePath = location.toFilePath();
        final type = await FileSystemEntity.type(filePath);
        if (type != FileSystemEntityType.file &&
            type != FileSystemEntityType.directory) {
          throw const FileSystemException('Dropped item is unavailable');
        }
        final format = PublicationFormatDetector.fromFileName(filePath);
        final LocalPublicationCandidate? candidate;
        if (type == FileSystemEntityType.directory) {
          candidate = await folderPicker.pick(directory: location);
        } else if (format == PublicationFormat.markdown ||
            format == PublicationFormat.html) {
          // 文档文件已确定入口，仍由用户选定资源目录以授予完整访问权限。
          candidate = await folderPicker.pick(
            format: format,
            entry: drop.fromShare ? null : location,
          );
          selected = candidate;
          if (drop.fromShare && candidate != null) {
            // 分享复制改变了入口路径，重新选择原资源目录及入口并核对内容。
            final shared = await sha256
                .bind(File.fromUri(location).openRead())
                .first;
            final selected = await sha256
                .bind(File.fromUri(candidate.location).openRead())
                .first;
            if (shared != selected) {
              throw const FormatException(
                'Select the shared document within its resource folder',
              );
            }
          }
        } else {
          candidate = LocalPublicationCandidate(
            fileName: path.basename(filePath),
            location: location,
            sourceLocation: drop.sourceLocation,
          );
        }
        selected = candidate;
        if (candidate == null) continue;
        final result = await importer.importCandidates([candidate]);
        imported.addAll(result.imported);
        duplicates.addAll(result.duplicates);
        unsupported.addAll(result.unsupported);
      } finally {
        await selected?.access?.release();
        if (scoped) {
          try {
            await _stopAccess(bookmark);
          } catch (error) {
            _logger.warning(
              'Dropped item access cleanup failed: ${error.runtimeType}.',
            );
          }
        }
      }
    }
    if (imported.isEmpty && duplicates.isEmpty && unsupported.isEmpty) {
      return null;
    }
    return LocalPublicationImportResult(
      imported: imported,
      duplicates: duplicates,
      unsupported: unsupported,
    );
  }
}
