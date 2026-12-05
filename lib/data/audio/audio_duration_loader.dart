import 'dart:async';

Future<Duration> loadAudioDuration({
  required Future<Duration?> Function() load,
  required Stream<Duration?> durationStream,
  Duration metadataTimeout = const Duration(seconds: 3),
}) async {
  final duration = await load();
  if (duration != null) {
    if (duration <= Duration.zero) {
      throw StateError('Audio duration unavailable');
    }
    return duration;
  }

  // ready 可以早于碎片音频的时长发现。加载完成后再订阅重放当前值的流，
  // 避免复用播放器时收进上一文件的时长；三秒覆盖原生暂停态的一秒缓冲检查。
  final discovered = Completer<Duration>();
  final subscription = durationStream.listen(
    (value) {
      if (value != null && value > Duration.zero && !discovered.isCompleted) {
        discovered.complete(value);
      }
    },
    onError: (Object error, StackTrace stack) {
      if (!discovered.isCompleted) discovered.completeError(error, stack);
    },
    onDone: () {
      if (!discovered.isCompleted) {
        discovered.completeError(StateError('Audio duration unavailable'));
      }
    },
  );
  try {
    return await discovered.future.timeout(
      metadataTimeout,
      onTimeout: () => throw StateError('Audio duration unavailable'),
    );
  } finally {
    await subscription.cancel();
  }
}
