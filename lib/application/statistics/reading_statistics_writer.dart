import 'dart:async';

import 'package:fbooks/domain/statistics/reading_statistics.dart';

/// 保留尚未落盘的累计快照，退出阅读页面后仍可重试。
class ReadingStatisticsWriter {
  ReadingStatisticsWriter(this.repository) {
    _timer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => unawaited(flush()),
    );
  }
  final ReadingStatisticsRepository repository;
  final _pending = <String, ReadingSessionRecord>{};
  final _failures = <String>{};
  final _changes = StreamController<bool>.broadcast();
  Stream<bool> watchFailures() async* {
    yield hasFailures;
    yield* _changes.stream;
  }

  late final Timer _timer;
  Future<void>? _flushing;
  bool _closed = false;
  bool get hasFailures => _failures.isNotEmpty;
  bool failed(String id) => _failures.contains(id);
  Future<void> submit(ReadingSessionRecord value) async {
    if (_closed || value.pageIndex == null) return;
    _pending[value.id] = value;
    await flush();
    if (_pending.containsKey(value.id) && !_failures.contains(value.id)) {
      await flush();
    }
  }

  Future<void> flush() {
    if (_closed) return Future.value();
    return _flushing ??= _write().whenComplete(() => _flushing = null);
  }

  Future<void> _write() async {
    for (final entry in _pending.entries.toList()) {
      try {
        await repository.save(entry.value);
        if (identical(_pending[entry.key], entry.value)) {
          _pending.remove(entry.key);
        }
        _failures.remove(entry.key);
      } catch (_) {
        _failures.add(entry.key);
      }
    }
    if (!_closed) _changes.add(hasFailures);
  }

  void close() {
    _closed = true;
    _timer.cancel();
    unawaited(_changes.close());
  }
}
