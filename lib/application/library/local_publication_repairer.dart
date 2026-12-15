import 'dart:io';
import 'dart:typed_data';

import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/publication_cover_store.dart';
import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/application/library/shared_publication_identity.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:fbooks/domain/publication/publication_version.dart';
import 'package:fbooks/application/library/publication_versions.dart';
import 'package:fbooks/domain/reading/comic_archive_file_name_encoding_repository.dart';
import 'package:logging/logging.dart';
import 'package:uuid/uuid.dart';

final _logger = Logger('library.repair');

/// Repoints a missing locally imported publication at a replacement file.
class LocalPublicationRepairer {
  LocalPublicationRepairer(
    this._repository,
    this._managedAssetStore, {
    required this.comicArchiveFileNameEncodingRepository,
    this.publicationFormatInspector,
    this.publicationCoverStore,
    this.assetWriter,
    this.sharedIdentity,
    this.versions,
    Uuid? uuid,
  }) : _uuid = uuid ?? const Uuid();

  final PublicationRepository _repository;
  final ManagedAssetStore _managedAssetStore;
  final ComicArchiveFileNameEncodingRepository
  comicArchiveFileNameEncodingRepository;
  final PublicationFormatInspector? publicationFormatInspector;
  final PublicationCoverStore? publicationCoverStore;
  final LocalPublicationAssetWriter? assetWriter;
  final SharedPublicationIdentity? sharedIdentity;
  final PublicationVersions? versions;
  final Uuid _uuid;

  Future<Publication> repair({
    required PublicationId publicationId,
    required LocalPublicationCandidate replacement,
    Uri? verifiedRemoteComic,
  }) async {
    try {
      return await _repair(
        publicationId: publicationId,
        replacement: replacement,
        verifiedRemoteComic: verifiedRemoteComic,
      );
    } finally {
      await replacement.access?.release();
    }
  }

  Future<Publication> _refreshVersionMetadata(Publication repaired) async {
    final location = repaired.assets
        .firstWhere((a) => a.kind.isReadableLocalFile)
        .location;
    final inspection = await publicationFormatInspector?.inspect(
      format: repaired.format,
      location: location,
    );
    if (inspection?.metadata case final metadata?) {
      repaired = metadata.applyTo(repaired);
    }
    final oldCovers = repaired.assets
        .where((a) => a.kind == PublicationAssetKind.coverImage)
        .toList();
    final covers = publicationCoverStore;
    PublicationAsset? newCover;
    var committed = false;
    try {
      if (covers != null) {
        if (inspection?.cover case final payload?) {
          newCover = await covers.save(publication: repaired, payload: payload);
        }
        repaired = covers.replace(repaired, newCover);
      }
      // 内容已由版本事务提交；元数据仍保持独立生命周期和用户覆盖。
      await _repository.save(repaired);
      committed = true;
      if (covers != null) {
        for (final old in oldCovers) {
          if (old.kind.isManagedByFbooks &&
              old.location != newCover?.location) {
            try {
              await _managedAssetStore.delete(old.location);
            } catch (error) {
              _logger.warning(
                'Previous generated cover cleanup remains pending: ${error.runtimeType}',
              );
            }
          }
        }
      }
      return repaired;
    } finally {
      if (!committed && newCover != null) {
        try {
          await _managedAssetStore.delete(newCover.location);
        } catch (error) {
          _logger.warning(
            'Unpublished version cover cleanup remains pending: ${error.runtimeType}',
          );
        }
      }
    }
  }

  Future<Publication> _repair({
    required PublicationId publicationId,
    required LocalPublicationCandidate replacement,
    Uri? verifiedRemoteComic,
  }) async {
    if (replacement.sourceLocation?.userInfo.isNotEmpty == true) {
      throw const FormatException(
        'Store credentials separately from the source URL',
      );
    }
    final publication = await _repository.findById(publicationId);
    if (publication == null) {
      throw StateError('Publication $publicationId was not found');
    }
    if (publication.source.kind != LibrarySourceKind.local) {
      throw ArgumentError.value(
        publicationId,
        'publicationId',
        'Only locally imported publications can be repaired',
      );
    }
    final replacementFormat = PublicationFormatDetector.fromFileName(
      replacement.fileName,
    );
    if (replacementFormat == null || replacementFormat != publication.format) {
      throw ArgumentError.value(
        replacement.fileName,
        'replacement',
        'must have the same format as the publication',
      );
    }
    final existing = await _repository.findByAssetLocation(
      replacement.location,
    );
    if (existing != null && existing.id != publication.id) {
      throw StateError(
        'The selected file already belongs to ${existing.title}',
      );
    }

    final assetIndex = publication.assets.indexWhere(
      (asset) => asset.kind.isReadableLocalFile,
    );
    final converting = verifiedRemoteComic != null;
    if (converting &&
        (assetIndex >= 0 ||
            publication.format != PublicationFormat.comicArchive ||
            verifiedRemoteComic.scheme != 'fbooks-direct' ||
            replacement.contentIdentity == null ||
            !publication.assets.any(
              (a) =>
                  a.kind == PublicationAssetKind.importedSource &&
                  a.location == verifiedRemoteComic,
            ))) {
      throw StateError('Remote comic changed');
    }
    final versionService = versions;
    if (!converting &&
        versionService != null &&
        supportsPublicationVersions(publication.format)) {
      // 文件缺失且未纳管时，无法声称保留此前原件，继续原有缺失修复。
      final current = await versionService.repository.head(publicationId);
      final readable = publication.assets
          .where((a) => a.kind.isReadableLocalFile)
          .firstOrNull;
      if (current != null ||
          readable != null && await File.fromUri(readable.location).exists()) {
        await versionService.ensureCurrent(publicationId);
        await versionService.add(
          publicationId: publicationId,
          input: replacement,
        );
        return _refreshVersionMetadata(
          (await _repository.findById(publicationId))!,
        );
      }
    }

    if (assetIndex < 0 && !converting) {
      throw StateError('Publication $publicationId has no local file asset');
    }
    final previousAsset = assetIndex < 0
        ? null
        : publication.assets[assetIndex];
    final managedAssetId = _uuid.v4();
    final managedLocations = <Uri>[];
    var committed = false;
    try {
      if (replacement.resourceRoot != null && assetWriter == null) {
        throw UnsupportedError('Folder documents require an asset writer');
      }
      final managedLocation =
          await (assetWriter?.save(
                assetId: managedAssetId,
                candidate: replacement,
                format: publication.format,
              ) ??
              _managedAssetStore.save(
                assetId: managedAssetId,
                fileName: replacement.fileName,
                bytes: File.fromUri(replacement.location)
                    .openRead()
                    .map(Uint8List.fromList),
              ));
      managedLocations.add(managedLocation);
      final inspection = await publicationFormatInspector?.inspect(
        format: publication.format,
        location: managedLocation,
      );
      final previousCoverAssets = publication.assets
          .where((asset) => asset.kind == PublicationAssetKind.coverImage)
          .toList(growable: false);
      final repairedAssets = publication.assets
          .where(
            (asset) =>
                !asset.kind.isReadableLocalFile &&
                asset.location.scheme != 'fbooks-shared' &&
                asset.location.scheme != 'fbooks-image-folder',
          )
          .toList();
      final sourceAssetIndex = repairedAssets.indexWhere(
        (asset) =>
            replacement.sourceLocation != null &&
                asset.location == replacement.sourceLocation ||
            asset.kind == PublicationAssetKind.importedSource &&
                asset.location.scheme == 'file',
      );
      final sourceAsset = PublicationAsset(
        id: sourceAssetIndex < 0
            ? _uuid.v4()
            : repairedAssets[sourceAssetIndex].id,
        publicationId: publication.id,
        kind:
            replacement.sourceLocation?.scheme == 'http' ||
                replacement.sourceLocation?.scheme == 'https'
            ? PublicationAssetKind.remoteAcquisition
            : PublicationAssetKind.importedSource,
        location: replacement.sourceLocation ?? replacement.location,
        mediaType: PublicationFormatDetector.mediaTypeFor(
          replacementFormat,
          fileName: replacement.fileName,
        ),
      );
      if (sourceAssetIndex < 0) {
        repairedAssets.add(sourceAsset);
      } else {
        repairedAssets[sourceAssetIndex] = sourceAsset;
      }
      if (replacement.contentIdentity case final identity?) {
        repairedAssets.add(
          PublicationAsset(
            id: _uuid.v4(),
            publicationId: publication.id,
            kind: PublicationAssetKind.importedSource,
            location: identity,
          ),
        );
      }
      repairedAssets.add(
        PublicationAsset(
          id: managedAssetId,
          publicationId: publication.id,
          kind: PublicationAssetKind.managedFile,
          location: managedLocation,
          mediaType: PublicationFormatDetector.mediaTypeFor(
            replacementFormat,
            fileName: replacement.fileName,
          ),
        ),
      );
      if (publication.assets.any(
        (asset) => asset.location.scheme == 'fbooks-shared',
      )) {
        final identity = await sharedIdentity?.identify(managedLocation);
        if (identity != null) {
          repairedAssets.add(
            PublicationAsset(
              id: 'shared-content-${publication.id}',
              publicationId: publication.id,
              kind: PublicationAssetKind.importedSource,
              location: identity,
            ),
          );
        }
      }
      final sourceMetadata = publication.withoutMetadataOverrides();
      var repaired = Publication(
        userMetadata: publication.userMetadata,
        publisher: sourceMetadata.publisher,
        language: sourceMetadata.language,
        identifier: sourceMetadata.identifier,
        series: sourceMetadata.series,
        seriesNumber: sourceMetadata.seriesNumber,
        id: publication.id,
        source: publication.source,
        title: sourceMetadata.title,
        authors: sourceMetadata.authors,
        format: publication.format,
        description: sourceMetadata.description,
        coverUri: publication.coverUri,
        publishedAt: sourceMetadata.publishedAt,
        tags: sourceMetadata.tags,
        assets: repairedAssets,
      );
      if (inspection?.metadata case final metadata?) {
        repaired = metadata.applyTo(repaired);
      }
      if (publicationCoverStore != null) {
        PublicationAsset? coverAsset;
        if (inspection?.cover case final cover?) {
          coverAsset = await publicationCoverStore!.save(
            publication: repaired,
            payload: cover,
          );
          managedLocations.add(coverAsset.location);
        }
        repaired = publicationCoverStore!.replace(repaired, coverAsset);
      }
      await _repository.save(repaired);
      committed = true;
      if (!converting) {
        await comicArchiveFileNameEncodingRepository.delete(publicationId);
      }
      if (previousAsset != null && previousAsset.kind.isManagedByFbooks) {
        try {
          await _managedAssetStore.delete(previousAsset.location);
        } catch (cleanupError, cleanupStackTrace) {
          _logger.warning(
            'Previous managed asset cleanup failed after repair: '
            'errorType=${cleanupError.runtimeType}.',
            null,
            cleanupStackTrace,
          );
        }
      }
      for (final previousCover in previousCoverAssets) {
        if (!previousCover.kind.isManagedByFbooks) {
          continue;
        }
        try {
          await _managedAssetStore.delete(previousCover.location);
        } catch (cleanupError, cleanupStackTrace) {
          _logger.warning(
            'Previous generated cover cleanup failed after repair: '
            'errorType=${cleanupError.runtimeType}.',
            null,
            cleanupStackTrace,
          );
        }
      }
      _logger.info('Local publication repair completed.');
      return repaired;
    } catch (error, stackTrace) {
      _logger.severe(
        'Local publication repair failed: errorType=${error.runtimeType}.',
        null,
        stackTrace,
      );
      for (final managedLocation
          in committed ? <Uri>[] : managedLocations.reversed) {
        try {
          await _managedAssetStore.delete(managedLocation);
        } catch (cleanupError, cleanupStackTrace) {
          _logger.warning(
            'Local publication repair cleanup failed: '
            'errorType=${cleanupError.runtimeType}.',
            null,
            cleanupStackTrace,
          );
        }
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
  }
}
