import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fbooks/data/audio/audio_duration_loader.dart';
import 'package:fbooks/data/audio/mp4_audio_chapter_reader.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';

bool _backendInitialized = false;

AudioPlayer _player() {
  if (!_backendInitialized) {
    JustAudioMediaKit.ensureInitialized();
    _backendInitialized = true;
  }
  return AudioPlayer(
    handleInterruptions: false,
    handleAudioSessionActivation: false,
    androidApplyAudioAttributes: false,
  );
}

class JustAudioFileInspector implements AudioFileInspector {
  @override
  Future<bool> supportsSeeking(Uri file) async =>
      !Platform.isAndroid || await mp4AudioSupportsAndroidSeeking(file);

  @override
  Future<Duration> inspect(Uri file) async {
    final player = _player();
    try {
      return await loadAudioDuration(
        load: () => player.setFilePath(file.toFilePath()),
        durationStream: player.durationStream,
      );
    } finally {
      await player.dispose();
    }
  }

  @override
  Future<String> revision(Uri file) async =>
      (await sha256.bind(File.fromUri(file).openRead()).first).toString();
}

class JustAudioEngine implements AudioEngine {
  AudioPlayer? _audio;
  Duration _clipStart = Duration.zero;
  final _changes = StreamController<AudioEngineState>.broadcast(sync: true);
  final _subscriptions = <StreamSubscription<dynamic>>[];
  @override
  Stream<AudioEngineState> get changes => _changes.stream;
  @override
  AudioEngineState get state => AudioEngineState(
    position: (_audio?.position ?? Duration.zero) + _clipStart,
    duration: (_audio?.duration ?? Duration.zero) + _clipStart,
    playing: _audio?.playing ?? false,
    completed: _audio?.processingState == ProcessingState.completed,
  );

  @override
  Future<Duration> load(
    Uri file,
    Duration position, {
    Duration? clipStart,
    Duration? clipEnd,
  }) async {
    if (_audio == null) {
      final player = _audio = _player();
      void emit() {
        if (!_changes.isClosed) _changes.add(state);
      }

      _subscriptions.addAll([
        player
            .createPositionStream(
              minPeriod: const Duration(milliseconds: 250),
              maxPeriod: const Duration(milliseconds: 250),
            )
            .listen((_) => emit()),
        player.playerStateStream.listen((_) => emit()),
        player.errorStream.listen((error) {
          if (!_changes.isClosed) {
            _changes.add(
              AudioEngineState(
                position: state.position,
                duration: state.duration,
                playing: false,
                error: error,
              ),
            );
          }
        }),
      ]);
    }
    _clipStart = clipStart ?? Duration.zero;
    final source = AudioSource.uri(file);
    final duration = await loadAudioDuration(
      load: () => _audio!.setAudioSource(
        clipStart == null && clipEnd == null
            ? source
            : ClippingAudioSource(
                child: source,
                start: clipStart,
                end: clipEnd,
              ),
        initialPosition: position - _clipStart,
      ),
      durationStream: _audio!.durationStream,
    );
    return duration + _clipStart;
  }

  @override
  Future<void> play() async {
    unawaited(
      _audio!.play().catchError((Object error) {
        if (!_changes.isClosed) {
          _changes.add(
            AudioEngineState(
              position: state.position,
              duration: state.duration,
              playing: false,
              error: error,
            ),
          );
        }
      }),
    );
  }

  @override
  Future<void> pause() async => _audio?.pause();
  @override
  Future<void> seek(Duration position) async =>
      _audio?.seek(position - _clipStart);
  Future<void> setVolume(double volume) async => _audio?.setVolume(volume);

  @override
  Future<void> setRate(double rate) async => _audio?.setSpeed(rate);
  @override
  Future<void> close() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _audio?.dispose();
    await _changes.close();
  }
}
