import 'dart:math' as math;

import 'package:fbooks/domain/reading/reading_locator.dart';

/// 同时点的引擎与本地单调时钟读数，包含同步采样的误差上界。
typedef EpubFrameClockSample = ({
  int engineUs,
  int monotonicUs,
  int uncertaintyUs,
});

/// 利用同一 raster 帧的引擎／墙钟配对校准本地时钟。
///
/// 墙钟仅用于不同 epoch 的桥接，最终耗时仍在引擎单调时间轴相减。
/// 前后校准残差用于发现墙钟调整；不把延迟送达的 timings 回调当帧结束。
EpubFrameClockSample correlateEpubRasterClock({
  required int engineRasterFinishUs,
  required int rasterFinishWallUs,
  required int sampleWallUs,
  required int sampleMonotonicBeforeUs,
  required int sampleMonotonicAfterUs,
}) {
  if (engineRasterFinishUs < 0 ||
      rasterFinishWallUs < 0 ||
      sampleWallUs < 0 ||
      sampleMonotonicBeforeUs < 0 ||
      sampleMonotonicAfterUs < sampleMonotonicBeforeUs) {
    throw const EpubOpenMeasurementRejected(
      EpubOpenMeasurementFailure.unstableClock,
    );
  }
  final span = sampleMonotonicAfterUs - sampleMonotonicBeforeUs;
  return (
    engineUs: engineRasterFinishUs + sampleWallUs - rasterFinishWallUs,
    monotonicUs: sampleMonotonicBeforeUs + span ~/ 2,
    uncertaintyUs: (span + 1) ~/ 2,
  );
}

/// 封面实际点击的接受点，阅读工作启动数从本轮书库就绪／arm 起计算。
typedef EpubOpenTap = ({
  int monotonicUs,
  int pointer,
  String kind,
  bool acceptedCoverTap,
  int readerWorkStartsSinceArm,
});

/// 来源证明由正式正文索引和实际命中测试产生，不能从标题或引文搜索推断。
typedef EpubReadableFrame = ({
  int frameNumber,
  int observedMonotonicUs,
  String publicationId,
  int sourceChapterLength,
  TextRange visibleSourceRange,
  bool positionResolved,
  bool sourceGlyphHit,
  bool selectionRegistered,
  bool navigationReady,
});

/// timestamp 必须取自 FrameTiming，不是 timings 回调送达时刻。
typedef EpubRasterFrame = ({
  int frameNumber,
  int engineFrameStartUs,
  int buildFinishUs,
  int rasterStartUs,
  int rasterFinishUs,
});

enum EpubOpenMeasurementFailure {
  invalidTap,
  prewarmedReader,
  missingClock,
  unstableClock,
  notReadable,
  missingRasterFrame,
  invalidRasterFrame,
}

class EpubOpenMeasurementRejected implements Exception {
  const EpubOpenMeasurementRejected(this.reason);
  final EpubOpenMeasurementFailure reason;
  @override
  String toString() => 'EpubOpenMeasurementRejected(${reason.name})';
}

class EpubOpenMetrics {
  const EpubOpenMetrics({
    required this.openToReadableUs,
    required this.openToInteractiveUs,
    required this.readableFrameStartUs,
    required this.clockResidualUs,
  });

  final int openToReadableUs;
  final int? openToInteractiveUs;
  final int readableFrameStartUs;
  final int clockResidualUs;
}

/// 判断真实的来源字形与其 raster 帧是否足以支持一次开书观测。
///
/// [maxClockResidualUs] 是仪器精度要求，不能用作产品开书达标阈值。
EpubOpenMetrics evaluateEpubOpenMetrics({
  required String publicationId,
  required TextRange expectedSource,
  required EpubOpenTap tap,
  required List<EpubFrameClockSample> clocks,
  required List<EpubReadableFrame> observations,
  required List<EpubRasterFrame> rasterFrames,
  required int maxClockResidualUs,
}) {
  Never reject(EpubOpenMeasurementFailure reason) =>
      throw EpubOpenMeasurementRejected(reason);
  if (!tap.acceptedCoverTap ||
      !{'touch', 'mouse'}.contains(tap.kind) ||
      tap.monotonicUs < 0 ||
      tap.pointer < 0) {
    reject(EpubOpenMeasurementFailure.invalidTap);
  }
  if (tap.readerWorkStartsSinceArm != 0) {
    reject(EpubOpenMeasurementFailure.prewarmedReader);
  }
  if (maxClockResidualUs < 0) throw ArgumentError.value(maxClockResidualUs);
  final beforeTap =
      clocks.where((clock) => clock.monotonicUs <= tap.monotonicUs).toList()
        ..sort((a, b) => a.monotonicUs.compareTo(b.monotonicUs));
  if (beforeTap.isEmpty || clocks.length < 2) {
    reject(EpubOpenMeasurementFailure.missingClock);
  }
  final reference = beforeTap.last;
  final offset = reference.engineUs - reference.monotonicUs;
  var residual = 0;
  for (final clock in clocks) {
    if (clock.engineUs < 0 ||
        clock.monotonicUs < 0 ||
        clock.uncertaintyUs < 0) {
      reject(EpubOpenMeasurementFailure.unstableClock);
    }
    residual = math.max(
      residual,
      (clock.engineUs - clock.monotonicUs - offset).abs() +
          clock.uncertaintyUs +
          reference.uncertaintyUs,
    );
  }
  if (residual > maxClockResidualUs) {
    reject(EpubOpenMeasurementFailure.unstableClock);
  }
  final tapEngineUs = tap.monotonicUs + offset;
  bool readable(EpubReadableFrame frame) {
    final source = frame.visibleSourceRange;
    final targetVisible =
        source.start <= expectedSource.start &&
        source.end > expectedSource.start;
    final atChapterEnd =
        expectedSource.start == frame.sourceChapterLength &&
        source.end == frame.sourceChapterLength &&
        source.start < source.end;
    return expectedSource.version == 1 &&
        frame.publicationId == publicationId &&
        frame.positionResolved &&
        frame.sourceGlyphHit &&
        source.version == expectedSource.version &&
        source.chapterKey == expectedSource.chapterKey &&
        source.revision == expectedSource.revision &&
        expectedSource.end <= frame.sourceChapterLength &&
        source.end <= frame.sourceChapterLength &&
        (targetVisible || atChapterEnd) &&
        frame.observedMonotonicUs >= tap.monotonicUs;
  }

  final candidates = observations.where(readable).toList()
    ..sort((a, b) => a.observedMonotonicUs.compareTo(b.observedMonotonicUs));
  if (candidates.isEmpty) reject(EpubOpenMeasurementFailure.notReadable);
  EpubReadableFrame? interactiveCandidate;
  for (final candidate in candidates) {
    if (candidate.selectionRegistered && candidate.navigationReady) {
      interactiveCandidate = candidate;
      break;
    }
  }
  final through =
      interactiveCandidate?.observedMonotonicUs ??
      candidates.first.observedMonotonicUs;
  if (!clocks.any((clock) => clock.monotonicUs >= through)) {
    reject(EpubOpenMeasurementFailure.missingClock);
  }
  final rasterByNumber = <int, EpubRasterFrame>{};
  for (final frame in rasterFrames) {
    if (frame.engineFrameStartUs > frame.buildFinishUs ||
        frame.buildFinishUs > frame.rasterStartUs ||
        frame.rasterStartUs > frame.rasterFinishUs ||
        rasterByNumber.containsKey(frame.frameNumber)) {
      reject(EpubOpenMeasurementFailure.invalidRasterFrame);
    }
    rasterByNumber[frame.frameNumber] = frame;
  }
  final first = candidates.first;
  final raster = rasterByNumber[first.frameNumber];
  if (raster == null) reject(EpubOpenMeasurementFailure.missingRasterFrame);
  if (raster.buildFinishUs < tapEngineUs ||
      raster.rasterFinishUs < tapEngineUs) {
    reject(EpubOpenMeasurementFailure.invalidRasterFrame);
  }
  int? interactive;
  final candidate = interactiveCandidate;
  if (candidate != null) {
    final complete = rasterByNumber[candidate.frameNumber];
    if (complete == null) reject(EpubOpenMeasurementFailure.missingRasterFrame);
    interactive =
        math.max(
          complete.rasterFinishUs,
          candidate.observedMonotonicUs + offset,
        ) -
        tapEngineUs;
  }
  return EpubOpenMetrics(
    openToReadableUs: raster.rasterFinishUs - tapEngineUs,
    openToInteractiveUs: interactive,
    readableFrameStartUs: raster.engineFrameStartUs,
    clockResidualUs: residual,
  );
}
