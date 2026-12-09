import 'package:drift/drift.dart';
import 'package:fbooks/data/audio/drift_audio_track_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_metadata_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/audio/audio_organization_repository.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_metadata.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

class DriftAudioOrganizationRepository implements AudioOrganizationRepository {
  const DriftAudioOrganizationRepository(this.database);
  final LocalDatabase database;

  @override
  Future<void> reorder(String publicationId, List<String> orderedTrackIds) =>
      database.transaction(() async {
        final tracks = DriftAudioTrackRepository(database);
        final current = await tracks.list(publicationId);
        if (current.isEmpty ||
            orderedTrackIds.toSet().length != current.length ||
            orderedTrackIds.length != current.length ||
            !current.every((t) => orderedTrackIds.contains(t.id))) {
          throw const AudioOrganizationConflict();
        }
        await _order(orderedTrackIds);
        await _refresh(publicationId);
      });

  Future<void> _order(List<String> ids) async {
    for (var i = 0; i < ids.length; i++) {
      await (database.update(database.storedAudioTracks)
            ..where((row) => row.id.equals(ids[i])))
          .write(StoredAudioTracksCompanion(sortIndex: Value(i)));
    }
  }

  @override
  Future<void> move({
    required String sourceId,
    required String targetId,
    required List<String> trackIds,
  }) => database.transaction(() async {
    final books = DriftPublicationRepository(database);
    final tracks = DriftAudioTrackRepository(database);
    final source = await books.findById(sourceId);
    final target = await books.findById(targetId);
    if (sourceId == targetId ||
        source?.format != PublicationFormat.audio ||
        target?.format != PublicationFormat.audio ||
        trackIds.isEmpty ||
        trackIds.toSet().length != trackIds.length) {
      throw const AudioOrganizationConflict();
    }
    final all = await tracks.list(sourceId);
    final selected = all.where((t) => trackIds.contains(t.id)).toList();
    final remaining = all.where((t) => !trackIds.contains(t.id)).toList();
    final destination = await tracks.list(targetId);
    if (selected.length != trackIds.length ||
        !all.any((t) => t.isPrimary) ||
        !destination.any((t) => t.isPrimary) ||
        selected.any(
          (t) =>
              t.assetId == null ||
              t.location == null ||
              destination.any((d) => d.revision == t.revision),
        )) {
      throw const AudioOrganizationConflict();
    }
    final sourceProgress = await DriftReadingProgressRepository(database)
        .load(sourceId);
    final targetProgress = await DriftReadingProgressRepository(database)
        .load(targetId);
    final movedAssetIds = selected.map((t) => t.assetId!).toSet();
    final movedSources = selected
        .map((t) => t.sourceLocation)
        .whereType<Uri>()
        .toSet();
    // 主文件移走时保留同一音轨身份，将下一条现有音轨提升为主文件。
    for (final asset in source!.assets) {
      if (remaining.isEmpty ||
          movedAssetIds.contains(asset.id) ||
          (asset.kind == PublicationAssetKind.importedSource &&
              movedSources.contains(asset.location))) {
        await (database.update(
          database.storedPublicationAssets,
        )..where((row) => row.id.equals(asset.id))).write(
          StoredPublicationAssetsCompanion(
            publicationId: Value(targetId),
            kind: asset.kind.isReadableLocalFile
                ? Value(PublicationAssetKind.managedAudio.name)
                : const Value.absent(),
          ),
        );
      }
    }
    await (database.update(database.storedAudioTracks)
          ..where((row) => row.id.isIn(trackIds)))
        .write(StoredAudioTracksCompanion(publicationId: Value(targetId)));
    await _order([
      ...destination.map((t) => t.id),
      ...selected.map((t) => t.id),
    ]);
    if (remaining.isNotEmpty) {
      if (selected.any((t) => t.isPrimary)) {
        final promoted = remaining.first;
        if (promoted.assetId == null || promoted.location == null) {
          throw const AudioOrganizationConflict();
        }
        await (database.update(
          database.storedPublicationAssets,
        )..where((row) => row.id.equals(promoted.assetId!))).write(
          StoredPublicationAssetsCompanion(
            kind: Value(PublicationAssetKind.managedFile.name),
          ),
        );
      }
      await _order(remaining.map((t) => t.id).toList());
      await _keepIdentity(source);
      await _refresh(sourceId);
    } else {
      // 整本归并时转移阅读历史和书单关系，再移除空壳；不删除任何物理文件。
      await (database.update(
        database.storedReadingSessions,
      )..where((r) => r.publicationId.equals(sourceId))).write(
        StoredReadingSessionsCompanion(publicationId: Value(targetId)),
      );
      await (database.update(
        database.storedReadingBookmarks,
      )..where((r) => r.publicationId.equals(sourceId))).write(
        StoredReadingBookmarksCompanion(publicationId: Value(targetId)),
      );
      await (database.update(
        database.storedReadingAnnotations,
      )..where((r) => r.publicationId.equals(sourceId))).write(
        StoredReadingAnnotationsCompanion(publicationId: Value(targetId)),
      );
      final memberships = await (database.select(
        database.storedCollectionPublications,
      )..where((r) => r.publicationId.equals(sourceId))).get();
      for (final row in memberships) {
        await database
            .into(database.storedCollectionPublications)
            .insert(
              StoredCollectionPublicationsCompanion.insert(
                collectionId: row.collectionId,
                publicationId: targetId,
                createdAt: row.createdAt,
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
      await books.delete(sourceId);
    }
    // 归并时保留目标原有托管封面的优先级，源封面仍作为托管资产保留。
    final preferredCover = target!.assets
        .where((a) => a.kind == PublicationAssetKind.coverImage)
        .firstOrNull;
    if (preferredCover != null) {
      await (database.update(
        database.storedPublications,
      )..where((row) => row.id.equals(targetId))).write(
        StoredPublicationsCompanion(
          coverUri: Value(preferredCover.location.toString()),
        ),
      );
    }
    await _keepIdentity(target);
    await _refresh(
      targetId,
      preferred: targetProgress?.locator is AudioLocator
          ? (targetProgress!.locator as AudioLocator).trackId
          : sourceProgress?.locator is AudioLocator
          ? (sourceProgress!.locator as AudioLocator).trackId
          : null,
    );
  });

  Future<void> _keepIdentity(Publication book) =>
      DriftPublicationMetadataRepository(database).save(
        publicationId: book.id,
        expected: book.userMetadata,
        updated: PublicationMetadataOverrides(
          rating: book.userMetadata.rating,
          values: {
            ...book.userMetadata.values,
            PublicationMetadataField.title: book.title,
            PublicationMetadataField.authors: book.authors,
            PublicationMetadataField.series: book.series,
            PublicationMetadataField.seriesNumber: book.seriesNumber,
          },
        ),
      );

  Future<void> _refresh(String id, {String? preferred}) async {
    final tracks = DriftAudioTrackRepository(database);
    final all = await tracks.list(id);
    if (all.isEmpty) return;
    final selected =
        all.where((t) => t.id == preferred).firstOrNull ??
        await tracks.resumeTrack(id) ??
        all.first;
    await tracks.saveProgress(
      selected.id,
      revision: selected.revision,
      position: selected.position,
      duration: selected.duration,
      rate: selected.rate,
    );
  }
}
