import 'dart:async';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/window/window_caption.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

class ReaderToolbar extends ConsumerWidget implements PreferredSizeWidget {
  const ReaderToolbar({
    super.key,
    required this.title,
    this.overlay = false,
    this.backgroundColor,
    this.foregroundColor,
    this.leadingActions = const [],
    this.actions = const [],
    this.progress,
    this.titleStyle,
    this.onClose,
    this.height = 64,
  });

  final String title;
  final bool overlay;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final List<Widget> leadingActions;
  final List<Widget> actions;
  final Widget? progress;
  final TextStyle? titleStyle;
  final VoidCallback? onClose;
  final double height;

  @override
  Size get preferredSize => Size.fromHeight(height);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                              if (onClose != null) {
                                onClose!();
                              } else {
                                Navigator.of(context).maybePop();
                              }
                            },
                          ),
                          ...leadingActions,
                          const SizedBox(width: 8),
                          Expanded(
                            child:
                                isDesktopTargetPlatform && !window.isFullScreen
                                ? DragToMoveArea(child: titleText)
                                : titleText,
                          ),
                          if (progress != null &&
                              MediaQuery.sizeOf(context).width >= 600) ...[
                            const SizedBox(width: 12),
                            progress!,
                            const SizedBox(width: 8),
                          ],
                          ...actions,
                          if (isDesktopTargetPlatform && !window.isFullScreen)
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

class ReaderPageNavigation extends StatefulWidget {
  const ReaderPageNavigation({
    super.key,
    required this.currentPage,
    required this.pageCount,
    required this.onPageSelected,
    this.onPrevious,
    this.onNext,
    this.backgroundColor,
    this.foregroundColor,
    this.estimated = false,
  });

  final bool estimated;
  final int currentPage;
  final int pageCount;
  final ValueChanged<int> onPageSelected;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  State<ReaderPageNavigation> createState() => _ReaderPageNavigationState();
}

class _ReaderPageNavigationState extends State<ReaderPageNavigation> {
  late final _input = TextEditingController(text: '${widget.currentPage}');

  @override
  void didUpdateWidget(covariant ReaderPageNavigation oldWidget) {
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
    final l10n = AppLocalizations.of(context);
    final compact = MediaQuery.sizeOf(context).width < 600;
    return Material(
      color: widget.backgroundColor ?? Theme.of(context).colorScheme.surface,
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
                children: [
                  if (compact)
                    IconButton(
                      tooltip: l10n.previousPage,
                      onPressed: widget.onPrevious,
                      color: widget.foregroundColor,
                      icon: const Icon(Icons.chevron_left),
                    )
                  else
                    Tooltip(
                      message: l10n.previousPage,
                      child: TextButton.icon(
                        onPressed: widget.onPrevious,
                        style: TextButton.styleFrom(
                          foregroundColor: widget.foregroundColor,
                        ),
                        icon: const Icon(Icons.chevron_left),
                        label: Text(l10n.previousPage),
                      ),
                    ),
                  const Spacer(),
                  SizedBox(
                    width: 72,
                    child: TextField(
                      key: const Key('reader-page-input'),
                      controller: _input,
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: TextStyle(color: widget.foregroundColor),
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 8),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onSubmitted: (value) {
                        final page = int.tryParse(value);
                        if (page != null &&
                            page >= 1 &&
                            page <= widget.pageCount) {
                          widget.onPageSelected(page);
                          FocusScope.of(context).unfocus();
                        } else {
                          _input.text = '${widget.currentPage}';
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '/ ${widget.estimated ? '≈ ' : ''}${widget.pageCount}',
                    style: TextStyle(color: widget.foregroundColor),
                  ),
                  const Spacer(),
                  if (compact)
                    IconButton(
                      tooltip: l10n.nextPage,
                      onPressed: widget.onNext,
                      color: widget.foregroundColor,
                      icon: const Icon(Icons.chevron_right),
                    )
                  else
                    Tooltip(
                      message: l10n.nextPage,
                      child: TextButton.icon(
                        onPressed: widget.onNext,
                        style: TextButton.styleFrom(
                          foregroundColor: widget.foregroundColor,
                        ),
                        iconAlignment: IconAlignment.end,
                        icon: const Icon(Icons.chevron_right),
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

// 正文选中与翻页手势仍由子组件处理，仅识别短距离单击。
class ReaderTapRegion extends StatefulWidget {
  const ReaderTapRegion({super.key, required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  State<ReaderTapRegion> createState() => _ReaderTapRegionState();
}

class _ReaderTapRegionState extends State<ReaderTapRegion> {
  PointerDownEvent? _start;
  final _pointers = <int>{};

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (event) {
      _pointers.add(event.pointer);
      if (_pointers.length != 1 || event.buttons != kPrimaryMouseButton) {
        _start = null;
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
    },
    onPointerUp: (event) {
      _pointers.remove(event.pointer);
      final start = _start;
      _start = null;
      if (start != null &&
          start.pointer == event.pointer &&
          event.timeStamp - start.timeStamp <
              const Duration(milliseconds: 300)) {
        widget.onTap();
      }
    },
    child: widget.child,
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
