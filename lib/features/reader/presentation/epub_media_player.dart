import 'dart:async';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/reader/epub_original.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:fbooks/features/audio/presentation/audio_player.dart'
    show audioTime;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

/// 弹窗属于打开它的章节。跟随朗读等外部跳转也必须关闭它。
class EpubMediaDialog {
  DialogRoute<void>? _route;

  Future<void> show(
    BuildContext context,
    FlowReadingSession session,
    int chapter, {
    EpubChapterMedia? source,
    int? index,
  }) async {
    if (_route != null) return;
    final route = DialogRoute<void>(
      context: context,
      builder: (_) => _Player(session, chapter, source, index),
    );
    _route = route;
    try {
      await Navigator.of(context).push(route);
    } finally {
      if (identical(_route, route)) _route = null;
    }
  }

  void close() {
    final route = _route;
    _route = null;
    if (route == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (route.isActive) route.navigator?.removeRoute(route);
    });
  }
}

class _Player extends ConsumerStatefulWidget {
  const _Player(this.session, this.chapter, this.source, this.index);
  final FlowReadingSession session;
  final int chapter;
  final EpubChapterMedia? source;
  final int? index;

  @override
  ConsumerState<_Player> createState() => _PlayerState();
}

class _PlayerState extends ConsumerState<_Player> {
  EpubOriginal? _owned;
  EpubChapterMedia? _source;
  VideoPlayerController? _controller;
  Completer<void>? _cancelInitialization;
  bool _failed = false;
  bool _loading = true;
  bool _video = false;
  double? _drag;
  int _seekRevision = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_guard(_open));
  }

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      if (!mounted) return;
      final controller = _controller;
      setState(() {
        _failed = true;
        _controller = null;
      });
      await controller?.dispose();
    }
  }

  Future<void> _open() async {
    if (!const {
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.macOS,
    }.contains(defaultTargetPlatform)) {
      throw UnsupportedError('EPUB playback unavailable');
    }
    _source = widget.source;
    if (_source == null) {
      final open = ref.read(openEpubOriginalProvider);
      final source = await open(widget.session, widget.chapter, () => !mounted);
      if (!mounted) return source.close();
      _owned = source;
      await source.read(source.location);
      if (!mounted) return;
      _source = source as EpubChapterMedia;
    }
    final items = _source!.media;

    if (widget.index != null || items.length == 1) {
      await _play(widget.index ?? 0);
    } else {
      setState(() => _loading = false);
    }
  }

  Future<void> _play(int index) async {
    setState(() => _loading = true);
    final data = await _source!.readMedia(index);
    if (!mounted) return;
    if (data == null) throw StateError('Media unavailable');
    _video = _source!.media[index].video;
    final controller = await ref.read(prepareEpubMediaProvider)(data);
    if (!mounted) return controller.dispose();
    _controller = controller;
    await _initialize(controller);
    if (!mounted) return;
    setState(() => _loading = false);
    await _resume(controller);
  }

  Future<void> _initialize(VideoPlayerController controller) async {
    // 不支持的本地视频可能只收到结束事件，或始终收不到就绪和错误事件。
    final cancel = _cancelInitialization = Completer<void>();
    void checkEnd() {
      final value = controller.value;
      if (!value.isInitialized && value.isCompleted && !cancel.isCompleted) {
        cancel.completeError(StateError('Media ended before initialization'));
      }
    }

    controller.addListener(checkEnd);
    try {
      await Future.any([
        cancel.future,
        controller.initialize(),
      ]).timeout(const Duration(seconds: 15));
    } finally {
      controller.removeListener(checkEnd);
      _cancelInitialization = null;
    }
  }

  Future<void> _resume(VideoPlayerController controller) async {
    await ref.read(sharedPlaybackMediaProvider).pauseForChapterMedia();
    if (mounted) await controller.play();
  }

  @override
  void dispose() {
    final cancel = _cancelInitialization;
    if (cancel != null && !cancel.isCompleted) cancel.complete();
    unawaited(_owned?.close());
    unawaited(_controller?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      strings.epubMedia,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const CloseButton(),
                ],
              ),
              Flexible(child: SingleChildScrollView(child: _content(strings))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content(AppLocalizations strings) {
    final unavailable = Text(strings.epubMediaUnavailable);
    if (_failed) return unavailable;
    if (_loading) return const CircularProgressIndicator();
    final controller = _controller;
    if (controller == null) {
      if (_source!.media.isEmpty) return Text(strings.epubMediaEmpty);
      return Column(
        children: [
          for (final (index, item) in _source!.media.indexed)
            ListTile(
              leading: Icon(
                item.video ? Icons.movie_outlined : Icons.audiotrack,
              ),
              title: Text(
                item.label.isEmpty
                    ? '${item.video ? strings.epubVideo : strings.epubAudio} ${index + 1}'
                    : item.label,
              ),
              enabled: item.available,
              subtitle: item.available ? null : Text(strings.unavailable),
              onTap: () {
                if (!_loading) unawaited(_guard(() => _play(index)));
              },
            ),
        ],
      );
    }
    return ValueListenableBuilder(
      valueListenable: controller,
      builder: (_, value, _) {
        if (value.hasError) return unavailable;
        final duration = value.duration.inMilliseconds.toDouble();
        return Column(
          children: [
            if (_video)
              AspectRatio(
                aspectRatio: value.aspectRatio,
                child: VideoPlayer(controller),
              ),
            Text(
              '${audioTime(_drag == null ? value.position : Duration(milliseconds: _drag!.round()))} / ${audioTime(value.duration)}',
            ),
            Row(
              children: [
                IconButton(
                  tooltip: value.isPlaying
                      ? strings.audioPause
                      : strings.audioPlay,
                  onPressed: () => _guard(
                    value.isPlaying
                        ? controller.pause
                        : () => _resume(controller),
                  ),
                  icon: Icon(value.isPlaying ? Icons.pause : Icons.play_arrow),
                ),
                Expanded(
                  child: Slider(
                    max: duration,
                    value:
                        _drag ??
                        value.position.inMilliseconds.toDouble().clamp(
                          0,
                          duration,
                        ),
                    onChanged: (v) => setState(() {
                      _seekRevision++;
                      _drag = v;
                    }),
                    onChangeEnd: (v) => _guard(() async {
                      // iOS 暂停时，上一次跳转可能直到下一次拖动才完成。
                      final revision = _seekRevision;
                      await controller.seekTo(
                        Duration(milliseconds: v.round()),
                      );
                      if (mounted && revision == _seekRevision) {
                        setState(() => _drag = null);
                      }
                    }),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
