import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widget_previews.dart';

// 阅读器只登记控制层状态；播放浮层不向正文传递新的布局约束。
typedef ReaderPlaybackLayout = ({
  bool visible,
  bool active,
  bool controlsVisible,
  bool selectionActive,
  bool compactAvailable,
  Color? background,
});

class PlaybackChromeController
    extends ValueNotifier<Map<Object, ReaderPlaybackLayout>> {
  PlaybackChromeController() : super({});

  bool _disposed = false;
  void update(Object owner, ReaderPlaybackLayout? layout) {
    if (_disposed || value[owner] == layout) return;
    value = {...value}
      ..remove(owner)
      ..addAll(layout == null ? {} : {owner: layout});
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

typedef PlaybackToolbarControl = ({
  bool running,
  String playLabel,
  String pauseLabel,
  VoidCallback onToggle,
  VoidCallback onOpen,
});

class ReaderPlaybackButton extends StatelessWidget {
  const ReaderPlaybackButton({super.key, this.foregroundColor});
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final playback = PlaybackChromeScope.playbackOf(context);
    if (playback == null) return const SizedBox.shrink();
    return IconButton(
      key: const Key('reader-playback-toggle'),
      tooltip: playback.running ? playback.pauseLabel : playback.playLabel,
      color: foregroundColor,
      onPressed: playback.onToggle,
      icon: Icon(
        playback.running ? Icons.pause_rounded : Icons.play_arrow_rounded,
      ),
    );
  }
}

class PlaybackChromeScope extends InheritedWidget {
  const PlaybackChromeScope({
    super.key,
    required this.controller,
    this.playback,
    required super.child,
  });
  final PlaybackChromeController controller;
  final PlaybackToolbarControl? playback;

  static PlaybackToolbarControl? playbackOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<PlaybackChromeScope>()
      ?.playback;

  static PlaybackChromeController? of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<PlaybackChromeScope>()
      ?.controller;

  @override
  bool updateShouldNotify(PlaybackChromeScope oldWidget) =>
      controller != oldWidget.controller || playback != oldWidget.playback;
}

class PlaybackSelectionNotification extends Notification {
  PlaybackSelectionNotification(this.selected);
  final bool selected;
}

class ReaderPlaybackRegion extends StatefulWidget {
  const ReaderPlaybackRegion({
    super.key,
    required this.controlsVisible,
    required this.active,
    this.selectionActive = false,
    this.compactAvailable = false,
    this.background,
    required this.child,
  });
  final bool controlsVisible;
  final bool active;
  final bool selectionActive;
  final bool compactAvailable;
  final Color? background;
  final Widget child;

  @override
  State<ReaderPlaybackRegion> createState() => _ReaderPlaybackRegionState();
}

class _ReaderPlaybackRegionState extends State<ReaderPlaybackRegion> {
  PlaybackChromeController? _controller;
  bool _scheduled = false;
  bool _selectionActive = false;
  bool _visible = true;

  @override
  Widget build(BuildContext context) {
    final controller = PlaybackChromeScope.of(context);
    _visible = ModalRoute.isCurrentOf(context) != false;
    if (_controller != controller) {
      final previous = _controller;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => previous?.update(this, null),
      );
      _controller = controller;
    }
    if (!_scheduled) {
      _scheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scheduled = false;
        if (!mounted) return;
        _controller?.update(this, (
          visible: _visible,
          active: widget.active,
          controlsVisible: widget.controlsVisible,
          selectionActive: widget.selectionActive || _selectionActive,
          compactAvailable: widget.compactAvailable,
          background: widget.background,
        ));
      });
    }
    return NotificationListener<PlaybackSelectionNotification>(
      onNotification: (notification) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _selectionActive != notification.selected) {
            setState(() => _selectionActive = notification.selected);
          }
        });
        WidgetsBinding.instance.ensureVisualUpdate();
        return false;
      },
      child: widget.child,
    );
  }

  @override
  void dispose() {
    final controller = _controller;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => controller?.update(this, null),
    );
    super.dispose();
  }
}

class PlaybackChromeStyle extends InheritedWidget {
  const PlaybackChromeStyle({
    super.key,
    required this.compact,
    required this.onCollapse,
    this.onExpand,
    required super.child,
  });
  final bool compact;
  final VoidCallback onCollapse;
  final VoidCallback? onExpand;
  static PlaybackChromeStyle? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PlaybackChromeStyle>();
  @override
  bool updateShouldNotify(PlaybackChromeStyle oldWidget) =>
      compact != oldWidget.compact || onExpand != oldWidget.onExpand;
}

class PlaybackControls extends StatelessWidget {
  const PlaybackControls({
    super.key,
    required this.title,
    required this.subtitle,
    required this.running,
    required this.playLabel,
    required this.pauseLabel,
    required this.stopLabel,
    required this.onToggle,
    required this.onStop,
    required this.onOpen,
    this.icon = Icons.headphones_outlined,
  });
  final String title;
  final String subtitle;
  final bool running;
  final String playLabel;
  final String pauseLabel;
  final String stopLabel;
  final VoidCallback onToggle;
  final VoidCallback onStop;
  final VoidCallback onOpen;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final style = PlaybackChromeStyle.of(context);
    final compact = style?.compact ?? false;
    final colors = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Material(
      key: const Key('playback-controls'),
      color: colors.surface,
      elevation: 3,
      shadowColor: Colors.black26,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(compact ? 28 : 20),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: .6)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: EdgeInsets.all(compact ? 2 : 6),
        child: Row(
          mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
          children: [
            IconButton.filledTonal(
              tooltip: running ? pauseLabel : playLabel,
              onPressed: onToggle,
              icon: Icon(
                running ? Icons.pause_rounded : Icons.play_arrow_rounded,
              ),
            ),
            if (!compact) ...[
              const SizedBox(width: 8),
              Expanded(
                child: InkWell(
                  onTap: onOpen,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: colors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            if (!compact)
              IconButton(
                tooltip: stopLabel,
                onPressed: onStop,
                icon: const Icon(Icons.close_rounded),
              ),
            IconButton(
              tooltip: l10n.expandPlayback,
              onPressed: compact ? style?.onExpand ?? onOpen : onOpen,
              icon: Icon(
                compact ? Icons.keyboard_arrow_up_rounded : Icons.tune_rounded,
              ),
            ),
            if (style != null && !compact)
              IconButton(
                tooltip: l10n.collapsePlayback,
                onPressed: style.onCollapse,
                icon: const Icon(Icons.keyboard_arrow_down_rounded),
              ),
          ],
        ),
      ),
    );
  }
}

@Preview(name: '播放浮层 · 浅色', brightness: Brightness.light)
@Preview(name: '播放浮层 · 深色', brightness: Brightness.dark)
Widget playbackControlsPreview() => Localizations(
  locale: const Locale('zh'),
  delegates: AppLocalizations.localizationsDelegates,
  child: Material(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: SizedBox(
        width: 360,
        child: PlaybackControls(
          title: '白鲸 · 第一章',
          subtitle: '朗读 · 播放中',
          running: true,
          playLabel: '继续朗读',
          pauseLabel: '暂停朗读',
          stopLabel: '停止朗读',
          onToggle: () {},
          onStop: () {},
          onOpen: () {},
        ),
      ),
    ),
  ),
);
