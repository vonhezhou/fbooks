import 'package:fbooks/domain/statistics/reading_statistics.dart';

enum ReadingTimerStatus { preparing, counting, idle, manualPause, waiting }

class ReadingStatisticsPosition {
  const ReadingStatisticsPosition({
    required this.key,
    required this.pageIndex,
    required this.pageCount,
    this.visiblePages = 1,
  });
  final String key;
  final int pageIndex;
  final int pageCount;
  final int visiblePages;
}

/// 以单调时间累计前台阅读，墙上时钟仅用于历史记录的日期。
class ReadingTimer {
  ReadingTimer({
    required this.id,
    required this.publicationId,
    required this.generation,
    required this.startedAt,
    required Duration now,
    Duration? idleTimeout,
  }) : _last = now,
       _activity = now,
       _idleTimeout = idleTimeout ?? const Duration(minutes: 5),
       _updatedAt = startedAt;
  final String id;
  final String publicationId;
  final int generation;
  final DateTime startedAt;
  DateTime _updatedAt;
  Duration _last;
  Duration _activity;
  Duration _idleTimeout;
  bool _visible = false;
  bool _ready = false;
  bool _waiting = false;
  bool _manual = false;
  bool _idle = false;
  int _durationUs = 0;
  int _pendingUs = 0;
  int _pagesRead = 0;
  ReadingStatisticsPosition? _position;
  static const minimumPageMs = 3000;

  bool get manualPaused => _manual;
  ReadingTimerStatus get status {
    if (_position == null || !_ready) return ReadingTimerStatus.preparing;
    if (_manual) return ReadingTimerStatus.manualPause;
    if (_idle) return ReadingTimerStatus.idle;
    if (!_visible || _waiting) return ReadingTimerStatus.waiting;
    return ReadingTimerStatus.counting;
  }

  void advance(Duration now, DateTime wallTime) {
    if (now < _last) throw ArgumentError('Reading clock must be monotonic');
    if (status == ReadingTimerStatus.counting) {
      final deadline = _activity + _idleTimeout;
      final end = now < deadline ? now : deadline;
      final microseconds = (end - _last).inMicroseconds;
      if (microseconds > 0) {
        _pendingUs += microseconds;
        _durationUs += microseconds;
        final activeWallTime = wallTime.subtract(now - end);
        if (activeWallTime.isAfter(_updatedAt)) _updatedAt = activeWallTime;
      }
      if (now >= deadline) _idle = true;
    }
    _last = now;
  }

  void visibility(bool visible, Duration now, DateTime wallTime) {
    advance(now, wallTime);
    if (_visible == visible) return;
    _visible = visible;
    if (!visible) _waiting = true;
  }

  void activity(Duration now, DateTime wallTime) {
    advance(now, wallTime);
    if (!_visible || _manual || _position == null) return;
    _activity = now;
    _idle = false;
    _waiting = false;
  }

  void position(
    ReadingStatisticsPosition value,
    Duration now,
    DateTime wallTime,
  ) {
    advance(now, wallTime);
    final wasReady = _ready;
    _ready = true;
    if (_position?.key == value.key &&
        _position?.visiblePages == value.visiblePages) {
      _position = value;
      if (!wasReady) activity(now, wallTime);
      return;
    }
    _finishPage();
    _position = value;
    activity(now, wallTime);
  }

  void unavailable(Duration now, DateTime wallTime) {
    advance(now, wallTime);
    _ready = false;
  }

  void pause(Duration now, DateTime wallTime) {
    advance(now, wallTime);
    _manual = true;
  }

  void resume(Duration now, DateTime wallTime) {
    advance(now, wallTime);
    _manual = false;
    activity(now, wallTime);
  }

  void configure(Duration timeout, Duration now, DateTime wallTime) {
    advance(now, wallTime);
    _idleTimeout = timeout;
    // 配置只影响后续时间，保留已经累计的有效时长。
    if (status == ReadingTimerStatus.counting) _activity = now;
  }

  void _finishPage() {
    if (_pendingUs >= minimumPageMs * 1000) {
      _pagesRead += _position?.visiblePages ?? 1;
    }
    _pendingUs = 0;
  }

  ReadingSessionRecord snapshot(Duration now, DateTime wallTime) {
    advance(now, wallTime);
    final qualified = _pendingUs >= minimumPageMs * 1000;
    return ReadingSessionRecord(
      id: id,
      publicationId: publicationId,
      generation: generation,
      startedAt: startedAt,
      updatedAt: _updatedAt,
      durationMs: _durationUs ~/ 1000,
      pagesRead: _pagesRead + (qualified ? _position?.visiblePages ?? 1 : 0),
      pageIndex: _position?.pageIndex,
      pageCount: _position?.pageCount,
    );
  }
}
