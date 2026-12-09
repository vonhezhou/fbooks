import 'dart:async';

class AudioTrack {
  const AudioTrack({
    required this.id,
    required this.publicationId,
    required this.title,
    required this.location,
    required this.revision,
    required this.duration,
    this.sourceLocation,
    this.assetId,
    this.isPrimary = false,
    this.order,
    this.position = Duration.zero,
    this.rate = 1,
  });
  final String id;
  final String publicationId;
  final String title;
  final Uri? location;
  final Uri? sourceLocation;
  final String revision;
  final String? assetId;
  final bool isPrimary;
  final int? order;
  final Duration duration;
  final Duration position;
  final double rate;
  AudioTrack copyWith({
    String? id,
    String? publicationId,
    String? assetId,
    bool? isPrimary,
    int? order,
  }) => AudioTrack(
    id: id ?? this.id,
    publicationId: publicationId ?? this.publicationId,
    title: title,
    location: location,
    sourceLocation: sourceLocation,
    revision: revision,
    assetId: assetId ?? this.assetId,
    isPrimary: isPrimary ?? this.isPrimary,
    order: order ?? this.order,
    duration: duration,
    position: position,
    rate: rate,
  );
}

abstract interface class AudioTrackRepository {
  Future<List<AudioTrack>> list(String publicationId);
  Stream<List<AudioTrack>> watch(String publicationId);
  Future<AudioTrack?> find(String id);
  Future<AudioTrack?> resumeTrack(String publicationId);
  Future<AudioTrack> attachPrimary(AudioTrack track, {bool restart = false});

  /// 整批提交资源与配对关系，同一本书按内容去重并保持导入顺序。
  Future<List<AudioTrack>> add(
    List<AudioTrack> tracks, {
    Map<String, Uri?> repairLocations = const {},
  });
  Future<void> saveProgress(
    String id, {
    required String revision,
    required Duration position,
    required Duration duration,
    required double rate,
  });
  Future<AudioTrack?> delete(String publicationId, String id);
}

enum AudioPlaybackStatus { idle, loading, playing, paused, completed, failed }

class AudioPlayback {
  const AudioPlayback({
    this.track,
    this.tracks = const [],
    this.bookTitle = '',
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.rate = 1,
    this.status = AudioPlaybackStatus.idle,
    this.canSeek = true,
    this.error,
  });
  final AudioTrack? track;
  final List<AudioTrack> tracks;
  final String bookTitle;
  final Duration position;
  final Duration duration;
  final double rate;
  final AudioPlaybackStatus status;
  final bool canSeek;
  final Object? error;
  bool get running =>
      status == AudioPlaybackStatus.playing ||
      status == AudioPlaybackStatus.loading;
}

class AudioEngineState {
  const AudioEngineState({
    required this.position,
    required this.duration,
    required this.playing,
    this.completed = false,
    this.error,
  });
  final Duration position;
  final Duration duration;
  final bool playing;
  final bool completed;
  final Object? error;
}

abstract interface class AudioEngine {
  AudioEngineState get state;
  Stream<AudioEngineState> get changes;
  Future<Duration> load(
    Uri file,
    Duration position, {
    Duration? clipStart,
    Duration? clipEnd,
  });
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> setRate(double rate);
  Future<void> close();
}

abstract interface class AudioFileInspector {
  Future<Duration> inspect(Uri file);
  Future<String> revision(Uri file);
  Future<bool> supportsSeeking(Uri file);
}

abstract interface class AudioSelectionRepository {
  Future<String?> load();
  Future<void> save(String? trackId);
}

abstract interface class AudioMedia {
  Future<void> initializeAudio({
    required Future<void> Function() play,
    required Future<void> Function() pause,
    required Future<void> Function() stop,
    required Future<void> Function() next,
    required Future<void> Function() previous,
    required Future<void> Function(int) select,
    required Future<void> Function(Duration) seek,
  });
  Future<void> setAudioActive(bool active);
  void updateAudio(AudioPlayback playback);
}
