import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/audiobookshelf/audiobookshelf_progress_sync.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:logging/logging.dart';
import 'package:uuid/uuid.dart';

abstract interface class ListeningStore {
  Future<Map<String, String>> grants();
  Future<void> configure(String source, String? grant);
  Future<List<ListeningSession>> pending();
  Future<void> put(ListeningSession session);
  Future<void> remove(String id);
}

abstract interface class ListeningClient {
  Future<AudioSyncRemote> readSessionProgress(
    CatalogBook book,
    String grant,
    MansouImportCancellation cancel,
  );
  Future<void> submitSession(
    CatalogBook book,
    String digest,
    Map<String, Object> payload,
    MansouImportCancellation cancel,
  );
}

String listeningGrant(LibrarySource source, String token) =>
    _grant(source, sha256.convert(utf8.encode(token)).toString());

String _grant(LibrarySource source, String digest) => sha256
    .convert(
      utf8.encode(jsonEncode([source.id, source.endpoint.toString(), digest])),
    )
    .toString();

// 只保存重建服务端位置所需的本地标识和时间，不持久化请求、文件路径或凭据。
class ListeningSession {
  ListeningSession(this.data);
  final Map<String, dynamic> data;
  String get id => data['id'] as String;
  String get source => data['source'] as String;
  int get end => data['updatedAt'] as int;
}

class _Interval {
  _Interval(this.first, this.started, this.tick, this.binding) : last = first;
  final AudioPlayback first;
  final int started;
  final Future<({CatalogBook book, String grant})?> binding;
  final id = const Uuid().v4();
  AudioPlayback last;
  int tick;
  int elapsed = 0;
  int checkpoint = 0;
  bool revoked = false;

  void update(AudioPlayback value, int now) {
    // 使用单调时钟，媒体时钟只约束实际播放上限，跳转不能增加收听时长。
    final delta = (value.position - last.position).inMicroseconds;
    if (delta > 0 && now > tick) {
      elapsed += (delta / last.rate).round().clamp(0, now - tick);
    }
    last = value;
    tick = now;
  }
}

class AudiobookshelfSessions {
  AudiobookshelfSessions(
    this.store,
    this.books,
    this.tracks,
    this.client, {
    int Function()? monotonic,
  }) : _now = monotonic ?? _clock;

  static final _watch = Stopwatch()..start();
  static int _clock() => _watch.elapsedMicroseconds;
  final int Function() _now;
  final ListeningStore store;
  final PublicationRepository books;
  final AudioTrackRepository tracks;
  final ListeningClient client;
  final _log = Logger('AudiobookshelfSessions');
  _Interval? _active;
  Future<void> _writes = Future.value();
  Future<void>? _sending;
  Timer? _retry;
  final _requests = <String, MansouImportCancellation>{};
  bool _disposed = false;
  bool _again = false;

  Future<bool> enabled(LibrarySource source, String token) async =>
      (await store.grants())[source.id] == listeningGrant(source, token);

  Future<void> configure(LibrarySource source, String? token) async {
    final grant = token == null ? null : listeningGrant(source, token);
    if ((await store.grants())[source.id] == grant) return;
    _requests[source.id]?.isCancelled = true;
    await _serialize(() async {
      final active = _active;
      if (active != null &&
          (await active.binding)?.book.source.id == source.id) {
        // 重新开启同一账号也不能恢复关闭前或关闭期间的收听。
        active.revoked = true;
        if (identical(_active, active)) _active = null;
      }
      await store.configure(source.id, grant);
    });
  }

  Future<({CatalogBook book, String grant})?> _bind(AudioTrack track) async {
    try {
      final grants = await store.grants();
      if (grants.isEmpty) return null;
      final book = await findAudiobookshelfBook(books, track.publicationId);
      final grant = grants[book.source.id];
      if (grant != null) return (book: book, grant: grant);
    } catch (_) {
      // 本地音频和其他来源不参与上报。
    }
    return null;
  }

  void observe(AudioPlayback value) {
    if (_disposed) return;
    final track = value.track;
    final active = _active;
    if (active != null) {
      final same =
          active.first.track?.id == track?.id &&
          active.first.track?.revision == track?.revision;
      if (same) active.update(value, _now());
      if (!same || value.status != AudioPlaybackStatus.playing) {
        _active = null;
        unawaited(_save(active, finalize: true));
      } else if (active.elapsed - active.checkpoint >=
          const Duration(seconds: 15).inMicroseconds) {
        active.checkpoint = active.elapsed;
        unawaited(_save(active, finalize: false));
      }
    }
    if (_active == null &&
        track?.sourceLocation != null &&
        value.status == AudioPlaybackStatus.playing) {
      _active = _Interval(
        value,
        DateTime.now().millisecondsSinceEpoch,
        _now(),
        _bind(track!),
      );
    }
  }

  Future<void> _serialize(Future<void> Function() action) {
    final operation = _writes.then((_) => action());
    _writes = operation.catchError((Object e) {
      _log.warning('Local session write failed: ${e.runtimeType}');
    });
    return operation;
  }

  Future<void> _save(_Interval interval, {required bool finalize}) async {
    final elapsed = interval.elapsed;
    if (elapsed < Duration.microsecondsPerSecond) return;
    final last = interval.last;
    final end = DateTime.now().millisecondsSinceEpoch;
    try {
      await _serialize(() async {
        final binding = await interval.binding;
        if (binding == null || interval.revoked) return;
        final source = binding.book.source.id;
        if ((await store.grants())[source] != binding.grant) return;
        final track = last.track!;
        await store.put(
          ListeningSession({
            'id': interval.id,
            'source': source,
            'grant': binding.grant,
            'publication': track.publicationId,
            'identity': binding.book.identity.toString(),
            'track': track.id,
            'revision': track.revision,
            'start': interval.first.position.inMilliseconds,
            'position': last.position.inMilliseconds,
            'startedAt': interval.started,
            'updatedAt': end,
            'seconds': elapsed ~/ Duration.microsecondsPerSecond,
          }),
        );
      });
      if (finalize && !interval.revoked && await interval.binding != null) {
        if (_sending != null) _again = true;
        await flush();
      }
    } catch (_) {
      // 写入失败已在串行队列记录，不影响播放。
    }
  }

  Future<void> flush() async {
    await _writes;
    if (_disposed) return;
    if (_sending != null) {
      return _sending;
    }
    _retry?.cancel();
    try {
      await (_sending = _drain());
    } catch (e) {
      _log.warning('Session queue unavailable: ${e.runtimeType}');
    } finally {
      _sending = null;
      if (_again) {
        _again = false;
        unawaited(flush());
      }
    }
  }

  Future<void> _drain() async {
    final recording = _active?.id;
    final pending = await store.pending();
    pending.sort((a, b) => a.end.compareTo(b.end));
    final offline = <String>{};
    bool retry = false;
    for (final session in pending) {
      if (_disposed) return;
      if (session.id == recording ||
          session.id == _active?.id ||
          offline.contains(session.source)) {
        continue;
      }
      final cancel = MansouImportCancellation();
      _requests[session.source] = cancel;
      try {
        await _send(session, cancel);
      } on AudioSyncFailure {
        // 身份或时间线变化时不写入远端。
      } catch (e) {
        if (!cancel.isCancelled) {
          retry = true;
          offline.add(session.source);
          _log.fine('Deferred session: ${e.runtimeType}');
        }
      } finally {
        _requests.remove(session.source);
      }
    }
    if (retry && !_disposed) _retry = Timer(const Duration(minutes: 2), flush);
  }

  Future<void> _send(
    ListeningSession session,
    MansouImportCancellation cancel,
  ) async {
    final row = session.data;
    if ((await store.grants())[session.source] != row['grant']) return;
    final id = row['publication'] as String;
    final book = await findAudiobookshelfBook(books, id);
    if (book.identity.toString() != row['identity'] ||
        book.source.id != session.source) {
      return;
    }
    final queue = await tracks.list(id);
    final index = queue.indexWhere(
      (t) => t.id == row['track'] && t.revision == row['revision'],
    );
    if (index < 0) return;
    final remote = await client.readSessionProgress(
      book,
      row['grant'] as String,
      cancel,
    );
    if (_grant(book.source, remote.credentialDigest) != row['grant']) return;
    final preview = AudioSyncPreview.map(book, queue, null, remote);
    final time = preview.trackTime(index, row['position'] as int);
    final progress = remote.progress;
    // 较新的远端进度由 ABS 按 updatedAt 保护。旧进度领先时等待手动解决。
    if (progress != null &&
        progress.updated <= session.end &&
        preview.server!.timeMs > time) {
      return;
    }
    cancel.check();
    await client.submitSession(book, remote.credentialDigest, {
      'id': session.id,
      'libraryItemId': book.key,
      'libraryId': book.sourceKey!,
      'mediaType': 'book',
      'mediaPlayer': 'Fbooks',
      'playMethod': 3,
      'duration': preview.totalMs / 1000,
      'startTime': preview.trackTime(index, row['start'] as int) / 1000,
      'currentTime': time / 1000,
      'timeListening': row['seconds'] as int,
      'startedAt': row['startedAt'] as int,
      'updatedAt': session.end,
    }, cancel);
    await store.remove(session.id);
  }

  void dispose() {
    _disposed = true;
    _retry?.cancel();
    for (final request in _requests.values) {
      request.isCancelled = true;
    }
    final active = _active;
    _active = null;
    if (active != null) unawaited(_save(active, finalize: true));
  }
}
