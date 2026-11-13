import 'package:fbooks/application/statistics/reading_timer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final start = DateTime.utc(2026, 11, 13);
  ReadingStatisticsPosition page(int index) => ReadingStatisticsPosition(
    key: 'page-$index',
    pageIndex: index,
    pageCount: 10,
  );
  ReadingTimer create() =>
      ReadingTimer(
          id: 'session',
          publicationId: 'book',
          generation: 0,
          startedAt: start,
          now: Duration.zero,
        )
        ..visibility(true, Duration.zero, start)
        ..position(page(0), Duration.zero, start);
  DateTime wall(int seconds) => start.add(Duration(seconds: seconds));
  test('idle time is capped and activity resumes without filling the gap', () {
    final timer = create();
    var record = timer.snapshot(const Duration(minutes: 10), wall(600));
    expect(record.durationMs, 300000);
    expect(record.updatedAt, wall(300));
    expect(timer.status, ReadingTimerStatus.idle);
    timer.position(page(0), const Duration(minutes: 11), wall(660));
    expect(timer.status, ReadingTimerStatus.idle);
    timer.activity(const Duration(minutes: 12), wall(720));
    record = timer.snapshot(const Duration(seconds: 730), wall(730));
    expect(record.durationMs, 310000);
    expect(timer.status, ReadingTimerStatus.counting);
  });
  test(
    'manual pause survives activities and position changes until resumed',
    () {
      final timer = create();
      timer.pause(const Duration(seconds: 5), wall(5));
      timer.activity(const Duration(seconds: 100), wall(100));
      timer.position(page(1), const Duration(seconds: 110), wall(110));
      expect(
        timer.snapshot(const Duration(seconds: 120), wall(120)).durationMs,
        5000,
      );
      expect(timer.status, ReadingTimerStatus.manualPause);
      timer.resume(const Duration(seconds: 120), wall(120));
      expect(
        timer.snapshot(const Duration(seconds: 125), wall(125)).durationMs,
        10000,
      );
    },
  );
  test('background and return wait for a reading action', () {
    final timer = create();
    timer.visibility(false, const Duration(seconds: 2), wall(2));
    timer.visibility(true, const Duration(seconds: 102), wall(102));
    expect(timer.status, ReadingTimerStatus.waiting);
    expect(
      timer.snapshot(const Duration(seconds: 200), wall(200)).durationMs,
      2000,
    );
    timer.activity(const Duration(seconds: 200), wall(200));
    expect(
      timer.snapshot(const Duration(seconds: 202), wall(202)).durationMs,
      4000,
    );
  });
  test('loading suspends counting and the same loaded position can resume', () {
    final timer = create();
    timer.unavailable(const Duration(seconds: 5), wall(5));
    expect(timer.status, ReadingTimerStatus.preparing);
    expect(
      timer.snapshot(const Duration(seconds: 100), wall(100)).durationMs,
      5000,
    );
    timer.position(page(0), const Duration(seconds: 100), wall(100));
    expect(timer.status, ReadingTimerStatus.counting);
    expect(
      timer.snapshot(const Duration(seconds: 105), wall(105)).durationMs,
      10000,
    );
  });
  test(
    'rapid navigation retains active time and only qualified visits add pages',
    () {
      final timer = create();
      timer.position(page(1), const Duration(seconds: 2), wall(2));
      timer.position(page(2), const Duration(seconds: 4), wall(4));
      expect(timer.snapshot(const Duration(seconds: 6), wall(6)).durationMs, 6000);
      timer.position(page(1), const Duration(seconds: 8), wall(8));
      timer.position(page(2), const Duration(seconds: 12), wall(12));
      final record = timer.snapshot(const Duration(seconds: 16), wall(16));
      expect(record.durationMs, 16000);
      expect(record.pagesRead, 3);
      expect(record.estimatedRemaining, const Duration(milliseconds:37333));
    },
  );
  test(
    'automatic activity extends the timeout while real movement continues',
    () {
      final timer = create();
      for (var i = 1; i <= 600; i++) {
        timer.activity(Duration(seconds: i), wall(i));
      }
      expect(timer.status, ReadingTimerStatus.counting);
      expect(
        timer.snapshot(const Duration(seconds: 600), wall(600)).durationMs,
        600000,
      );
      expect(
        timer.snapshot(const Duration(seconds: 1000), wall(1000)).durationMs,
        900000,
      );
      expect(timer.status, ReadingTimerStatus.idle);
    },
  );
  test('frequent events retain sub-millisecond precision', () {
    final timer = create();
    for (var i = 1; i <= 600; i++) {
      final elapsed = Duration(microseconds: i * 16667);
      timer.activity(elapsed, start.add(elapsed));
    }
    expect(
      timer
          .snapshot(
            const Duration(microseconds: 10000200),
            start.add(const Duration(microseconds: 10000200)),
          )
          .durationMs,
      10000,
    );
  });
  test(
    'timeout changes preserve accrued time and do not resume idle clocks',
    () {
      final timer = create();
      timer.configure(
        const Duration(minutes: 1),
        const Duration(seconds: 100),
        wall(100),
      );
      expect(
        timer.snapshot(const Duration(seconds: 200), wall(200)).durationMs,
        160000,
      );
      expect(timer.status, ReadingTimerStatus.idle);
      timer.configure(
        const Duration(minutes: 10),
        const Duration(seconds: 200),
        wall(200),
      );
      expect(timer.status, ReadingTimerStatus.idle);
      expect(
        timer.snapshot(const Duration(seconds: 300), wall(300)).durationMs,
        160000,
      );
    },
  );
  test('qualified spreads count their visible pages and estimate from the last page', () {
    final timer = create();
    timer.position(
      const ReadingStatisticsPosition(
        key: 'spread-0',
        pageIndex: 1,
        pageCount: 10,
        visiblePages: 2,
      ),
      Duration.zero,
      start,
    );
    expect(timer.snapshot(const Duration(seconds: 4), wall(4)).pagesRead, 2);
    timer.position(
      const ReadingStatisticsPosition(
        key: 'spread-1',
        pageIndex: 3,
        pageCount: 10,
        visiblePages: 2,
      ),
      const Duration(seconds: 4),
      wall(4),
    );
    final record = timer.snapshot(const Duration(seconds: 8), wall(8));
    expect(record.pagesRead, 4);
    expect(record.estimatedRemaining, const Duration(seconds: 12));
  });

  test('wall clock changes do not alter monotonic elapsed duration', () {
    final timer = create();
    expect(
      timer
          .snapshot(
            const Duration(seconds: 10),
            start.subtract(const Duration(hours: 1)),
          )
          .durationMs,
      10000,
    );
    expect(
      () => timer.advance(const Duration(seconds: 9), start),
      throwsArgumentError,
    );
  });
}
