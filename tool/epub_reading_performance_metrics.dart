/// 在实际阅读帧中登记的引擎帧号及该帧的设备刷新率。
typedef EpubReadingFrameRegistration = ({
  int frameNumber,
  double refreshRateHz,
});

typedef EpubReadingFrameTiming = ({int frameNumber, int buildUs, int rasterUs});

/// 只统计已登记的实际阅读帧，允许 timings 分批、乱序和迟到。
///
/// 关闭采集前必须排空登记帧；缺失／重复不能悄悄从分母中移除。
/// 刷新率变化时分别判断各组的 build／raster P95，不相加。
Map<String, Object> calculateEpubReadingFrameMetrics({
  required Iterable<EpubReadingFrameRegistration> registrations,
  required Iterable<EpubReadingFrameTiming> timings,
}) {
  final rates = <int, double>{};
  for (final frame in registrations) {
    if (frame.frameNumber < 0 ||
        !frame.refreshRateHz.isFinite ||
        frame.refreshRateHz <= 0 ||
        rates.containsKey(frame.frameNumber)) {
      throw const FormatException('Invalid reading frame registration');
    }
    rates[frame.frameNumber] = frame.refreshRateHz;
  }
  if (rates.isEmpty) {
    throw const FormatException('No registered reading frames');
  }
  final first = rates.keys.reduce((a, b) => a < b ? a : b);
  final last = rates.keys.reduce((a, b) => a > b ? a : b);
  final matched = <int, EpubReadingFrameTiming>{};
  for (final frame in timings) {
    // 上一阶段的帧可能在阅读开始后才送达，不能计入阅读分布。
    if (!rates.containsKey(frame.frameNumber)) {
      if (frame.frameNumber >= first && frame.frameNumber <= last) {
        throw const FormatException(
          'Unregistered engine frame inside reading interval',
        );
      }
      continue;
    }
    if (frame.buildUs < 0 ||
        frame.rasterUs < 0 ||
        matched.containsKey(frame.frameNumber)) {
      throw const FormatException('Invalid reading frame timing');
    }
    matched[frame.frameNumber] = frame;
  }
  if (matched.length != rates.length) {
    throw const FormatException('Missing reading frame timings');
  }
  final groups = <double, List<EpubReadingFrameTiming>>{};
  for (final entry in matched.entries) {
    (groups[rates[entry.key]!] ??= []).add(entry.value);
  }
  final orderedRates = groups.keys.toList()..sort();
  final summaries = <Map<String, Object>>[];
  for (final hz in orderedRates) {
    final frames = groups[hz]!;
    final builds = frames.map((f) => f.buildUs).toList()..sort();
    final rasters = frames.map((f) => f.rasterUs).toList()..sort();
    final index = (frames.length * 0.95).ceil() - 1;
    final budget = 1000000 / hz;
    final buildOver = builds.where((us) => us > budget).length;
    final rasterOver = rasters.where((us) => us > budget).length;
    summaries.add({
      'refreshRateHz': hz,
      'frameBudgetUs': budget,
      'frameCount': frames.length,
      'buildP95Us': builds[index],
      'rasterP95Us': rasters[index],
      'buildMaxUs': builds.last,
      'rasterMaxUs': rasters.last,
      'buildOverBudgetCount': buildOver,
      'rasterOverBudgetCount': rasterOver,
      'buildOverBudgetFraction': buildOver / frames.length,
      'rasterOverBudgetFraction': rasterOver / frames.length,
      'buildP95Passed': builds[index] <= budget,
      'rasterP95Passed': rasters[index] <= budget,
    });
  }
  return {
    'frameCount': matched.length,
    'refreshRateGroups': summaries,
    'allRefreshRateGroupsPassed': summaries.every(
      (g) => g['buildP95Passed'] == true && g['rasterP95Passed'] == true,
    ),
  };
}
