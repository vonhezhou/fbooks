import 'package:fbooks/app/providers.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

bool get usesMacOSWindowControls =>
    defaultTargetPlatform == TargetPlatform.macOS;

bool get isDesktopTargetPlatform =>
    defaultTargetPlatform == TargetPlatform.linux ||
    defaultTargetPlatform == TargetPlatform.macOS ||
    defaultTargetPlatform == TargetPlatform.windows;

/// A draggable desktop caption that matches the surrounding app surface.
class DesktopWindowCaption extends StatelessWidget
    implements PreferredSizeWidget {
  const DesktopWindowCaption({
    super.key,
    this.height = 32,
    this.showControls = true,
  });

  final double height;
  final bool showControls;

  @override
  Size get preferredSize =>
      Size.fromHeight(isDesktopTargetPlatform ? height : 0);

  @override
  Widget build(BuildContext context) {
    if (!isDesktopTargetPlatform) return const SizedBox.shrink();
    return SizedBox(
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface),
        child: Row(
          children: [
            if (showControls && usesMacOSWindowControls)
              const DesktopWindowControls(),
            const Expanded(child: DragToMoveArea(child: SizedBox.expand())),
            if (showControls && !usesMacOSWindowControls)
              const DesktopWindowControls(),
          ],
        ),
      ),
    );
  }
}

/// The shared Flutter-rendered desktop window controls.
class DesktopWindowControls extends ConsumerWidget {
  const DesktopWindowControls({
    super.key,
    this.brightness,
    this.compact = false,
  });

  final Brightness? brightness;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!isDesktopTargetPlatform) return const SizedBox.shrink();
    final controller = ref.watch(appWindowControllerProvider);
    final l10n = AppLocalizations.of(context);
    final brightness = this.brightness ?? Theme.of(context).brightness;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => usesMacOSWindowControls
          ? Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 1 : 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _MacOSWindowButton(
                    key: const Key('window-close'),
                    label: l10n.closeWindow,
                    color: const Color(0xffff5f57),
                    icon: Icons.close,
                    onPressed: () => controller.close(),
                  ),
                  _MacOSWindowButton(
                    key: const Key('window-minimize'),
                    label: l10n.minimizeWindow,
                    color: const Color(0xffffbd2e),
                    icon: Icons.remove,
                    onPressed: () => controller.minimize(),
                  ),
                  _MacOSWindowButton(
                    key: Key(
                      controller.isMaximized
                          ? 'window-restore'
                          : 'window-maximize',
                    ),
                    label: controller.isMaximized
                        ? l10n.restoreWindow
                        : l10n.maximizeWindow,
                    color: const Color(0xff28c840),
                    icon: controller.isMaximized
                        ? Icons.fullscreen_exit
                        : Icons.fullscreen,
                    onPressed: () => controller.toggleMaximize(),
                  ),
                ],
              ),
            )
          : LimitedBox(
              maxHeight: 40,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Tooltip(
                    message: l10n.minimizeWindow,
                    child: Semantics(
                      label: l10n.minimizeWindow,
                      button: true,
                      child: WindowCaptionButton.minimize(
                        key: const Key('window-minimize'),
                        brightness: brightness,
                        onPressed: () => controller.minimize(),
                      ),
                    ),
                  ),
                  Tooltip(
                    message: controller.isMaximized
                        ? l10n.restoreWindow
                        : l10n.maximizeWindow,
                    child: Semantics(
                      label: controller.isMaximized
                          ? l10n.restoreWindow
                          : l10n.maximizeWindow,
                      button: true,
                      child: controller.isMaximized
                          ? WindowCaptionButton.unmaximize(
                              key: const Key('window-restore'),
                              brightness: brightness,
                              onPressed: () => controller.toggleMaximize(),
                            )
                          : WindowCaptionButton.maximize(
                              key: const Key('window-maximize'),
                              brightness: brightness,
                              onPressed: () => controller.toggleMaximize(),
                            ),
                    ),
                  ),
                  Tooltip(
                    message: l10n.closeWindow,
                    child: Semantics(
                      label: l10n.closeWindow,
                      button: true,
                      child: WindowCaptionButton.close(
                        key: const Key('window-close'),
                        brightness: brightness,
                        onPressed: () => controller.close(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _MacOSWindowButton extends StatefulWidget {
  const _MacOSWindowButton({
    super.key,
    required this.label,
    required this.color,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final Color color;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  State<_MacOSWindowButton> createState() => _MacOSWindowButtonState();
}

class _MacOSWindowButtonState extends State<_MacOSWindowButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: widget.label,
    child: Semantics(
      label: widget.label,
      button: true,
      child: SizedBox(
        width: 20,
        height: 32,
        child: Center(
          child: SizedBox.square(
            dimension: 14,
            child: Material(
              color: widget.color,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: widget.onPressed,
                onHover: (hovered) => setState(() => _hovered = hovered),
                child: _hovered
                    ? Icon(widget.icon, size: 11, color: Colors.black87)
                    : const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Returns an [AppBar] that doubles as a draggable desktop window caption.
AppBar fbooksAppBar({
  Widget? title,
  Widget? leading,
  List<Widget> actions = const [],
  double? toolbarHeight,
  Color? backgroundColor,
  Color? foregroundColor,
  Color? surfaceTintColor,
  bool? centerTitle,
  bool showWindowControls = true,
}) {
  final desktop = isDesktopTargetPlatform;
  final macControls = desktop && usesMacOSWindowControls && showWindowControls;
  return AppBar(
    leadingWidth: macControls ? 132 : null,
    leading: macControls
        ? Row(
            children: [
              const DesktopWindowControls(),
              if (leading != null)
                SizedBox(width: 48, child: leading)
              else
                Builder(
                  builder: (context) => Navigator.canPop(context)
                      ? const SizedBox(width: 48, child: BackButton())
                      : const SizedBox.shrink(),
                ),
            ],
          )
        : leading,
    toolbarHeight: desktop ? (toolbarHeight ?? 48) : toolbarHeight,
    backgroundColor: backgroundColor,
    foregroundColor: foregroundColor,
    surfaceTintColor: surfaceTintColor,
    centerTitle: centerTitle,
    title: desktop && title != null ? DragToMoveArea(child: title) : title,
    flexibleSpace: desktop
        ? const DragToMoveArea(child: SizedBox.expand())
        : null,
    actions: [
      ...actions,
      if (desktop && !usesMacOSWindowControls && showWindowControls)
        const DesktopWindowControls(),
    ],
  );
}
