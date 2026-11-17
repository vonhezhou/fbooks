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
      leftOuterJoin(assets, assets.id.equalsExp(tracks.id)),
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
      location: asset?.kind == PublicationAssetKind.managedAudio.name
          ? Uri.parse(asset!.location)
          : null,
      sourceLocation: row.sourceLocation == null
          ? null
          : Uri.parse(row.sourceLocation!),
      revision: row.revision,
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
                  id: existing.id,
                  publicationId: existing.publicationId,
                  kind: PublicationAssetKind.managedAudio.name,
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
              publicationId: track.publicationId,
              title: track.title,
              sourceLocation: Value(track.sourceLocation?.toString()),
              revision: track.revision,
              sortIndex: (ordered?.sortIndex ?? -1) + 1,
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
  }) async {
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
  }

  @override
  Future<AudioTrack?> delete(String publicationId, String id) =>
      database.transaction(() async {
        final track = await find(id);
        if (track == null || track.publicationId != publicationId) return null;
        await (database.delete(
          database.storedAudioTracks,
        )..where((row) => row.id.equals(id))).go();
        await (database.delete(database.storedPublicationAssets)..where(
              (row) =>
                  row.id.equals(id) &
                  row.kind.equals(PublicationAssetKind.managedAudio.name),
            ))
            .go();
        return track;
      });
}
