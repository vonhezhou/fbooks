import 'dart:async';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/reader/epub_original.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:fbooks/features/audio/presentation/audio_player.dart'
    show audioTime;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit_video/media_kit_video.dart' as desktop;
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

bool get _videoSupported => const {
  TargetPlatform.android,
  TargetPlatform.iOS,
  TargetPlatform.macOS,
  TargetPlatform.windows,
  TargetPlatform.linux,
}.contains(defaultTargetPlatform);

Widget _videoSurface(VideoPlayerController controller) {
  final output = desktopVideoOutput(controller);
  return output == null
      ? VideoPlayer(controller)
      : desktop.Video(controller: output, controls: desktop.NoVideoControls);
}

/// 预览和播放共用当前可见的播放器，离屏后释放。
class InlineEpubMedia extends ConsumerStatefulWidget {
  const InlineEpubMedia({
    super.key,
    required this.session,
    required this.media,
    required this.active,
  });

  final FlowReadingSession session;
  final FlowMedia media;
  final ValueNotifier<Object?> active;

  @override
  ConsumerState<InlineEpubMedia> createState() => _InlineEpubMediaState();
}

class _InlineEpubMediaState extends ConsumerState<InlineEpubMedia> {
  FlowMediaViewport? _viewport;
  bool _visible = false;
  bool _scheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _viewport?.scroll?.removeListener(_scheduleVisibility);
    _viewport = context.dependOnInheritedWidgetOfExactType<FlowMediaViewport>();
    _viewport?.scroll?.addListener(_scheduleVisibility);
    _scheduleVisibility();
  }

  void _scheduleVisibility() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      final visible =
          _viewport == null ||
          box != null &&
              box.hasSize &&
              _viewport!.bounds()?.overlaps(
                    box.localToGlobal(Offset.zero) & box.size,
                  ) ==
                  true;
      if (_visible != visible) setState(() => _visible = visible);
    });
  }

  @override
  void dispose() {
    _viewport?.scroll?.removeListener(_scheduleVisibility);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = widget.media;
    final strings = AppLocalizations.of(context);
    final label = media.label.isEmpty
        ? '${media.video ? strings.epubVideo : strings.epubAudio} ${media.index + 1}'
        : media.label;
    final supported = !media.video || _videoSupported;
    final chapter = _visible && supported
        ? ref.watch(epubMediaChapterProvider((widget.session, media.chapter)))
        : null;
    final source = chapter?.asData?.value;
    final unavailable = !supported || chapter?.hasError == true;
    return SelectionContainer.disabled(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth.clamp(0.0, 560.0);
          final dark = Theme.of(context).brightness == Brightness.dark;
          final videoHeight = (width * 9 / 16).clamp(
            0.0,
            MediaQuery.sizeOf(context).height * .42,
          );
          return SizedBox(
            width: width,
            height: media.video ? videoHeight.clamp(96.0, double.infinity) : 54,
            child: Material(
              color: media.video
                  ? Colors.black
                  : dark
                  ? const Color(0xff303134)
                  : const Color(0xfff1f3f4),
              textStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: media.video || dark
                    ? Colors.white
                    : const Color(0xff202124),
              ),
              borderRadius: BorderRadius.circular(media.video ? 10 : 27),
              clipBehavior: Clip.antiAlias,
              child: !_visible
                  ? Center(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    )
                  : source == null
                  ? _MediaStatus(label: label, unavailable: unavailable)
                  : _Player(
                      widget.session,
                      media.chapter,
                      source,
                      media.index,
                      active: widget.active,
                      label: label,
                    ),
            ),
          );
        },
      ),
    );
  }
}

class _MediaStatus extends StatelessWidget {
  const _MediaStatus({required this.label, required this.unavailable});

  final String label;
  final bool unavailable;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (unavailable)
          Icon(
            Icons.error_outline,
            size: 18,
            color: DefaultTextStyle.of(context).style.color,
          )
        else
          const SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        if (unavailable) ...[
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              AppLocalizations.of(context).unavailable,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ],
    ),
  );
}

class _Player extends ConsumerStatefulWidget {
  const _Player(
    this.session,
    this.chapter,
    this.source,
    this.index, {
    this.active,
    this.label,
  });
  final ValueNotifier<Object?>? active;
  final String? label;
  bool get inline => active != null;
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
  final _token = Object();
  Timer? _hideTimer;
  bool _controlsVisible = true;

  void _showControls() {
    if (!_video || !widget.inline || !mounted) return;
    _hideTimer?.cancel();
    if (!_controlsVisible) setState(() => _controlsVisible = true);
    if (MediaQuery.accessibleNavigationOf(context)) return;
    _hideTimer = Timer(const Duration(milliseconds: 2500), () {
      if (mounted && _drag == null && _controller?.value.isPlaying == true) {
        setState(() => _controlsVisible = false);
      }
    });
  }

  void _activeChanged() {
    final controller = _controller;
    if (widget.active?.value != _token && controller?.value.isPlaying == true) {
      unawaited(_guard(controller!.pause));
    }
  }

  @override
  void initState() {
    super.initState();
    widget.active?.addListener(_activeChanged);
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
    final item = _source!.media[index];
    _video = item.video;
    if (_video && !_videoSupported) throw UnsupportedError('Video unavailable');
    for (var i = 0; mounted && i < item.sourceCount; i++) {
      try {
        final data = await _source!.readMedia(index, candidate: i);
        if (!mounted) return;
        if (data == null) continue;
        final controller = await ref.read(prepareEpubMediaProvider)(data);
        if (!mounted) {
          await controller.dispose();
          return;
        }
        _controller = controller;
        await _initialize(controller);
      } catch (_) {
        if (!mounted) return;
        final failed = _controller;
        _controller = null;
        await failed?.dispose();
        continue;
      }
      if (!mounted) return;
      setState(() => _loading = false);
      // 原版弹窗由播放动作打开。正文只初始化暂停画面，不抢占朗读。
      if (!widget.inline) await _resume(_controller!);
      return;
    }
    throw StateError('Media unavailable');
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
      await Future.any([cancel.future, controller.initialize()])
          .timeout(const Duration(seconds: 15));
    } finally {
      controller.removeListener(checkEnd);
      _cancelInitialization = null;
    }
  }

  Future<void> _resume(VideoPlayerController controller) async {
    widget.active?.value = _token;
    await ref.read(sharedPlaybackMediaProvider).pauseForChapterMedia();
    if (mounted && (!widget.inline || widget.active?.value == _token)) {
      await controller.play();
      _showControls();
    }
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    widget.active?.removeListener(_activeChanged);
    final cancel = _cancelInitialization;
    if (cancel != null && !cancel.isCompleted) cancel.complete();
    unawaited(_owned?.close());
    unawaited(_controller?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    if (widget.inline) {
      return Center(child: _content(strings));
    }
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
    final unavailable = Text(
      widget.inline ? strings.unavailable : strings.epubMediaUnavailable,
    );
    if (_failed || _loading) {
      if (widget.inline) {
        return _MediaStatus(label: widget.label!, unavailable: _failed);
      }
      return _failed ? unavailable : const CircularProgressIndicator();
    }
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
              enabled: item.sourceCount > 0,
              subtitle: item.sourceCount > 0 ? null : Text(strings.unavailable),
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
        if (value.hasError) {
          return widget.inline
              ? _MediaStatus(label: widget.label!, unavailable: true)
              : unavailable;
        }
        final duration = value.duration.inMilliseconds.toDouble();
        final position = _drag == null
            ? value.position
            : Duration(milliseconds: _drag!.round());
        void toggle() => _guard(
          value.isPlaying ? controller.pause : () => _resume(controller),
        );
        final play = IconButton(
          tooltip: value.isPlaying ? strings.audioPause : strings.audioPlay,
          onPressed: toggle,
          icon: Icon(value.isPlaying ? Icons.pause : Icons.play_arrow),
        );
        final slider = Slider(
          max: duration,
          value: position.inMilliseconds.toDouble().clamp(0, duration),
          onChanged: (v) => setState(() {
            _seekRevision++;
            _drag = v;
          }),
          onChangeEnd: (v) => _guard(() async {
            // iOS 暂停时，上一次跳转可能直到下一次拖动才完成。
            final revision = _seekRevision;
            await controller.seekTo(Duration(milliseconds: v.round()));
            if (mounted && revision == _seekRevision) {
              setState(() => _drag = null);
              _showControls();
            }
          }),
        );
        if (!widget.inline) {
          return Column(
            children: [
              if (_video)
                AspectRatio(
                  aspectRatio: value.aspectRatio,
                  child: _videoSurface(controller),
                ),
              Text('${audioTime(position)} / ${audioTime(value.duration)}'),
              Row(
                children: [
                  play,
                  Expanded(child: slider),
                ],
              ),
            ],
          );
        }

        final muted = value.volume == 0;
        final bar = _MediaBar(
          video: _video,
          position: position,
          duration: value.duration,
          play: play,
          slider: slider,
          volume: IconButton(
            tooltip: muted ? strings.mediaUnmute : strings.mediaMute,
            onPressed: () {
              _showControls();
              unawaited(_guard(() => controller.setVolume(muted ? 1 : 0)));
            },
            icon: Icon(
              muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              size: 20,
            ),
          ),
        );
        if (!_video) return Semantics(label: widget.label, child: bar);
        final show = _controlsVisible || !value.isPlaying || _drag != null;
        return MouseRegion(
          onHover: (_) => _showControls(),
          child: Stack(
            fit: StackFit.expand,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: show ? toggle : _showControls,
                child: Center(
                  child: AspectRatio(
                    aspectRatio: value.aspectRatio,
                    child: _videoSurface(controller),
                  ),
                ),
              ),
              if (!value.isPlaying)
                Center(
                  child: IconButton(
                    tooltip: widget.label,
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black54,
                      foregroundColor: Colors.white,
                      fixedSize: const Size.square(52),
                    ),
                    onPressed: toggle,
                    iconSize: 34,
                    icon: const Icon(Icons.play_arrow_rounded),
                  ),
                ),
              Align(
                alignment: Alignment.bottomCenter,
                child: IgnorePointer(
                  ignoring: !show,
                  child: AnimatedOpacity(
                    opacity: show ? 1 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: Stack(
                      alignment: Alignment.bottomCenter,
                      children: [
                        const IgnorePointer(
                          child: SizedBox(
                            height: 76,
                            width: double.infinity,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.transparent,
                                    Color(0xcd000000),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: 48, child: bar),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MediaBar extends StatelessWidget {
  const _MediaBar({
    required this.video,
    required this.position,
    required this.duration,
    required this.play,
    required this.slider,
    required this.volume,
  });

  final bool video;
  final Duration position;
  final Duration duration;
  final Widget play;
  final Widget slider;
  final Widget volume;

  String _time(Duration value) => duration.inHours > 0
      ? audioTime(value)
      : '${value.inMinutes}:${(value.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final color = video || Theme.of(context).brightness == Brightness.dark
        ? Colors.white
        : const Color(0xff202124);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: IconButtonTheme(
        data: IconButtonThemeData(
          style: IconButton.styleFrom(foregroundColor: color),
        ),
        child: SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: color,
            inactiveTrackColor: color.withValues(alpha: video ? .42 : .23),
            thumbColor: color,
            overlayColor: color.withValues(alpha: .12),
            trackShape: const RoundedRectSliderTrackShape(),
            trackHeight: 3,
            thumbShape: const RoundSliderThumbShape(
              enabledThumbRadius: 5,
              elevation: 0,
            ),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return Padding(
                padding: EdgeInsets.symmetric(horizontal: width >= 260 ? 6 : 0),
                child: Row(
                  children: [
                    play,
                    if (width >= 210)
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: width * .34),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${_time(position)} / ${_time(duration)}',
                            style: TextStyle(
                              fontSize: 13,
                              color: color,
                              fontWeight: FontWeight.w500,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    Expanded(child: slider),
                    if (width >= 155) volume,
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
