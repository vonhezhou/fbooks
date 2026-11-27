import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/epub_open_performance_metrics.dart';

final source = TextRange(
  chapterKey: 'source:chapter',
  revision: 'v1-text',
  start: 40,
  end: 60,
);
const clocks = <EpubFrameClockSample>[
  (engineUs: 9000000, monotonicUs: 100000, uncertaintyUs: 0),
  (engineUs: 9100000, monotonicUs: 200000, uncertaintyUs: 0),
];
const tap = (
  monotonicUs: 120000,
  pointer: 1,
  kind: 'touch',
  acceptedCoverTap: true,
  readerWorkStartsSinceArm: 0,
);
EpubReadableFrame visible({
  int start = 9070000,
  int? observed,
  bool registered = true,
  bool navigation = true,
  bool hit = true,
  bool resolved = true,
  String book = 'book',
  TextRange? range,
}) => (
  frameNumber: start,
  observedMonotonicUs: observed ?? start + 5000 - 8900000,
  publicationId: book,
  sourceChapterLength: 100,
  visibleSourceRange:
      range ??
      TextRange(
        chapterKey: 'source:chapter',
        revision: 'v1-text',
        start: 40,
        end: 41,
      ),
  positionResolved: resolved,
  sourceGlyphHit: hit,
  selectionRegistered: registered,
  navigationReady: navigation,
);
EpubRasterFrame raster(int start, int finish) => (
  frameNumber: start,
  engineFrameStartUs: start,
  buildFinishUs: start + 3000,
  rasterStartUs: start + 4000,
  rasterFinishUs: finish,
);
EpubOpenMetrics evaluate({
  TextRange? expected,
  EpubOpenTap inputTap = tap,
  List<EpubFrameClockSample> samples = clocks,
  List<EpubReadableFrame>? observations,
  List<EpubRasterFrame>? frames,
}) => evaluateEpubOpenMetrics(
  publicationId: 'book',
  expectedSource: expected ?? source,
  tap: inputTap,
  clocks: samples,
  observations: observations ?? [visible()],
  rasterFrames: frames ?? [raster(9070000, 9085000)],
  maxClockResidualUs: 1000,
);
Matcher rejected(EpubOpenMeasurementFailure reason) => throwsA(
  isA<EpubOpenMeasurementRejected>().having(
    (error) => error.reason,
    'reason',
    reason,
  ),
);

void main() {
  test('correlates engine epochs without using delayed callback time as raster completion', () {
    final sample = correlateEpubRasterClock(
      engineRasterFinishUs: 9000000,
      rasterFinishWallUs: 1000000000,
      sampleWallUs: 1000100000,
      sampleMonotonicBeforeUs: 199990,
      sampleMonotonicAfterUs: 200010,
    );
    expect(sample.engineUs, 9100000);
    expect(sample.monotonicUs, 200000);
    expect(sample.uncertaintyUs, 10);
    expect(
      () => correlateEpubRasterClock(
        engineRasterFinishUs: 9000000,
        rasterFinishWallUs: 1000000000,
        sampleWallUs: 1000100000,
        sampleMonotonicBeforeUs: 200010,
        sampleMonotonicAfterUs: 199990,
      ),
      rejected(EpubOpenMeasurementFailure.unstableClock),
    );
  });
  test(
    'large calibration sampling uncertainty cannot produce a precise latency',
    () {
      expect(
        () => evaluate(
          samples: [
            (engineUs: 9000000, monotonicUs: 100000, uncertaintyUs: 2000),
            (engineUs: 9100000, monotonicUs: 200000, uncertaintyUs: 2000),
          ],
        ),
        rejected(EpubOpenMeasurementFailure.unstableClock),
      );
    },
  );
  test('maps clock epochs and ends at the matching raster frame, not callback delivery', () {
    final metrics = evaluate();
    expect(metrics.openToReadableUs, 65000);
    expect(metrics.openToInteractiveUs, 65000);
    expect(metrics.readableFrameStartUs, 9070000);
    expect(metrics.clockResidualUs, 0);
  });
  test(
    'a correct frame whose interval began before the tap may finish after it',
    () {
      final result = evaluate(
        observations: [visible(start: 9010000, observed: 128000)],
        frames: [
          (
            frameNumber: 9010000,
            engineFrameStartUs: 9010000,
            buildFinishUs: 9025000,
            rasterStartUs: 9026000,
            rasterFinishUs: 9030000,
          ),
        ],
      );
      expect(result.openToReadableUs, 10000);
    },
  );
  test('a chapter-end cursor requires the actual final source glyph', () {
    final end = TextRange(
      chapterKey: 'source:chapter',
      revision: 'v1-text',
      start: 100,
      end: 100,
    );
    final last = visible(
      range: TextRange(
        chapterKey: 'source:chapter',
        revision: 'v1-text',
        start: 99,
        end: 100,
      ),
    );
    expect(
      evaluate(expected: end, observations: [last]).openToReadableUs,
      65000,
    );
    expect(
      () => evaluate(expected: end),
      rejected(EpubOpenMeasurementFailure.notReadable),
    );
  });
  test('does not report a prewarmed reader as a cover-to-content attempt', () {
    expect(
      () => evaluate(
        inputTap: (
          monotonicUs: 120000,
          pointer: 1,
          kind: 'touch',
          acceptedCoverTap: true,
          readerWorkStartsSinceArm: 1,
        ),
      ),
      rejected(EpubOpenMeasurementFailure.prewarmedReader),
    );
    expect(
      () => evaluate(
        inputTap: (
          monotonicUs: 120000,
          pointer: 1,
          kind: 'touch',
          acceptedCoverTap: false,
          readerWorkStartsSinceArm: 0,
        ),
      ),
      rejected(EpubOpenMeasurementFailure.invalidTap),
    );
  });
  test('rejects wrong book, changed source, wrong visible location and clipped phantom glyph', () {
    final wrong = [
      visible(book: 'another'),
      visible(hit: false),
      visible(resolved: false),
      visible(
        range: TextRange(
          chapterKey: 'source:chapter',
          revision: 'changed',
          start: 40,
          end: 41,
        ),
      ),
      visible(
        range: TextRange(
          chapterKey: 'source:chapter',
          revision: 'v1-text',
          start: 0,
          end: 1,
        ),
      ),
      visible(
        range: TextRange(
          chapterKey: 'transient:band',
          revision: 'v1-text',
          start: 40,
          end: 41,
        ),
      ),
    ];
    for (final frame in wrong) {
      expect(
        () => evaluate(observations: [frame]),
        rejected(EpubOpenMeasurementFailure.notReadable),
      );
    }
  });
  test('missing or unrelated raster timing cannot turn renderer readiness into a displayed frame', () {
    expect(
      () => evaluate(frames: []),
      rejected(EpubOpenMeasurementFailure.missingRasterFrame),
    );
    expect(
      () => evaluate(frames: [raster(9060000, 9068000)]),
      rejected(EpubOpenMeasurementFailure.missingRasterFrame),
    );
  });
  test('keeps readable and interactive latency separate and ignores old frames before the tap', () {
    final result = evaluate(
      observations: [
        visible(start: 9010000),
        visible(registered: false),
        visible(start: 9090000),
      ],
      frames: [
        raster(9010000, 9018000),
        raster(9070000, 9085000),
        raster(9090000, 9098000),
      ],
    );
    expect(result.openToReadableUs, 65000);
    expect(result.openToInteractiveUs, 78000);
    expect(
      evaluate(observations: [visible(navigation: false)]).openToInteractiveUs,
      isNull,
    );
    final lateObservation = evaluate(observations: [visible(observed: 190000)]);
    expect(lateObservation.openToReadableUs, 65000);
    expect(lateObservation.openToInteractiveUs, 70000);
  });
  test('requires clock calibration before tap and through readiness and rejects drift', () {
    expect(
      () => evaluate(
        samples: [
          (engineUs: 9100000, monotonicUs: 200000, uncertaintyUs: 0),
          (engineUs: 9200000, monotonicUs: 300000, uncertaintyUs: 0),
        ],
      ),
      rejected(EpubOpenMeasurementFailure.missingClock),
    );
    expect(
      () => evaluate(
        samples: [
          (engineUs: 9000000, monotonicUs: 100000, uncertaintyUs: 0),
          (engineUs: 9010000, monotonicUs: 110000, uncertaintyUs: 0),
        ],
      ),
      rejected(EpubOpenMeasurementFailure.missingClock),
    );
    expect(
      () => evaluate(
        samples: [
          (engineUs: 9000000, monotonicUs: 100000, uncertaintyUs: 0),
          (engineUs: 9105000, monotonicUs: 200000, uncertaintyUs: 0),
        ],
      ),
      rejected(EpubOpenMeasurementFailure.unstableClock),
    );
  });
  test('rejects malformed or duplicate raster timestamps instead of publishing impossible latency', () {
    expect(
      () => evaluate(frames: [raster(9070000, 9071000)]),
      rejected(EpubOpenMeasurementFailure.invalidRasterFrame),
    );
    expect(
      () => evaluate(
        frames: [raster(9070000, 9085000), raster(9070000, 9086000)],
      ),
      rejected(EpubOpenMeasurementFailure.invalidRasterFrame),
    );
  });
}
