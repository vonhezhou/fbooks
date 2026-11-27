import 'package:flutter_test/flutter_test.dart';

import '../../tool/epub_reading_performance_metrics.dart';

void main() {
  test('an unregistered interior engine frame cannot silently disappear', () {
    expect(
      () => calculateEpubReadingFrameMetrics(
        registrations: [
          (frameNumber: 1, refreshRateHz: 60),
          (frameNumber: 3, refreshRateHz: 60),
        ],
        timings: [
          (frameNumber: 1, buildUs: 1, rasterUs: 1),
          (frameNumber: 2, buildUs: 100000, rasterUs: 100000),
          (frameNumber: 3, buildUs: 1, rasterUs: 1),
        ],
      ),
      throwsFormatException,
    );
  });
  List<EpubReadingFrameRegistration> registered(int count, {double hz = 60}) =>
      [for (var i = 1; i <= count; i++) (frameNumber: i, refreshRateHz: hz)];

  test(
    'unregistered tail control frames cannot dilute real slow reading frames',
    () {
      final result = calculateEpubReadingFrameMetrics(
        registrations: registered(20),
        timings: [
          for (var i = 1; i <= 20; i++)
            (frameNumber: i, buildUs: i > 18 ? 50000 : 1000, rasterUs: 1000),
          for (var i = 21; i <= 40; i++)
            (frameNumber: i, buildUs: 1, rasterUs: 1),
        ],
      );
      expect(result['frameCount'], 20);
      final group = (result['refreshRateGroups'] as List).single as Map;
      expect(group['buildP95Us'], 50000);
      expect(result['allRefreshRateGroupsPassed'], isFalse);
    },
  );

  test('nearest-rank P95 retains slow values and excludes late previous-stage frames', () {
    final result = calculateEpubReadingFrameMetrics(
      registrations: registered(20),
      timings: [
        (frameNumber: 0, buildUs: 999999, rasterUs: 999999),
        for (var i = 20; i >= 1; i--)
          (frameNumber: i, buildUs: i * 1000, rasterUs: 20000 - i * 500),
      ],
    );
    final group = (result['refreshRateGroups'] as List).single as Map;
    expect(result['frameCount'], 20);
    expect(group['buildP95Us'], 19000);
    expect(group['rasterP95Us'], 19000);
    expect(group['buildMaxUs'], 20000);
    expect(group['buildOverBudgetCount'], 4);
    expect(result['allRefreshRateGroupsPassed'], isFalse);
  });

  test(
    'refresh rate groups keep their own budgets and build/raster are not added',
    () {
      final result = calculateEpubReadingFrameMetrics(
        registrations: [
          (frameNumber: 1, refreshRateHz: 60),
          (frameNumber: 2, refreshRateHz: 120),
        ],
        timings: [
          (frameNumber: 1, buildUs: 10000, rasterUs: 10000),
          (frameNumber: 2, buildUs: 8000, rasterUs: 8000),
        ],
      );
      final groups = result['refreshRateGroups'] as List;
      expect((groups[0] as Map)['frameBudgetUs'], closeTo(16666.6667, 0.001));
      expect((groups[1] as Map)['frameBudgetUs'], closeTo(8333.3333, 0.001));
      expect(result['allRefreshRateGroupsPassed'], isTrue);
      final failure = calculateEpubReadingFrameMetrics(
        registrations: registered(1, hz: 120),
        timings: [(frameNumber: 1, buildUs: 8334, rasterUs: 8333)],
      );
      expect(failure['allRefreshRateGroupsPassed'], isFalse);
    },
  );

  test('missing or duplicate frame timings cannot silently improve the distribution', () {
    for (final timings in <List<EpubReadingFrameTiming>>[
      [(frameNumber: 1, buildUs: 1, rasterUs: 1)],
      [
        (frameNumber: 1, buildUs: 1, rasterUs: 1),
        (frameNumber: 1, buildUs: 100000, rasterUs: 100000),
        (frameNumber: 2, buildUs: 1, rasterUs: 1),
      ],
    ]) {
      expect(
        () => calculateEpubReadingFrameMetrics(
          registrations: registered(2),
          timings: timings,
        ),
        throwsFormatException,
      );
    }
  });

  test('invalid budgets, duplicate registrations and negative durations reject measurement', () {
    for (final frames in <List<EpubReadingFrameRegistration>>[
      [],
      [(frameNumber: 1, refreshRateHz: 0)],
      [(frameNumber: 1, refreshRateHz: double.nan)],
      [(frameNumber: -1, refreshRateHz: 60)],
      [...registered(1), ...registered(1)],
    ]) {
      expect(
        () => calculateEpubReadingFrameMetrics(
          registrations: frames,
          timings: [],
        ),
        throwsFormatException,
      );
    }
    expect(
      () => calculateEpubReadingFrameMetrics(
        registrations: registered(1),
        timings: [(frameNumber: 1, buildUs: -1, rasterUs: 1)],
      ),
      throwsFormatException,
    );
  });
}
