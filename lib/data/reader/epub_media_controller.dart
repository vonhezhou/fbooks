import 'dart:async';
import 'dart:io';

import 'package:fbooks/application/reader/epub_original.dart';
import 'package:fbooks/data/audio/just_audio_engine.dart';
import 'package:fbooks/data/reader/epub_media_format.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:video_player/video_player.dart';

/// 原生解码器只接收应用生成的文件名。每次播放独占目录，退出后再删除。
class EpubMediaController extends VideoPlayerController {
  EpubMediaController._(super.file) : _directory = file.parent, super.file();

  final Directory _directory;

  static Future<VideoPlayerController> prepare(OriginalResource data) async {
    final extension = epubMediaExtension(data.mimeType);
    if (extension == null || !matchesEpubMedia(data.mimeType, data.bytes)) {
      throw const FormatException('Unsupported media');
    }
    final desktopAudio = Platform.isLinux || Platform.isWindows;
    if (desktopAudio && !data.mimeType.startsWith('audio/')) {
      throw UnsupportedError('Video playback unavailable');
    }
    final dir = await Directory.systemTemp.createTemp('fbooks-media-');
    try {
      final file = File('${dir.path}/clip.$extension');
      await file.writeAsBytes(data.bytes);
      if (desktopAudio) return _DesktopAudioController(file);
      return EpubMediaController._(file);
    } catch (_) {
      await dir.delete(recursive: true);
      rethrow;
    }
  }

  @override
  Future<void> dispose() async {
    try {
      await super.dispose();
    } finally {
      if (await _directory.exists()) await _directory.delete(recursive: true);
    }
  }
}

/// Linux 和 Windows 没有 video_player 注册，音频复用有声书的本地解码器。
class _DesktopAudioController extends EpubMediaController {
  _DesktopAudioController(super.file) : super._();

  final _engine = JustAudioEngine();
  StreamSubscription<AudioEngineState>? _events;
  bool _closed = false;

  @override
  Future<void> initialize() async {
    final duration = await _engine.load(Uri.parse(dataSource), Duration.zero);
    if (_closed) return;
    value = VideoPlayerValue(duration: duration, isInitialized: true);
    _events = _engine.changes.listen((state) {
      if (_closed) return;
      value = value.copyWith(
        position: state.position,
        isPlaying: state.playing && !state.completed,
        isCompleted: state.completed,
        errorDescription: state.error?.toString(),
      );
    });
  }

  @override
  Future<void> play() async {
    if (value.isCompleted) await _engine.seek(Duration.zero);
    if (!_closed) await _engine.play();
  }

  @override
  Future<void> pause() => _engine.pause();

  @override
  Future<void> setVolume(double volume) async {
    final level = volume.clamp(0.0, 1.0);
    await _engine.setVolume(level);
    if (!_closed) value = value.copyWith(volume: level);
  }

  @override
  Future<void> seekTo(Duration position) => _engine.seek(position);

  @override
  Future<void> dispose() async {
    if (_closed) return;
    _closed = true;
    try {
      await _events?.cancel();
      await _engine.close();
    } finally {
      await super.dispose();
    }
  }
}
