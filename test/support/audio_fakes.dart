import 'dart:async';

import 'package:fbooks/domain/audio/audio_playback.dart';

AudioTrack testAudioTrack(String id, {Duration position = Duration.zero}) =>
    AudioTrack(
      id: id,
      publicationId: 'book',
      title: id,
      location: Uri.file('/tmp/$id.mp3'),
      revision: List.filled(64, id == 'second' ? 'b' : 'a').join(),
      duration: const Duration(seconds: 30),
      position: position,
    );

class MemoryAudioTracks implements AudioTrackRepository {
  final items = <String, AudioTrack>{};
  final changes = StreamController<List<AudioTrack>>.broadcast(sync: true);
  bool failSave = false;
  @override
  Future<List<AudioTrack>> list(String publicationId) async =>
      items.values.where((t) => t.publicationId == publicationId).toList();
  @override
  Future<AudioTrack?> find(String id) async => items[id];
  @override
  Stream<List<AudioTrack>> watch(String publicationId) => Stream.multi((
    controller,
  ) {
    controller.add(
      items.values
          .where((track) => track.publicationId == publicationId)
          .toList(),
    );
    final subscription = changes.stream.listen((items) {
      controller.add(
        items.where((track) => track.publicationId == publicationId).toList(),
      );
    });
    controller.onCancel = subscription.cancel;
  });
  @override
  Future<AudioTrack?> resumeTrack(String publicationId) async => items.values
      .where(
        (track) =>
            track.publicationId == publicationId &&
            track.position > Duration.zero,
      )
      .lastOrNull;
  @override
  Future<AudioTrack> attachPrimary(
    AudioTrack track, {
    bool restart = false,
  }) async {
    items[track.id] = track;
    changes.add(items.values.toList());
    return track;
  }

  @override
  Future<List<AudioTrack>> add(
    List<AudioTrack> tracks, {
    Map<String, Uri?> repairLocations = const {},
  }) async {
    for (final track in tracks) {
      items[track.id] = track;
    }
    changes.add(items.values.toList());
    return tracks;
  }

  @override
  Future<void> saveProgress(
    String id, {
    required String revision,
    required Duration position,
    required Duration duration,
    required double rate,
  }) async {
    if (failSave) throw StateError('Disk full');
    final old = items[id];
    if (old == null || old.revision != revision) {
      throw StateError('Track missing');
    }
    items[id] = AudioTrack(
      id: old.id,
      publicationId: old.publicationId,
      title: old.title,
      location: old.location,
      assetId: old.assetId,
      isPrimary: old.isPrimary,
      revision: old.revision,
      duration: duration,
      position: position,
      rate: rate,
    );
    changes.add(items.values.toList());
  }

  @override
  Future<AudioTrack?> delete(String publicationId, String id) async {
    final old = items[id];
    if (old?.publicationId != publicationId) return null;
    items.remove(id);
    changes.add(items.values.toList());
    return old;
  }
}

class TestAudioSelection implements AudioSelectionRepository {
  String? value;
  @override
  Future<String?> load() async => value;
  @override
  Future<void> save(String? id) async {
    value = id;
  }
}

class TestAudioInspector implements AudioFileInspector {
  bool seekable = true;
  @override
  Future<bool> supportsSeeking(Uri file) async => seekable;

  bool changed = false;
  bool missing = false;
  @override
  Future<Duration> inspect(Uri file) async => const Duration(seconds: 30);
  @override
  Future<String> revision(Uri file) async {
    if (missing) throw StateError('File missing');
    return List.filled(
      64,
      changed
          ? 'c'
          : file.path.contains('second')
          ? 'b'
          : 'a',
    ).join();
  }
}

class TestAudioEngine implements AudioEngine {
  final loadPositions = <Duration>[];
  final seekPositions = <Duration>[];
  final events = StreamController<AudioEngineState>.broadcast(sync: true);
  @override
  AudioEngineState state = const AudioEngineState(
    position: Duration.zero,
    duration: Duration.zero,
    playing: false,
  );
  @override
  Stream<AudioEngineState> get changes => events.stream;
  Completer<void>? loadGate;
  void at(Duration position, {bool playing = true, bool completed = false}) {
    state = AudioEngineState(
      position: position,
      duration: state.duration > Duration.zero
          ? state.duration
          : const Duration(seconds: 30),
      playing: playing,
      completed: completed,
    );
    events.add(state);
  }

  @override
  Future<Duration> load(
    Uri file,
    Duration position, {
    Duration? clipStart,
    Duration? clipEnd,
  }) async {
    loadPositions.add(position);
    await loadGate?.future;
    state = AudioEngineState(
      position: position,
      duration: clipEnd ?? const Duration(seconds: 30),
      playing: false,
    );
    return state.duration;
  }

  @override
  Future<void> play() async => at(state.position);
  @override
  Future<void> pause() async {
    state = AudioEngineState(
      position: state.position,
      duration: state.duration,
      playing: false,
    );
  }

  @override
  Future<void> seek(Duration position) async {
    seekPositions.add(position);
    at(position, playing: false);
  }

  @override
  Future<void> setRate(double rate) async {}
  @override
  Future<void> close() => events.close();
}

class TestAudioMedia implements AudioMedia {
  bool active = false;
  late Future<void> Function(Duration) seekTrack;
  @override
  Future<void> initializeAudio({
    required Future<void> Function() play,
    required Future<void> Function() pause,
    required Future<void> Function() stop,
    required Future<void> Function() next,
    required Future<void> Function() previous,
    required Future<void> Function(int) select,
    required Future<void> Function(Duration) seek,
  }) async {
    seekTrack = seek;
  }
  @override
  Future<void> setAudioActive(bool value) async {
    active = value;
  }

  @override
  void updateAudio(AudioPlayback value) {}
}
