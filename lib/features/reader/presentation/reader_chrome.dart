import 'package:fbooks/features/audio/presentation/playback_chrome.dart';
import 'package:fbooks/features/reader/presentation/reader_statistics.dart';
import 'package:fbooks/features/audio/presentation/audio_player.dart';

import 'dart:async';

import 'package:fbooks/features/reader/presentation/reader_pane_scope.dart';
import 'package:fbooks/features/reader/presentation/reader_assistance.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/features/reader/presentation/reader_settings_surface.dart';
import 'package:fbooks/domain/reading/reader_display_preferences.dart';
import 'package:fbooks/app/window/window_caption.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

// 背景铺满窗口，正文与控制层统一避开设备安全区，子控件不再重复消费边距。
class ReaderSurface extends StatelessWidget {
  const ReaderSurface({
    super.key,
    required this.backgroundColor,
    required this.child,
  });

  final Color backgroundColor;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: backgroundColor,
    body: SafeArea(child: child),
  );
}

class ReaderToolbarAction {
  const ReaderToolbarAction({
    required this.label,
    required this.icon,
    required this.onPressed,
  });
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
}

class ReaderPreferencesFailure extends StatelessWidget {
  const ReaderPreferencesFailure({
    super.key,
    required this.title,
    required this.onRetry,
  });
  final String title;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: ReaderToolbar(title: title),
    body: Center(
      child: TextButton(
        onPressed: onRetry,
        child: Text(AppLocalizations.of(context).readerPreferencesRetry),
      ),
    ),
  );
}

class ReaderToolbar extends ConsumerWidget implements PreferredSizeWidget {
  const ReaderToolbar({
    super.key,
    required this.title,
    this.publicationId,
    this.overlay = false,
    this.backgroundColor,
    this.foregroundColor,
    this.leadingActions = const [],
    this.readingActions = const [],
    this.actions = const [],
    this.progress,
    this.titleStyle,
    this.onClose,
    this.height = 64,
  });

  final String title;
  final String? publicationId;
  final bool overlay;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final List<Widget> leadingActions;
  final List<ReaderToolbarAction> readingActions;
  final List<Widget> actions;
  final Widget? progress;
  final TextStyle? titleStyle;
  final VoidCallback? onClose;
  final double height;

  @override
  Size get preferredSize => Size.fromHeight(height);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final assistance = ReaderAssistance.of(context);
    final pane = ReaderPaneScope.maybeOf(context);
    final playback = pane?.active == false
        ? null
        : PlaybackChromeScope.playbackOf(context);
    final effectiveActions = [
      ...readingActions,
      if (playback != null)
        ReaderToolbarAction(
          label: AppLocalizations.of(context).expandPlayback,
          icon: Icons.tune_rounded,
          onPressed: playback.onOpen,
        ),
      if (publicationId != null)
        ReaderToolbarAction(
          label: AppLocalizations.of(context).audioTitle,
          icon: Icons.headphones_outlined,
          onPressed: () => showAudioPlayer(
            context,
            publicationId: publicationId!,
            title: title,
          ),
        ),
      if (pane?.onOpenCompanion != null)
        ReaderToolbarAction(
          label: AppLocalizations.of(context).openCompanionBook,
          icon: Icons.vertical_split_outlined,
          onPressed: pane!.onOpenCompanion,
        ),
      if (assistance != null)
        ReaderToolbarAction(
          label: AppLocalizations.of(context).readerAssistance,
          icon: Icons.accessibility_new,
          onPressed: assistance.showSettings,
        ),
    ];
    final window = ref.watch(appWindowControllerProvider);
    final colors = Theme.of(context).colorScheme;
    final foreground =
        foregroundColor ?? (overlay ? Colors.white : colors.onSurface);
    return AnimatedBuilder(
      animation: window,
      builder: (context, _) {
        final titleText = Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style:
              titleStyle ??
              TextStyle(
                color: foreground,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
        );
        return PopScope<Object?>(
          onPopInvokedWithResult: (didPop, result) {
            if (didPop && window.isFullScreen) {
              unawaited(window.setFullScreen(false));
            }
          },
          child: Material(
            color: overlay
                ? Colors.transparent
                : backgroundColor ?? colors.surface,
            elevation: 0,
            shadowColor: Colors.black26,
            child: DecoratedBox(
              decoration: overlay
                  ? BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: .8),
                          Colors.transparent,
                        ],
                      ),
                    )
                  : const BoxDecoration(),
              child: SafeArea(
                bottom: false,
                child: SizedBox(
                  height: height,
                  child: IconTheme(
                    data: IconThemeData(color: foreground, size: 21),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          if (isDesktopTargetPlatform &&
                              usesMacOSWindowControls &&
                              !window.isFullScreen &&
                              pane?.paired != true)
                            DesktopWindowControls(
                              brightness: overlay ? Brightness.dark : null,
                            ),
                          IconButton(
                            tooltip: MaterialLocalizations.of(context)
                                .closeButtonTooltip,
                            color: foreground,
                            icon: const Icon(Icons.close),
                            onPressed: () async {
                              if (window.isFullScreen) {
                                await window.setFullScreen(false);
                              }
                              if (!context.mounted) return;
                              final close = onClose ?? pane?.onClose;
                              if (close != null) {
                                close();
                              } else {
                                Navigator.of(context).maybePop();
                              }
                            },
                          ),
                          ...leadingActions,
                          if (effectiveActions.isNotEmpty &&
                              (MediaQuery.sizeOf(context).width <
                                      (playback == null ? 800 : 1000) ||
                                  MediaQuery.sizeOf(context).width <
                                      480 +
                                          effectiveActions.length *
                                              kMinInteractiveDimension))
                            PopupMenuButton<ReaderToolbarAction>(
                              tooltip: AppLocalizations.of(context)
                                  .readingActions,
                              icon: const Icon(Icons.more_horiz),
                              onSelected: (action) => action.onPressed?.call(),
                              itemBuilder: (context) => [
                                for (final action in effectiveActions)
                                  PopupMenuItem(
                                    value: action,
                                    enabled: action.onPressed != null,
                                    child: Row(
                                      children: [
                                        Icon(action.icon),
                                        const SizedBox(width: 12),
                                        Expanded(child: Text(action.label)),
                                      ],
                                    ),
                                  ),
                              ],
                            )
                          else
                            for (final action in effectiveActions)
                              IconButton(
                                tooltip: action.label,
                                color: foreground,
                                onPressed: action.onPressed,
                                icon: Icon(action.icon),
                              ),
                          const SizedBox(width: 8),
                          Expanded(
                            child:
                                isDesktopTargetPlatform &&
                                    !window.isFullScreen &&
                                    pane?.paired != true
                                ? DragToMoveArea(child: titleText)
                                : titleText,
                          ),
                          if (progress != null &&
                              MediaQuery.sizeOf(context).width >=
                                  (playback == null ? 600 : 1000)) ...[
                            const SizedBox(width: 12),
                            progress!,
                            const SizedBox(width: 8),
                          ],
                          if (pane?.active != false)
                            ReaderPlaybackButton(foregroundColor: foreground),
                          ReaderTimerButton(
                            foregroundColor: foreground,
                            compact: MediaQuery.sizeOf(context).width < 1000,
                          ),
                          ...actions,
                          if (isDesktopTargetPlatform &&
                              !usesMacOSWindowControls &&
                              !window.isFullScreen &&
                              pane?.paired != true)
                            DesktopWindowControls(
                              brightness: overlay ? Brightness.dark : null,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class ReaderFullscreenButton extends ConsumerWidget {
  const ReaderFullscreenButton({super.key, this.color});

  final Color? color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final window = ref.watch(appWindowControllerProvider);
    if (!window.canFullScreen || MediaQuery.sizeOf(context).width < 600) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    return AnimatedBuilder(
      animation: window,
      builder: (context, _) => IconButton(
        tooltip: window.isFullScreen
            ? l10n.exitFullScreen
            : l10n.enterFullScreen,
        color: color,
        icon: Icon(
          window.isFullScreen ? Icons.fullscreen_exit : Icons.fullscreen,
        ),
        onPressed: () => window.setFullScreen(!window.isFullScreen),
      ),
    );
  }
}

class ReaderPageNavigation extends StatelessWidget {
  const ReaderPageNavigation({
    super.key,
    required this.currentPage,
    required this.pageCount,
    required this.onPageSelected,
    this.onPrevious,
    this.rightToLeft = false,
    this.onNext,
    this.backgroundColor,
    this.foregroundColor,
  });

  final bool rightToLeft;
  final int currentPage;
  final int pageCount;
  final ValueChanged<int> onPageSelected;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = MediaQuery.sizeOf(context).width < 600;
    return Material(
      color: backgroundColor ?? Theme.of(context).colorScheme.surface,
      elevation: 0,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Row(
                textDirection: rightToLeft
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                children: [
                  if (compact)
                    IconButton(
                      tooltip: l10n.previousPage,
                      onPressed: onPrevious,
                      color: foregroundColor,
                      icon: Icon(
                        rightToLeft ? Icons.chevron_right : Icons.chevron_left,
                      ),
                    )
                  else
                    Tooltip(
                      message: l10n.previousPage,
                      child: TextButton.icon(
                        onPressed: onPrevious,
                        style: TextButton.styleFrom(
                          foregroundColor: foregroundColor,
                        ),
                        icon: Icon(
                          rightToLeft
                              ? Icons.chevron_right
                              : Icons.chevron_left,
                        ),
                        label: Text(l10n.previousPage),
                      ),
                    ),
                  const Spacer(),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    textDirection: TextDirection.ltr,
                    children: [
                      SizedBox(
                        width: 72,
                        child: ReaderPageInput(
                          currentPage: currentPage,
                          pageCount: pageCount,
                          onPageSelected: onPageSelected,
                          foregroundColor: foregroundColor,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '/ $pageCount',
                        style: TextStyle(color: foregroundColor),
                      ),
                    ],
                  ),
                  const Spacer(),
                  if (compact)
                    IconButton(
                      tooltip: l10n.nextPage,
                      onPressed: onNext,
                      color: foregroundColor,
                      icon: Icon(
                        rightToLeft ? Icons.chevron_left : Icons.chevron_right,
                      ),
                    )
                  else
                    Tooltip(
                      message: l10n.nextPage,
                      child: TextButton.icon(
                        onPressed: onNext,
                        style: TextButton.styleFrom(
                          foregroundColor: foregroundColor,
                        ),
                        iconAlignment: IconAlignment.end,
                        icon: Icon(
                          rightToLeft
                              ? Icons.chevron_left
                              : Icons.chevron_right,
                        ),
                        label: Text(l10n.nextPage),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ReaderPageInput extends StatefulWidget {
  const ReaderPageInput({
    super.key,
    required this.currentPage,
    required this.pageCount,
    required this.onPageSelected,
    this.foregroundColor,
  });

  final int currentPage;
  final int pageCount;
  final ValueChanged<int> onPageSelected;
  final Color? foregroundColor;

  @override
  State<ReaderPageInput> createState() => _ReaderPageInputState();
}

class _ReaderPageInputState extends State<ReaderPageInput> {
  late final _input = TextEditingController(text: '${widget.currentPage}');

  @override
  void didUpdateWidget(covariant ReaderPageInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentPage != widget.currentPage) {
      _input.text = '${widget.currentPage}';
    }
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: const Key('reader-page-input'),
      controller: _input,
      textAlign: TextAlign.center,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      style: TextStyle(color: widget.foregroundColor),
      decoration: InputDecoration(
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 8),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onSubmitted: (value) {
        final page = int.tryParse(value);
        if (page != null && page >= 1 && page <= widget.pageCount) {
          widget.onPageSelected(page);
          FocusScope.of(context).unfocus();
        }
        _input.text = '${widget.currentPage}';
      },
    );
  }
}

class ReaderControlsVisibility extends StatelessWidget {
  const ReaderControlsVisibility({
    super.key,
    required this.visible,
    required this.child,
    this.visibilityKey,
  });

  final bool visible;
  final Widget child;
  final Key? visibilityKey;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !visible,
    child: ExcludeFocus(
      excluding: !visible,
      child: ExcludeSemantics(
        excluding: !visible,
        child: AnimatedOpacity(
          key: visibilityKey,
          opacity: visible ? 1 : 0,
          duration: const Duration(milliseconds: 250),
          // 控制栏空白处也消耗点击，避免穿透正文触发收起。
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {},
            child: child,
          ),
        ),
      ),
    ),
  );
}

// 使用原始指针识别短点击，正文的选择、拖动和缩放继续由子组件处理。
class ReaderTapRegion extends StatefulWidget {
  const ReaderTapRegion({
    super.key,
    required this.onTap,
    this.onPrevious,
    this.onNext,
    this.rightToLeft = false,
    this.onDoubleTap,
    required this.child,
  });

  final VoidCallback onTap;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final bool rightToLeft;
  final VoidCallback? onDoubleTap;
  final Widget child;

  // 链接的手势在指针分发后处理，阻止同一次点击再触发区域翻页。
  static void consumeTap(BuildContext context) {
    final region = context.findAncestorStateOfType<_ReaderTapRegionState>();
    if (region == null) return;
    region._consumeTap();
  }

  // 子控件先收到按下，外层随后会重置标记；在本轮指针分发完成后消费。
  static void consumePointerDown(BuildContext context) {
    final region = context.findAncestorStateOfType<_ReaderTapRegionState>();
    if (region == null) return;
    scheduleMicrotask(() {
      if (region.mounted) region._consumeTap();
    });
  }

  @override
  State<ReaderTapRegion> createState() => _ReaderTapRegionState();
}

class _ReaderTapRegionState extends State<ReaderTapRegion> {
  PointerDownEvent? _start;
  final _pointers = <int>{};
  Timer? _pendingTap;
  Offset? _pendingPosition;
  bool _tapConsumed = false;

  void _consumeTap() {
    _tapConsumed = true;
    _pendingTap?.cancel();
    _pendingPosition = null;
  }

  @override
  void dispose() {
    _pendingTap?.cancel();
    super.dispose();
  }

  void _dispatchTap(Offset position) {
    final fraction = position.dx / context.size!.width;
    if (fraction < 1 / 3) {
      (widget.rightToLeft ? widget.onNext : widget.onPrevious)?.call();
    } else if (fraction >= 2 / 3) {
      (widget.rightToLeft ? widget.onPrevious : widget.onNext)?.call();
    } else {
      widget.onTap();
    }
  }

  void _queueTap(Offset position) {
    final previous = _pendingPosition;
    if (_pendingTap?.isActive == true && previous != null) {
      _pendingTap!.cancel();
      _pendingPosition = null;
      if ((position - previous).distance <= kDoubleTapSlop) {
        widget.onDoubleTap?.call();
        return;
      }
      _dispatchTap(previous);
    }
    _pendingPosition = position;
    // 等待双击窗口，避免缩放或双击选词同时触发翻页。
    _pendingTap = Timer(kDoubleTapTimeout, () {
      _pendingPosition = null;
      if (mounted) _dispatchTap(position);
    });
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (event) {
      _pointers.add(event.pointer);
      _tapConsumed = false;
      if (_pointers.length != 1 || event.buttons != kPrimaryMouseButton) {
        _start = null;
        _pendingTap?.cancel();
        return;
      }
      _start = event;
    },
    onPointerMove: (event) {
      final start = _start;
      if (start != null && (event.position - start.position).distance > 8) {
        _start = null;
      }
    },
    onPointerCancel: (event) {
      _pointers.remove(event.pointer);
      _start = null;
      _pendingTap?.cancel();
    },
    onPointerUp: (event) {
      _pointers.remove(event.pointer);
      final start = _start;
      _start = null;
      if (start != null &&
          start.pointer == event.pointer &&
          event.timeStamp - start.timeStamp <
              const Duration(milliseconds: 300)) {
        scheduleMicrotask(() {
          if (mounted && !_tapConsumed) _queueTap(start.localPosition);
        });
      }
    },
    child: widget.child,
  );
}

class ReaderCurlRendererSetting extends ConsumerStatefulWidget {
  const ReaderCurlRendererSetting({super.key});

  @override
  ConsumerState<ReaderCurlRendererSetting> createState() =>
      _ReaderCurlRendererSettingState();
}

class _ReaderCurlRendererSettingState
    extends ConsumerState<ReaderCurlRendererSetting> {
  bool _saving = false;

  Future<void> _save(PageCurlRenderer renderer) async {
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _saving = true);
    try {
      await container
          .read(readerDisplayPreferencesProvider.notifier)
          .save(
            (preferences) => preferences.copyWith(pageCurlRenderer: renderer),
          );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final preferences = ref.watch(readerDisplayPreferencesProvider);
    return ReaderSettingsMode<PageCurlRenderer>(
      key: const Key('reader-curl-renderer-setting'),
      label: AppLocalizations.of(context).readerCurlRenderer,
      value: preferences.value?.pageCurlRenderer ?? PageCurlRenderer.mesh,
      options: const [
        (PageCurlRenderer.mesh, 'Mesh'),
        (PageCurlRenderer.shader, 'Shader'),
      ],
      onChanged: _saving || !preferences.hasValue ? null : _save,
    );
  }
}

class ReaderTimeSetting extends ConsumerStatefulWidget {
  const ReaderTimeSetting({super.key});

  @override
  ConsumerState<ReaderTimeSetting> createState() => _ReaderTimeSettingState();
}

class _ReaderTimeSettingState extends ConsumerState<ReaderTimeSetting> {
  bool _saving = false;

  Future<void> _save(bool value) async {
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _saving = true);
    try {
      await container
          .read(readerDisplayPreferencesProvider.notifier)
          .save(
            (preferences) => preferences.copyWith(showTimeInFullscreen: value),
          );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final preferences = ref.watch(readerDisplayPreferencesProvider);
    return SwitchListTile(
      key: const Key('reader-show-time-setting'),
      contentPadding: EdgeInsets.zero,
      title: Text(AppLocalizations.of(context).showTimeInFullscreen),
      value: preferences.asData?.value.showTimeInFullscreen ?? false,
      onChanged: _saving || preferences.isLoading ? null : _save,
    );
  }
}

// 时间开启后预留稳定页眉，避免遮挡正文或因工具栏显隐反复重排。
double readerClockTopInset(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(12) * 1.3 +
    MediaQuery.paddingOf(context).top.clamp(16.0, double.infinity) +
    16;

class ReaderClockContentInset extends ConsumerWidget {
  const ReaderClockContentInset({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled =
        ref
            .watch(readerDisplayPreferencesProvider)
            .asData
            ?.value
            .showTimeInFullscreen ??
        false;
    return Padding(
      padding: EdgeInsets.only(top: enabled ? readerClockTopInset(context) : 0),
      child: child,
    );
  }
}

class ReaderFullscreenClock extends ConsumerWidget {
  const ReaderFullscreenClock({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled =
        ref
            .watch(readerDisplayPreferencesProvider)
            .asData
            ?.value
            .showTimeInFullscreen ??
        false;
    if (!enabled) return const SizedBox.shrink();
    return const Align(
      alignment: Alignment.topCenter,
      child: IgnorePointer(
        child: SafeArea(minimum: EdgeInsets.all(16), child: _ReaderClock()),
      ),
    );
  }
}

class _ReaderClock extends StatefulWidget {
  const _ReaderClock();

  @override
  State<_ReaderClock> createState() => _ReaderClockState();
}

class _ReaderClockState extends State<_ReaderClock> {
  late final Timer _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final now = DateTime.now();
      if (now.hour != _now.hour || now.minute != _now.minute) {
        setState(() => _now = now);
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
    key: const Key('reader-fullscreen-clock'),
    color: Theme.of(context).colorScheme.surface.withValues(alpha: .85),
    borderRadius: BorderRadius.circular(8),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Text(
        MaterialLocalizations.of(context).formatTimeOfDay(
          TimeOfDay.fromDateTime(_now),
          alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
        ),
        style: const TextStyle(fontSize: 12, height: 1.3),
      ),
    ),
  );
}

/// 末页提示独立于工具栏显隐，翻回前页时自动收起。
class ReaderEndNotice extends StatelessWidget {
  const ReaderEndNotice({super.key, required this.visible});

  final bool visible;

  @override
  Widget build(BuildContext context) => visible
      ? Align(
          alignment: Alignment.bottomCenter,
          child: IgnorePointer(
            child: SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 0, 16, 88),
              child: Semantics(
                liveRegion: true,
                child: Material(
                  color: Theme.of(context).colorScheme.inverseSurface,
                  borderRadius: BorderRadius.circular(24),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Text(
                      AppLocalizations.of(context).endOfBook,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onInverseSurface,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        )
      : const SizedBox.shrink();
}
