import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/catalog_library.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';

enum AudioSyncFailure { changed, unsupported, playerOpen, unconfirmed }

typedef ServerTrack = ({Uri file, int durationMs});
typedef ServerPosition = ({int timeMs, bool finished, int updated, String id});
typedef AudioSyncRemote = ({
  List<ServerTrack> tracks,
  ServerPosition? progress,
  String credentialDigest,
});

abstract interface class AudiobookshelfProgressClient {
  Future<AudioSyncRemote> readProgress(
    CatalogBook book,
    MansouImportCancellation cancel,
  );
  Future<void> verifyTracks(
    CatalogBook book,
    List<AudioTrack> tracks,
    String credentialDigest,
    MansouImportCancellation cancel,
  );
  Future<void> uploadProgress(
    CatalogBook book,
    String credentialDigest,
    int timeMs,
    int totalMs,
    MansouImportCancellation cancel,
  );
}

typedef AudioSyncPosition = ({int index, int offsetMs, int timeMs});

class AudioSyncPreview {
  AudioSyncPreview._(
    this.book,
    this.tracks,
    this.remote,
    this.local,
    this.server,
    this.totalMs,
  );
  final CatalogBook book;
  final List<AudioTrack> tracks;
  final AudioSyncRemote remote;
  final AudioSyncPosition? local, server;
  final int totalMs;
  String get id => tracks.first.publicationId;
  bool get same => local?.timeMs == server?.timeMs;
  bool get canUpload => local != null && !same;
  bool get canAdopt => server != null && !same;

  factory AudioSyncPreview.map(
    CatalogBook book,
    List<AudioTrack> tracks,
    AudioTrack? resume,
    AudioSyncRemote remote,
  ) {
    if (tracks.isEmpty ||
        tracks.length != remote.tracks.length ||
        !tracks.first.isPrimary) {
      throw AudioSyncFailure.unsupported;
    }
    int total = 0;
    AudioSyncPosition? local;
    for (final (i, t) in tracks.indexed) {
      final r = remote.tracks[i];
      final duration = t.duration.inMilliseconds;
      if (t.location == null ||
          t.sourceLocation != r.file ||
          duration <= 0 ||
          r.durationMs <= 0 ||
          (duration - r.durationMs).abs() > 1000 ||
          t.position < Duration.zero ||
          t.position > t.duration) {
        throw AudioSyncFailure.unsupported;
      }
      if (t.id == resume?.id) {
        if (t.revision != resume!.revision || t.position != resume.position) {
          throw AudioSyncFailure.changed;
        }
        final offset = t.position.inMilliseconds;
        local = (
          index: i,
          offsetMs: offset,
          timeMs: total + _scale(offset, duration, r.durationMs),
        );
      }
      total += r.durationMs;
    }
    if (resume != null && local == null) throw AudioSyncFailure.changed;
    final progress = remote.progress;
    AudioSyncPosition? server;
    if (progress != null) {
      final time = progress.finished ? total : progress.timeMs;
      if (time < 0 || time > total) throw AudioSyncFailure.unsupported;
      var start = 0;
      for (final (i, t) in remote.tracks.indexed) {
        // 分轨边界属于后一轨；整本结束保留在最后一轨末尾。
        if (time < start + t.durationMs || i == tracks.length - 1) {
          server = (
            index: i,
            offsetMs: _scale(
              time - start,
              t.durationMs,
              tracks[i].duration.inMilliseconds,
            ),
            timeMs: time,
          );
          break;
        }
        start += t.durationMs;
      }
    }
    return AudioSyncPreview._(book, tracks, remote, local, server, total);
  }

  int trackTime(int index, int offsetMs) {
    final duration = tracks[index].duration.inMilliseconds;
    if (offsetMs < 0 || offsetMs > duration) throw AudioSyncFailure.changed;
    final start = remote.tracks
        .take(index)
        .fold<int>(0, (sum, t) => sum + t.durationMs);
    return start + _scale(offsetMs, duration, remote.tracks[index].durationMs);
  }

  static int _scale(int value, int from, int to) =>
      value == from ? to : (value * to / from).round().clamp(0, to - 1);

  bool matches(AudioSyncPreview other, {bool checkRemotePosition = true}) {
    if (book.identity != other.book.identity ||
        book.source.endpoint != other.book.source.endpoint ||
        remote.credentialDigest != other.remote.credentialDigest ||
        (checkRemotePosition && remote.progress != other.remote.progress) ||
        local != other.local ||
        tracks.length != other.tracks.length) {
      return false;
    }
    for (final (i, t) in tracks.indexed) {
      final next = other.tracks[i];
      if (remote.tracks[i] != other.remote.tracks[i] ||
          t.id != next.id ||
          t.location != next.location ||
          t.revision != next.revision ||
          t.duration != next.duration ||
          t.position != next.position ||
          t.rate != next.rate) {
        return false;
      }
    }
    return true;
  }
}

Future<CatalogBook> findAudiobookshelfBook(
  PublicationRepository books,
  String id,
) async {
  final publication = await books.findById(id);
  if (publication == null ||
      publication.source.kind != LibrarySourceKind.audiobookshelf ||
      publication.format != PublicationFormat.audio) {
    throw AudioSyncFailure.unsupported;
  }
  final book = catalogBookFromPublication(publication);
  if (book == null ||
      book.sourceKey == null ||
      !publication.assets.any((asset) => asset.location == book.identity)) {
    throw AudioSyncFailure.unsupported;
  }
  return book;
}

class AudiobookshelfProgressSync {
  AudiobookshelfProgressSync({
    required this.books,
    required this.tracks,
    required this.client,
    required this.inspector,
    required this.transaction,
    required this.playerOpen,
  });
  final AudioFileInspector inspector;
  final PublicationRepository books;
  final AudioTrackRepository tracks;
  final AudiobookshelfProgressClient client;
  final Future<void> Function(Future<void> Function()) transaction;
  final Future<bool> Function(String) playerOpen;
  final _active = <String>{};

  Future<AudioSyncPreview> _snapshot(String id, AudioSyncRemote remote) async {
    if (await playerOpen(id)) throw AudioSyncFailure.playerOpen;
    return AudioSyncPreview.map(
      await findAudiobookshelfBook(books, id),
      await tracks.list(id),
      await tracks.resumeTrack(id),
      remote,
    );
  }

  Future<AudioSyncPreview> preview(
    String id,
    MansouImportCancellation cancel,
  ) async {
    if (await playerOpen(id)) throw AudioSyncFailure.playerOpen;
    final book = await findAudiobookshelfBook(books, id);
    final remote = await client.readProgress(book, cancel);
    final result = await _snapshot(id, remote);
    cancel.check();
    if (result.book.identity != book.identity ||
        result.book.source.endpoint != book.source.endpoint) {
      throw AudioSyncFailure.changed;
    }
    return result;
  }

  Future<void> confirm(
    AudioSyncPreview shown, {
    required bool upload,
    required MansouImportCancellation cancel,
  }) async {
    final id = shown.id;
    if (!(upload ? shown.canUpload : shown.canAdopt) || !_active.add(id)) {
      throw AudioSyncFailure.changed;
    }
    try {
      if (!shown.matches(await _snapshot(id, shown.remote))) {
        throw AudioSyncFailure.changed;
      }
      for (final track in shown.tracks) {
        cancel.check();
        if (await inspector.revision(track.location!) != track.revision) {
          throw AudioSyncFailure.changed;
        }
      }
      await client.verifyTracks(
        shown.book,
        shown.tracks,
        shown.remote.credentialDigest,
        cancel,
      );
      final fresh = await preview(id, cancel);
      if (!shown.matches(fresh)) throw AudioSyncFailure.changed;
      if (!upload) {
        await transaction(() async {
          if (!fresh.matches(await _snapshot(id, fresh.remote))) {
            throw AudioSyncFailure.changed;
          }
          final target = fresh.server!;
          final track = fresh.tracks[target.index];
          cancel.check();
          await tracks.saveProgress(
            track.id,
            revision: track.revision,
            position: Duration(milliseconds: target.offsetMs),
            duration: track.duration,
            rate: track.rate,
          );
        });
        return;
      }
      final time = fresh.local!.timeMs;
      cancel.check();
      try {
        await client.uploadProgress(
          fresh.book,
          fresh.remote.credentialDigest,
          time,
          fresh.totalMs,
          cancel,
        );
        final after = await preview(id, cancel);
        if (after.server?.timeMs != time ||
            !fresh.matches(after, checkRemotePosition: false) ||
            after.remote.progress?.finished != (time == fresh.totalMs) ||
            !after.same) {
          throw AudioSyncFailure.unconfirmed;
        }
      } catch (_) {
        // 服务端可能已接收写入；只允许重新读取，不自动重发。
        throw AudioSyncFailure.unconfirmed;
      }
    } finally {
      _active.remove(id);
    }
  }
}
