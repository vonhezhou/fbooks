import 'package:fbooks/domain/reading/reading_locator.dart';

class SpeechVoice {
  const SpeechVoice({
    required this.id,
    required this.name,
    required this.locale,
  });
  final String id;
  final String name;
  final String locale;
}

abstract interface class SpeechEngine {
  Future<List<SpeechVoice>> initialize();

  /// 完成朗读时返回 true，被停止时返回 false。
  Future<bool> speak(String text, SpeechVoice voice, double rate);
  Future<void> stop();
}

class SpeechQueueItem {
  const SpeechQueueItem({
    required this.publicationId,
    required this.title,
    required this.locator,
  });
  final String publicationId;
  final String title;
  final TextOffsetLocator locator;

  SpeechQueueItem at(TextOffsetLocator value) => SpeechQueueItem(
    publicationId: publicationId,
    title: title,
    locator: value,
  );
}

class SpeechCheckpoint {
  const SpeechCheckpoint({
    this.queue = const [],
    this.index = 0,
    this.voiceId,
    this.rate = .5,
  });
  final List<SpeechQueueItem> queue;
  final int index;
  final String? voiceId;
  final double rate;
}

abstract interface class SpeechPlaybackRepository {
  Future<SpeechCheckpoint> load();
  Future<void> save(SpeechCheckpoint value);
}

enum SpeechPlaybackStatus { idle, loading, playing, paused, completed, failed }

class SpeechPlayback {
  const SpeechPlayback({
    this.checkpoint = const SpeechCheckpoint(),
    this.status = SpeechPlaybackStatus.idle,
    this.voices = const [],
    this.passage = '',
    this.error,
  });
  final SpeechCheckpoint checkpoint;
  final SpeechPlaybackStatus status;
  final List<SpeechVoice> voices;
  final String passage;
  final Object? error;
  SpeechQueueItem? get current =>
      checkpoint.queue.isEmpty ? null : checkpoint.queue[checkpoint.index];
  bool get running =>
      status == SpeechPlaybackStatus.playing ||
      status == SpeechPlaybackStatus.loading;
}
