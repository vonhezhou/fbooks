import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:fbooks/data/persistence/drift_library_source_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/publication_metadata_codec.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';

class DriftPublicationRepository implements PublicationRepository {
  DriftPublicationRepository(this._database);

  final LocalDatabase _database;

  @override
  Future<void> delete(PublicationId id) async {
    await _database.transaction(() async {
      for (final table in [
        'stored_annotation_version_bindings',
        'stored_version_progresses',
        'stored_publication_version_heads',
        'stored_publication_versions',
        'stored_publication_version_operations',
      ]) {
        await _database.customStatement(
          'DELETE FROM $table WHERE publication_id = ?',
          [id],
        );
      }
      await (_database.delete(
        _database.storedAudioTracks,
      )..where((row) => row.publicationId.equals(id))).go();
      await (_database.delete(
        _database.storedReadingSessions,
      )..where((row) => row.publicationId.equals(id))).go();
      await (_database.delete(
        _database.storedReadingAnnotations,
      )..where((entry) => entry.publicationId.equals(id))).go();
      await (_database.delete(
        _database.storedReadingBookmarks,
      )..where((entry) => entry.publicationId.equals(id))).go();
      await (_database.delete(
        _database.storedCollectionPublications,
      )..where((entry) => entry.publicationId.equals(id))).go();
      await (_database.delete(
        _database.storedReadingProgresses,
      )..where((progress) => progress.publicationId.equals(id))).go();
      await (_database.delete(
        _database.storedPublicationAssets,
      )..where((asset) => asset.publicationId.equals(id))).go();
      await (_database.delete(
        _database.storedPublications,
      )..where((publication) => publication.id.equals(id))).go();
    });
  }

  @override
  Future<Publication?> findById(PublicationId id) async {
    final publication = await (_database.select(
      _database.storedPublications,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (publication == null) {
      return null;
    }

    return _loadDomainPublication(publication);
  }

  @override
  Future<Publication?> findByAssetLocation(Uri location) async {
    final asset =
        await (_database.select(_database.storedPublicationAssets)
              ..where((row) => row.location.equals(location.toString()))
              ..limit(1))
            .getSingleOrNull();
    return asset == null ? null : findById(asset.publicationId);
  }

  @override
  Future<List<Publication>> listPublications() async {
    final publications = await _database
        .select(_database.storedPublications)
        .get();
    return _toDomainList(publications);
  }

  @override
  Future<void> save(Publication publication) async {
    await _database.transaction(() async {
      final existing = await (_database.select(
        _database.storedPublications,
      )..where((row) => row.id.equals(publication.id))).getSingleOrNull();
      final now = DateTime.now();
      final sourceMetadata = publication.withoutMetadataOverrides();
      if (publication.source.kind == LibrarySourceKind.plugin) {
        final configured =
            await (_database.select(_database.storedLibrarySources)
                  ..where((row) => row.id.equals(publication.source.id)))
                .getSingleOrNull();
        if (configured?.kind != LibrarySourceKind.plugin.name) {
          throw StateError('Plugin source removed');
        }
      } else {
        await DriftLibrarySourceRepository(_database).save(publication.source);
      }

      await _database
          .into(_database.storedPublications)
          .insertOnConflictUpdate(
            StoredPublicationsCompanion.insert(
              id: publication.id,
              sourceId: publication.source.id,
              title: sourceMetadata.title,
              authorsJson: Value(jsonEncode(sourceMetadata.authors)),
              format: publication.format.name,
              description: Value(sourceMetadata.description),
              coverUri: Value(publication.coverUri?.toString()),
              publishedAt: Value(sourceMetadata.publishedAt),
              tagsJson: Value(jsonEncode(sourceMetadata.tags)),
              metadataJson: Value(
                PublicationMetadataCodec.encodeSource(sourceMetadata),
              ),
              userMetadataJson: existing == null
                  ? Value(
                      PublicationMetadataCodec.encode(publication.userMetadata),
                    )
                  : const Value.absent(),
              createdAt: existing?.createdAt ?? publication.addedAt ?? now,
              updatedAt: now,
            ),
          );

      final previousPrimaryIds = publication.format == PublicationFormat.audio
          ? (await (_database.select(_database.storedPublicationAssets)..where(
                      (row) =>
                          row.publicationId.equals(publication.id) &
                          row.kind.equals(
                            PublicationAssetKind.managedFile.name,
                          ),
                    ))
                    .get())
                .map((row) => row.id)
                .toList()
          : const <String>[];
      // 音轨拥有独立生命周期，旧的书籍编辑快照保留当前音频资源。
      final audioAssets =
          await (_database.select(_database.storedPublicationAssets)..where(
                (row) =>
                    row.publicationId.equals(publication.id) &
                    row.kind.equals(PublicationAssetKind.managedAudio.name),
              ))
              .get();
      final assets = {
        for (final asset in publication.assets)
          if (asset.kind != PublicationAssetKind.managedAudio) asset.id: asset,
        for (final row in audioAssets)
          row.id: PublicationAsset(
            id: row.id,
            publicationId: row.publicationId,
            kind: PublicationAssetKind.managedAudio,
            location: Uri.parse(row.location),
            mediaType: row.mediaType,
          ),
      };
      // 元数据编辑可能携带旧资产快照，版本原件只允许由版本事务切换。
      final head =
          await (_database.select(_database.storedPublicationVersionHeads)
                ..where((h) => h.publicationId.equals(publication.id)))
              .getSingleOrNull();
      if (head != null) {
        final version = await (_database.select(
          _database.storedPublicationVersions,
        )..where((v) => v.id.equals(head.versionId))).getSingle();
        assets.removeWhere((_, a) => a.kind.isReadableLocalFile);
        if (version.location != null) {
          assets['version-${version.id}'] = PublicationAsset(
            id: 'version-${version.id}',
            publicationId: publication.id,
            kind: PublicationAssetKind.managedFile,
            location: Uri.parse(version.location!),
          );
        }
      }
      await (_database.delete(
        _database.storedPublicationAssets,
      )..where((asset) => asset.publicationId.equals(publication.id))).go();
      await _database.batch((batch) {
        for (final asset in assets.values) {
          if (asset.publicationId != publication.id) {
            throw ArgumentError.value(
              asset.publicationId,
              'asset.publicationId',
              'must match the publication id',
            );
          }
          batch.insert(
            _database.storedPublicationAssets,
            StoredPublicationAssetsCompanion.insert(
              id: asset.id,
              publicationId: asset.publicationId,
              kind: asset.kind.name,
              location: asset.location.toString(),
              mediaType: Value(asset.mediaType),
              createdAt: DateTime.now(),
            ),
          );
        }
      });
      final primary = assets.values
          .where((asset) => asset.kind == PublicationAssetKind.managedFile)
          .firstOrNull;
      if (primary != null && previousPrimaryIds.isNotEmpty) {
        await (_database.update(_database.storedAudioTracks)..where(
              (row) =>
                  row.publicationId.equals(publication.id) &
                  row.assetId.isIn(previousPrimaryIds),
            ))
            .write(
              StoredAudioTracksCompanion(
                assetId: Value(primary.id),
                // 书名与主音轨标题独立；保存书籍不能把章节音轨重命名。
              ),
            );
      }
    });
  }

  @override
  Stream<List<Publication>> watchPublications() {
    return _database
        .select(_database.storedPublications)
        .watch()
        .asyncMap(_toDomainList);
  }

  Future<List<Publication>> _toDomainList(
    List<StoredPublication> publications,
  ) async {
    final sourceRows = await _database
        .select(_database.storedLibrarySources)
        .get();
    final assetRows = await _database
        .select(_database.storedPublicationAssets)
        .get();
    final progressRows = await _database
        .select(_database.storedReadingProgresses)
        .get();
    final sourceById = {for (final source in sourceRows) source.id: source};
    final assetsByPublicationId = <String, List<StoredPublicationAsset>>{};
    final lastReadAtByPublicationId = {
      for (final progress in progressRows)
        progress.publicationId: progress.updatedAt,
    };
    for (final asset in assetRows) {
      assetsByPublicationId
          .putIfAbsent(asset.publicationId, () => [])
          .add(asset);
    }
    return publications
        .map(
          (publication) => _toPublication(
            publication,
            source: sourceById[publication.sourceId],
            assets: assetsByPublicationId[publication.id] ?? const [],
            lastReadAt: lastReadAtByPublicationId[publication.id],
          ),
        )
        .toList(growable: false);
  }

  Future<Publication> _loadDomainPublication(
    StoredPublication publication,
  ) async {
    final source = await (_database.select(
      _database.storedLibrarySources,
    )..where((row) => row.id.equals(publication.sourceId))).getSingle();
    final assets = await (_database.select(
      _database.storedPublicationAssets,
    )..where((row) => row.publicationId.equals(publication.id))).get();
    final progress =
        await (_database.select(_database.storedReadingProgresses)
              ..where((row) => row.publicationId.equals(publication.id)))
            .getSingleOrNull();
    return _toPublication(
      publication,
      source: source,
      assets: assets,
      lastReadAt: progress?.updatedAt,
    );
  }

  Publication _toPublication(
    StoredPublication publication, {
    required StoredLibrarySource? source,
    required List<StoredPublicationAsset> assets,
    DateTime? lastReadAt,
  }) {
    if (source == null) {
      throw StateError('Publication ${publication.id} has no library source');
    }

    final authors = (jsonDecode(publication.authorsJson) as List<Object?>)
        .whereType<String>()
        .toList(growable: false);
    final extra = PublicationMetadataCodec.decodeSource(
      publication.metadataJson,
    );
    return Publication(
      userMetadata: PublicationMetadataCodec.decode(
        publication.userMetadataJson,
      ),
      publisher: extra['publisher'],
      language: extra['language'],
      identifier: extra['identifier'],
      series: extra['series'],
      seriesNumber: extra['seriesNumber'],
      id: publication.id,
      source: LibrarySource(
        id: source.id,
        kind: LibrarySourceKind.values.byName(source.kind),
        name: source.name,
        pluginManifest: source.pluginManifest,
        endpoint: source.endpoint == null ? null : Uri.parse(source.endpoint!),
      ),
      title: publication.title,
      authors: authors,
      format: PublicationFormat.values.byName(publication.format),
      description: publication.description,
      coverUri: publication.coverUri == null
          ? null
          : Uri.parse(publication.coverUri!),
      publishedAt: publication.publishedAt,
      tags: (jsonDecode(publication.tagsJson) as List<Object?>)
          .whereType<String>()
          .toList(growable: false),
      assets: assets
          .map(
            (asset) => PublicationAsset(
              id: asset.id,
              publicationId: asset.publicationId,
              kind: PublicationAssetKind.values.byName(asset.kind),
              location: Uri.parse(asset.location),
              mediaType: asset.mediaType,
            ),
          )
          .toList(growable: false),
      addedAt: publication.createdAt,
      lastReadAt: lastReadAt,
    );
  }
}
