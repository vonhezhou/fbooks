import 'package:fbooks/application/audio/audio_metadata.dart';
import 'package:fbooks/application/audio/audio_publication_importer.dart';

import 'dart:io';
import 'dart:typed_data';

import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/application/library/publication_cover_store.dart';
import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:path/path.dart' as path;
import 'package:logging/logging.dart';
import 'package:uuid/uuid.dart';

final _logger = Logger('library.import');

class LocalPublicationCandidate {
  const LocalPublicationCandidate({
    required this.fileName,
    required this.location,
    this.resourceRoot,
    this.sourceLocation,
    this.contentIdentity,
    this.access,
  });

  final String fileName;
  final Uri location;
  final Uri? resourceRoot;
  final LocalPublicationAccess? access;

  // 从临时副本导入时持久化原始来源，读取文件仍使用 location。
  final Uri? sourceLocation;
  final Uri? contentIdentity;
}

// 文件选择器持有的临时访问权不持久化；多层调用可以安全地重复释放。
class LocalPublicationAccess {
  LocalPublicationAccess(this._release);

  final Future<void> Function() _release;
  Future<void>? _released;

  Future<void> release() => _released ??= _finish();

  Future<void> _finish() async {
    try {
      await _release();
    } catch (error) {
      _logger.warning(
        'Selected file access cleanup failed: ${error.runtimeType}.',
      );
    }
  }
}

abstract interface class LocalPublicationAssetWriter {
  Future<Uri> save({
    required String assetId,
    required LocalPublicationCandidate candidate,
    required PublicationFormat format,
  });
}

abstract interface class LocalDocumentFolderPicker {
  Future<LocalPublicationCandidate?> pick({
    PublicationFormat? format,
    Uri? directory,
    Uri? entry,
  });
}

abstract interface class LocalImageFolderPicker {
  Future<LocalPublicationCandidate?> pick({Uri? directory});
}

abstract interface class LocalPublicationPicker {
  Future<List<LocalPublicationCandidate>> pick();

  Future<LocalPublicationCandidate?> pickReplacement(PublicationFormat format);
}

class LocalPublicationImportResult {
  const LocalPublicationImportResult({
    required this.imported,
    required this.duplicates,
    required this.unsupported,
  });

  final List<Publication> imported;
  final List<LocalPublicationCandidate> duplicates;
  final List<LocalPublicationCandidate> unsupported;
}

class LocalPublicationImporter {
  LocalPublicationImporter(
    this._repository,
    this._managedAssetStore, {
    this.publicationFormatInspector,
    this.publicationCoverStore,
    this.assetWriter,
    this.audioImporter,
    Uuid? uuid,
  }) : _uuid = uuid ?? const Uuid();

  static const _localSource = LibrarySource(
    id: 'local-library',
    kind: LibrarySourceKind.local,
    name: 'Local library',
  );

  final PublicationRepository _repository;
  final ManagedAssetStore _managedAssetStore;
  final PublicationFormatInspector? publicationFormatInspector;
  final PublicationCoverStore? publicationCoverStore;
  final LocalPublicationAssetWriter? assetWriter;
  final Uuid _uuid;
  final AudioPublicationImporter Function()? audioImporter;

  Future<LocalPublicationImportResult> importCandidates(
    List<LocalPublicationCandidate> candidates, {
    bool groupAudioByMetadata = true,
  }) async {
    try {
      return await _importCandidates(
        candidates,
        groupAudioByMetadata: groupAudioByMetadata,
      );
    } finally {
      for (final candidate in candidates) {
        await candidate.access?.release();
      }
    }
  }

  Future<LocalPublicationImportResult> _importCandidates(
    List<LocalPublicationCandidate> candidates, {
    bool groupAudioByMetadata = true,
  }) async {
    _logger.info('Local import started: candidates=${candidates.length}.');
    final imported = <Publication>[];
    final duplicates = <LocalPublicationCandidate>[];
    final unsupported = <LocalPublicationCandidate>[];

    for (final candidate in candidates) {
      final format = PublicationFormatDetector.fromFileName(candidate.fileName);
      if (format == null) {
        unsupported.add(candidate);
        continue;
      }

      if (candidate.sourceLocation?.userInfo.isNotEmpty == true ||
          candidate.contentIdentity?.userInfo.isNotEmpty == true) {
        throw const FormatException(
          'Store credentials separately from the source URL',
        );
      }

      // 快照路径每次不同；按原来源去重，显式内容版本仍保持最高优先级。
      if (await _repository.findByAssetLocation(
            candidate.contentIdentity ??
                candidate.sourceLocation ??
                candidate.location,
          ) !=
          null) {
        duplicates.add(candidate);
        continue;
      }

      final publicationId = _uuid.v4();
      final managedAssetId = _uuid.v4();
      final managedLocations = <Uri>[];
      try {
        if (candidate.resourceRoot != null && assetWriter == null) {
          throw UnsupportedError('Folder documents require an asset writer');
        }
        final managedLocation =
            await (assetWriter?.save(
                  assetId: managedAssetId,
                  candidate: candidate,
                  format: format,
                ) ??
                _managedAssetStore.save(
                  assetId: managedAssetId,
                  fileName: candidate.fileName,
                  bytes: File.fromUri(candidate.location)
                      .openRead()
                      .map(Uint8List.fromList),
                ));
        managedLocations.add(managedLocation);
        final sourceLocation = candidate.sourceLocation ?? candidate.location;
        var publication = Publication(
          id: publicationId,
          source: _localSource,
          title: path.basenameWithoutExtension(candidate.fileName),
          format: format,
          assets: [
            if (candidate.contentIdentity case final identity?)
              PublicationAsset(
                id: _uuid.v4(),
                publicationId: publicationId,
                kind: PublicationAssetKind.importedSource,
                location: identity,
              ),
            PublicationAsset(
              id: _uuid.v4(),
              publicationId: publicationId,
              kind:
                  sourceLocation.scheme == 'http' ||
                      sourceLocation.scheme == 'https'
                  ? PublicationAssetKind.remoteAcquisition
                  : PublicationAssetKind.importedSource,
              location: sourceLocation,
              mediaType: PublicationFormatDetector.mediaTypeFor(
                format,
                fileName: candidate.fileName,
              ),
            ),
            PublicationAsset(
              id: managedAssetId,
              publicationId: publicationId,
              kind: PublicationAssetKind.managedFile,
              location: managedLocation,
              mediaType: PublicationFormatDetector.mediaTypeFor(
                format,
                fileName: candidate.fileName,
              ),
            ),
          ],
        );
        final inspection = await publicationFormatInspector?.inspect(
          format: format,
          location: managedLocation,
        );
        if (inspection?.metadata case final metadata?) {
          publication = metadata.applyTo(publication);
        }
        if (!groupAudioByMetadata && inspection is AudioPublicationInspection) {
          publication = PublicationMetadataPatch(
            title:
                inspection.audio.title ??
                path.basenameWithoutExtension(candidate.fileName),
          ).applyTo(publication);
        }
        if (inspection?.cover case final cover?) {
          final coverAsset = await publicationCoverStore?.save(
            publication: publication,
            payload: cover,
          );
          if (coverAsset != null) {
            managedLocations.add(coverAsset.location);
            publication = publicationCoverStore!.replace(
              publication,
              coverAsset,
            );
          }
        }
        var duplicate = false;
        if (audioImporter != null && inspection is AudioPublicationInspection) {
          final result = await audioImporter!().store(
            publication,
            inspection,
            groupByMetadata: groupAudioByMetadata,
          );
          publication = result.publication;
          duplicate = result.duplicate;
        } else {
          await _repository.save(publication);
        }
        // 合并或去重后的暂存主文件/封面可能未被采用，不能删除已入库资产。
        final owned = publication.assets.map((asset) => asset.location).toSet();
        for (final location in managedLocations.where(
          (location) => !owned.contains(location),
        )) {
          try {
            await _managedAssetStore.delete(location);
          } catch (error) {
            _logger.warning(
              'Unused audio import resource cleanup failed',
              error.runtimeType,
            );
          }
        }
        if (duplicate) {
          duplicates.add(candidate);
        } else {
          imported.removeWhere((book) => book.id == publication.id);
          imported.add(publication);
        }
        _logger.info('Local import completed: format=${format.name}.');
      } catch (error, stackTrace) {
        _logger.severe(
          'Local import failed: format=${format.name}, '
          'errorType=${error.runtimeType}.',
          null,
          stackTrace,
        );
        for (final managedLocation in managedLocations.reversed) {
          try {
            await _managedAssetStore.delete(managedLocation);
          } catch (cleanupError, cleanupStackTrace) {
            _logger.warning(
              'Local import cleanup failed: '
              'errorType=${cleanupError.runtimeType}.',
              null,
              cleanupStackTrace,
            );
          }
        }
        Error.throwWithStackTrace(error, stackTrace);
      }
    }

    _logger.info(
      'Local import finished: imported=${imported.length}, '
      'duplicates=${duplicates.length}, unsupported=${unsupported.length}.',
    );

    return LocalPublicationImportResult(
      imported: imported,
      duplicates: duplicates,
      unsupported: unsupported,
    );
  }
}

class PublicationFormatDetector {
  const PublicationFormatDetector._();

  static const supportedExtensions = <String>[
    'mp3',
    'm4a',
    'm4b',
    'cbz',
    'epub',
    'pdf',
    'txt',
    'mobi',
    'azw3',
    'fb2',
    'fbz',
    'zip',
    ...documentFolderExtensions,
  ];
  static const documentFolderExtensions = ['md', 'markdown', 'html', 'htm'];

  static PublicationFormat? fromFileName(String fileName) {
    if (fileName.toLowerCase().endsWith('.fb2.zip')) {
      return PublicationFormat.fb2;
    }
    return switch (path.extension(fileName).toLowerCase()) {
      '.mp3' || '.m4a' || '.m4b' => PublicationFormat.audio,
      '.cbz' => PublicationFormat.comicArchive,
      '.epub' => PublicationFormat.epub,
      '.pdf' => PublicationFormat.pdf,
      '.txt' => PublicationFormat.text,
      '.mobi' || '.azw3' => PublicationFormat.mobi,
      '.fb2' || '.fbz' => PublicationFormat.fb2,
      '.md' || '.markdown' => PublicationFormat.markdown,
      '.html' || '.htm' => PublicationFormat.html,
      _ => null,
    };
  }

  static String mediaTypeFor(PublicationFormat format, {String? fileName}) {
    return switch (format) {
      PublicationFormat.audio =>
        fileName?.toLowerCase().endsWith('.mp3') == true
            ? 'audio/mpeg'
            : 'audio/mp4',
      PublicationFormat.comicArchive => 'application/vnd.comicbook+zip',
      PublicationFormat.comicDirectory => 'application/x-comic-directory',
      PublicationFormat.epub => 'application/epub+zip',
      PublicationFormat.pdf => 'application/pdf',
      PublicationFormat.text => 'text/plain',
      PublicationFormat.mobi => 'application/x-mobipocket-ebook',
      PublicationFormat.fb2 => 'application/x-fictionbook+xml',
      PublicationFormat.markdown => 'text/markdown',
      PublicationFormat.html => 'text/html',
    };
  }

  static PublicationFormat? fromMediaType(String? mediaType) =>
      switch (mediaType?.split(';').first.trim().toLowerCase()) {
        'audio/mpeg' ||
        'audio/mp4' ||
        'audio/x-m4a' ||
        'audio/x-m4b' ||
        'audio/m4b' => PublicationFormat.audio,
        'application/vnd.comicbook+zip' ||
        'application/x-cbz' => PublicationFormat.comicArchive,
        'application/epub+zip' => PublicationFormat.epub,
        'text/markdown' => PublicationFormat.markdown,
        'text/html' || 'application/xhtml+xml' => PublicationFormat.html,
        'application/x-fictionbook+xml' ||
        'application/fb2+zip' ||
        'application/x-zip-compressed-fb2' => PublicationFormat.fb2,
        'application/x-mobipocket-ebook' ||
        'application/vnd.amazon.mobi8-ebook' => PublicationFormat.mobi,
        'application/pdf' => PublicationFormat.pdf,
        'text/plain' => PublicationFormat.text,
        _ => null,
      };

  static String _audioExtension(String? fileName, String? mediaType) {
    if (fromFileName(fileName ?? '') == PublicationFormat.audio) {
      return path.extension(fileName!).substring(1).toLowerCase();
    }
    return mediaType?.split(';').first.trim().toLowerCase() == 'audio/mpeg'
        ? 'mp3'
        : 'm4a';
  }

  static String extensionFor(
    PublicationFormat format, {
    String? mediaType,
    String? fileName,
  }) {
    return switch (format) {
      PublicationFormat.audio => _audioExtension(fileName, mediaType),
      PublicationFormat.comicArchive => 'cbz',
      PublicationFormat.epub => 'epub',
      PublicationFormat.pdf => 'pdf',
      PublicationFormat.text => 'txt',
      PublicationFormat.mobi => 'mobi',
      PublicationFormat.fb2 => 'fb2',
      PublicationFormat.markdown => 'md',
      PublicationFormat.html => 'html',
      PublicationFormat.comicDirectory => throw ArgumentError.value(
        format,
        'format',
        'is not locally supported',
      ),
    };
  }
}
