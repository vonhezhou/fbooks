import 'dart:async';
import 'dart:io';
import 'dart:ui' show Size;

import 'package:fbooks/application/reader/epub_original.dart';
import 'package:fbooks/data/audio/just_audio_engine.dart';
import 'package:fbooks/data/reader/epub_media_format.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:flutter/scheduler.dart';
import 'package:media_kit/media_kit.dart' as kit;
import 'package:media_kit_video/media_kit_video.dart' as video;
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
    final dir = await Directory.systemTemp.createTemp('fbooks-media-');
    try {
      final file = File('${dir.path}/clip.$extension');
      await file.writeAsBytes(data.bytes);
      if (Platform.isLinux || Platform.isWindows) {
        if (data.mimeType.startsWith('audio/')) {
          return _DesktopAudioController(file);
        }
        kit.MediaKit.ensureInitialized();
        return _DesktopVideoController(file);
      }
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

video.VideoController? desktopVideoOutput(VideoPlayerController controller) =>
    controller is _DesktopVideoController ? controller.output : null;

/// 复用正文和弹窗的控制逻辑。桌面视频由 mpv 输出到 Flutter 纹理。
class _DesktopVideoController extends EpubMediaController {
  _DesktopVideoController(super.file) : super._();

  final _player = kit.Player(
    configuration: const kit.PlayerConfiguration(protocolWhitelist: ['file']),
  );
  late final output = video.VideoController(
    _player,
    // 无可用硬解设备的桌面会话中，mpv 自动探测会先报错再回退。
    // 书内短视频使用软件解码，保留纹理输出的硬件加速。
    configuration: const video.VideoControllerConfiguration(hwdec: 'no'),
  );
  final _subscriptions = <StreamSubscription<dynamic>>[];
  final _ready = Completer<void>();
  bool _closed = false;

  void _update(Object? _) {
    if (_closed || value.hasError) return;
    final state = _player.state;
    final width = state.width ?? 0;
    final height = state.height ?? 0;
    if (width <= 0 || height <= 0 || state.duration <= Duration.zero) return;
    value = VideoPlayerValue(
      duration: state.duration,
      size: Size(width.toDouble(), height.toDouble()),
      position: state.position,
      volume: state.volume / 100,
      isInitialized: true,
      isPlaying: state.playing && !state.completed,
      isCompleted: state.completed,
      isBuffering: state.buffering,
    );
    if (!_ready.isCompleted) _ready.complete();
  }

  @override
  Future<void> initialize() async {
    final events = _player.stream;
    _subscriptions.addAll([
      events.width.listen(_update),
      events.height.listen(_update),
      events.duration.listen(_update),
      events.position.listen(_update),
      events.playing.listen(_update),
      events.completed.listen(_update),
      events.volume.listen(_update),
      events.buffering.listen(_update),
      events.error.listen((error) {
        if (_closed) return;
        value = VideoPlayerValue.erroneous(error);
        if (!_ready.isCompleted) _ready.complete();
      }),
    ]);
    // 纹理创建在下一帧末尾执行，静止的阅读页也要主动请求一帧。
    final surface = output.platform.future;
    SchedulerBinding.instance.ensureVisualUpdate();
    await surface;
    if (_closed) return;
    await _player.open(kit.Media(dataSource), play: false);
    await _ready.future;
    if (!_closed && value.hasError) throw StateError('Video unavailable');
  }

  @override
  Future<void> play() async {
    if (value.isCompleted) await seekTo(Duration.zero);
    if (!_closed) await _player.play();
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seekTo(Duration position) => _player.seek(position);

  @override
  Future<void> setVolume(double volume) =>
      _player.setVolume(volume.clamp(0.0, 1.0) * 100);

  @override
  Future<void> dispose() async {
    if (_closed) return;
    _closed = true;
    if (!_ready.isCompleted) _ready.complete();
    try {
      await Future.wait(_subscriptions.map((event) => event.cancel()));
      await _player.dispose();
    } finally {
      await super.dispose();
    }
  }
}
