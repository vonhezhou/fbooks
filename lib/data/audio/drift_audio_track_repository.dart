import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:drift/drift.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';

class DriftAudioTrackRepository implements AudioTrackRepository {
  DriftAudioTrackRepository(this.database);
  final LocalDatabase database;

  JoinedSelectStatement<HasResultSet, dynamic> _query({
    String? publicationId,
    String? id,
  }) {
    final tracks = database.storedAudioTracks;
    final assets = database.storedPublicationAssets;
    final query = database.select(tracks).join([
      leftOuterJoin(assets, assets.id.equalsExp(tracks.assetId)),
      innerJoin(
        database.storedPublications,
        database.storedPublications.id.equalsExp(tracks.publicationId),
      ),
    ]);
    if (publicationId != null) {
      query.where(tracks.publicationId.equals(publicationId));
    }
    if (id != null) query.where(tracks.id.equals(id));
    query.orderBy([
      OrderingTerm.asc(tracks.sortIndex),
      OrderingTerm.asc(tracks.id),
    ]);
    return query;
  }

  AudioTrack _decode(TypedResult result) {
    final row = result.readTable(database.storedAudioTracks);
    final asset = result.readTableOrNull(database.storedPublicationAssets);
    return AudioTrack(
      id: row.id,
      publicationId: row.publicationId,
      title: row.title,
      location:
          asset?.kind == PublicationAssetKind.managedAudio.name ||
              (asset?.kind == PublicationAssetKind.managedFile.name &&
                  result.readTable(database.storedPublications).format ==
                      PublicationFormat.audio.name)
          ? Uri.parse(asset!.location)
          : null,
      sourceLocation: row.sourceLocation == null
          ? null
          : Uri.parse(row.sourceLocation!),
      revision: row.revision,
      assetId: row.assetId,
      isPrimary: asset?.kind == PublicationAssetKind.managedFile.name,
      order: row.sortIndex,
      duration: Duration(milliseconds: row.durationMs),
      position: Duration(milliseconds: row.positionMs),
      rate: row.rate,
    );
  }

  @override
  Future<List<AudioTrack>> list(String publicationId) async =>
      (await _query(publicationId: publicationId).get()).map(_decode).toList();
  @override
  Stream<List<AudioTrack>> watch(String publicationId) =>
      _query(publicationId: publicationId)
          .watch()
          .map((rows) => rows.map(_decode).toList());
  @override
  Future<AudioTrack?> find(String id) async {
    final result = await _query(id: id).getSingleOrNull();
    return result == null ? null : _decode(result);
  }

  @override
  Future<AudioTrack?> resumeTrack(String publicationId) async {
    final progress = await DriftReadingProgressRepository(database)
        .load(publicationId);
    if (progress?.locator case AudioLocator(:final trackId, :final revision)) {
      final track = await find(trackId);
      if (track?.publicationId == publicationId &&
          track?.revision == revision) {
        return track;
      }
    }
    final row =
        await (database.select(database.storedAudioTracks)
              ..where(
                (row) =>
                    row.publicationId.equals(publicationId) &
                    row.positionMs.isBiggerThanValue(0),
              )
              ..orderBy([
                (row) => OrderingTerm.desc(row.updatedAt),
                (row) => OrderingTerm.asc(row.sortIndex),
              ])
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : find(row.id);
  }

  @override
  Future<AudioTrack> attachPrimary(
    AudioTrack track, {
    bool restart = false,
  }) => database.transaction(() async {
    final book = await (database.select(
      database.storedPublications,
    )..where((row) => row.id.equals(track.publicationId))).getSingleOrNull();
    final asset = await (database.select(
      database.storedPublicationAssets,
    )..where((row) => row.id.equals(track.assetId ?? ''))).getSingleOrNull();
    if (track.id.isEmpty ||
        track.title.trim().isEmpty ||
        track.location?.scheme != 'file' ||
        track.sourceLocation?.userInfo.isNotEmpty == true ||
        book?.format != PublicationFormat.audio.name ||
        asset?.publicationId != track.publicationId ||
        asset?.kind != PublicationAssetKind.managedFile.name ||
        asset?.location != track.location?.toString() ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(track.revision) ||
        track.duration <= Duration.zero) {
      throw ArgumentError('Invalid primary audio asset');
    }
    final current = await find(track.id);
    if (current == null) {
      final duplicate =
          await (database.select(database.storedAudioTracks)..where(
                (row) =>
                    row.publicationId.equals(track.publicationId) &
                    row.revision.equals(track.revision),
              ))
              .getSingleOrNull();
      if (duplicate != null) {
        throw StateError('Primary audio is already paired as another track');
      }
      final now = DateTime.now();
      await database
          .into(database.storedAudioTracks)
          .insert(
            StoredAudioTracksCompanion.insert(
              id: track.id,
              assetId: Value(track.assetId),
              publicationId: track.publicationId,
              title: track.title,
              revision: track.revision,
              sourceLocation: Value(track.sourceLocation?.toString()),
              sortIndex: track.order ?? -1,
              durationMs: track.duration.inMilliseconds,
              createdAt: now,
              updatedAt: now,
            ),
          );
    } else {
      if (current.publicationId != track.publicationId) {
        throw StateError('Primary audio belongs to another publication');
      }
      // 修复资产只更新引用，内容修订与旧时钟保留给播放器核对。
      await (database.update(
        database.storedAudioTracks,
      )..where((row) => row.id.equals(track.id))).write(
        StoredAudioTracksCompanion(
          assetId: Value(track.assetId),
          sourceLocation: Value(track.sourceLocation?.toString()),
          revision: restart ? Value(track.revision) : const Value.absent(),
          positionMs: restart ? const Value(0) : const Value.absent(),
          durationMs: restart
              ? Value(track.duration.inMilliseconds)
              : const Value.absent(),
        ),
      );
    }
    if (restart) {
      await saveProgress(
        track.id,
        revision: track.revision,
        position: Duration.zero,
        duration: track.duration,
        rate: current?.rate ?? 1,
      );
    }
    return (await find(track.id))!;
  });

  @override
  Future<List<AudioTrack>> add(
    List<AudioTrack> tracks, {
    Map<String, Uri?> repairLocations = const {},
  }) => database.transaction(() async {
    final result = <AudioTrack>[];
    for (final track in tracks) {
      if (track.id.isEmpty ||
          track.title.trim().isEmpty ||
          track.location?.scheme != 'file' ||
          !RegExp(r'^[a-f0-9]{64}$').hasMatch(track.revision) ||
          track.duration <= Duration.zero ||
          track.sourceLocation?.userInfo.isNotEmpty == true) {
        throw ArgumentError('Invalid audio track');
      }
      final book = await (database.select(
        database.storedPublications,
      )..where((row) => row.id.equals(track.publicationId))).getSingleOrNull();
      if (book == null) throw StateError('Audio publication missing');
      final existing =
          await (database.select(database.storedAudioTracks)..where(
                (row) =>
                    row.publicationId.equals(track.publicationId) &
                    row.revision.equals(track.revision),
              ))
              .getSingleOrNull();
      if (existing != null) {
        final current = (await find(existing.id))!;
        if (repairLocations.containsKey(existing.id) &&
            current.location == repairLocations[existing.id]) {
          await database
              .into(database.storedPublicationAssets)
              .insertOnConflictUpdate(
                StoredPublicationAssetsCompanion.insert(
                  id: existing.assetId ?? existing.id,
                  publicationId: existing.publicationId,
                  kind: current.isPrimary
                      ? PublicationAssetKind.managedFile.name
                      : PublicationAssetKind.managedAudio.name,
                  location: track.location.toString(),
                  createdAt: existing.createdAt,
                ),
              );
          await (database.update(
            database.storedAudioTracks,
          )..where((row) => row.id.equals(existing.id))).write(
            StoredAudioTracksCompanion(
              sourceLocation: Value(track.sourceLocation?.toString()),
              updatedAt: Value(DateTime.now()),
            ),
          );
        }
        result.add((await find(existing.id))!);
        continue;
      }
      final ordered =
          await (database.select(database.storedAudioTracks)
                ..where((row) => row.publicationId.equals(track.publicationId))
                ..orderBy([(row) => OrderingTerm.desc(row.sortIndex)])
                ..limit(1))
              .getSingleOrNull();
      final now = DateTime.now();
      await database
          .into(database.storedPublicationAssets)
          .insert(
            StoredPublicationAssetsCompanion.insert(
              id: track.id,
              publicationId: track.publicationId,
              kind: PublicationAssetKind.managedAudio.name,
              location: track.location.toString(),
              createdAt: now,
            ),
          );
      await database
          .into(database.storedAudioTracks)
          .insert(
            StoredAudioTracksCompanion.insert(
              id: track.id,
              assetId: Value(track.id),
              publicationId: track.publicationId,
              title: track.title,
              sourceLocation: Value(track.sourceLocation?.toString()),
              revision: track.revision,
              sortIndex: track.order ?? (ordered?.sortIndex ?? -1) + 1,
              durationMs: track.duration.inMilliseconds,
              createdAt: now,
              updatedAt: now,
            ),
          );
      result.add((await find(track.id))!);
    }
    return result;
  });

  @override
  Future<void> saveProgress(
    String id, {
    required String revision,
    required Duration position,
    required Duration duration,
    required double rate,
  }) => database.transaction(() async {
    if (position < Duration.zero ||
        duration <= Duration.zero ||
        position > duration ||
        !rate.isFinite ||
        rate < .5 ||
        rate > 3) {
      throw ArgumentError('Invalid audio progress');
    }
    final updated =
        await (database.update(database.storedAudioTracks)..where(
              (row) => row.id.equals(id) & row.revision.equals(revision),
            ))
            .write(
              StoredAudioTracksCompanion(
                positionMs: Value(position.inMilliseconds),
                durationMs: Value(duration.inMilliseconds),
                rate: Value(rate),
                updatedAt: Value(DateTime.now()),
              ),
            );
    if (updated != 1) throw StateError('Audio track missing or changed');
    final track = (await find(id))!;
    final book = await (database.select(
      database.storedPublications,
    )..where((row) => row.id.equals(track.publicationId))).getSingle();
    if (book.format == PublicationFormat.audio.name) {
      final ordered = await list(track.publicationId);
      final index = ordered.indexWhere((item) => item.id == id);
      final total = ordered.fold<int>(
        0,
        (sum, item) => sum + item.duration.inMilliseconds,
      );
      final before = ordered
          .take(index)
          .fold<int>(0, (sum, item) => sum + item.duration.inMilliseconds);
      await DriftReadingProgressRepository(database).save(
        ReadingProgress(
          publicationId: track.publicationId,
          locator: AudioLocator(
            trackId: id,
            revision: revision,
            position: position,
          ),
          updatedAt: DateTime.now(),
          progression: total == 0
              ? 0
              : (before + position.inMilliseconds) / total,
        ),
      );
    }
  });

  @override
  Future<AudioTrack?> delete(String publicationId, String id) =>
      database.transaction(() async {
        final track = await find(id);
        if (track == null || track.publicationId != publicationId) return null;
        if (track.isPrimary) {
          throw StateError(
            'Remove the audio publication to delete its primary file',
          );
        }
        await (database.delete(
          database.storedAudioTracks,
        )..where((row) => row.id.equals(id))).go();
        await (database.delete(database.storedPublicationAssets)..where(
              (row) =>
                  row.id.equals(track.assetId ?? id) &
                  row.kind.equals(PublicationAssetKind.managedAudio.name),
            ))
            .go();
        return track;
      });
}
