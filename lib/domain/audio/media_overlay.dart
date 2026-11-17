import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

/// 出版物声明的音频片段，按 spine 和 SMIL 文档顺序播放。
class MediaOverlayCue {
  const MediaOverlayCue({
    required this.audioResource,
    required this.begin,
    required this.locator,
    required this.text,
    this.end,
  });
  final String audioResource;
  final Duration begin;
  final Duration? end;
  final TextOffsetLocator locator;
  final String text;
}

class MediaOverlayPlan {
  const MediaOverlayPlan({required this.revision, required this.cues});
  final String revision;
  final List<MediaOverlayCue> cues;
}

class MediaOverlayCheckpoint {
  const MediaOverlayCheckpoint({
    required this.publicationId,
    required this.revision,
    required this.cueIndex,
    required this.position,
    this.rate = 1,
    this.follow = true,
  });
  final String publicationId;
  final String revision;
  final int cueIndex;
  final Duration position;
  final double rate;
  final bool follow;
}

abstract interface class MediaOverlayProgressRepository {
  Future<MediaOverlayCheckpoint?> load([String? publicationId]);
  Future<void> save(MediaOverlayCheckpoint? checkpoint);
}

class MediaOverlayPlayback {
  const MediaOverlayPlayback({
    this.publicationId,
    this.title = '',
    this.plan,
    this.cueIndex = 0,
    this.position = Duration.zero,
    this.end = Duration.zero,
    this.rate = 1,
    this.follow = true,
    this.status = AudioPlaybackStatus.idle,
    this.error,
  });
  final String? publicationId;
  final String title;
  final MediaOverlayPlan? plan;
  final int cueIndex;
  final Duration position;
  final Duration end;
  final double rate;
  final bool follow;
  final AudioPlaybackStatus status;
  final Object? error;
  MediaOverlayCue? get cue => plan == null || cueIndex >= plan!.cues.length
      ? null
      : plan!.cues[cueIndex];
  bool get running =>
      status == AudioPlaybackStatus.playing ||
      status == AudioPlaybackStatus.loading;
}
