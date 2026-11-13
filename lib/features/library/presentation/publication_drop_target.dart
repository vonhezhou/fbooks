import 'package:desktop_drop/desktop_drop.dart';
import 'package:fbooks/app/window/window_caption.dart';
import 'package:fbooks/application/library/local_publication_drop_importer.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class PublicationDropTarget extends StatefulWidget {
  const PublicationDropTarget({
    super.key,
    required this.enabled,
    required this.onDrop,
    required this.child,
  });

  final bool enabled;
  final ValueChanged<List<LocalPublicationDrop>> onDrop;
  final Widget child;

  @override
  State<PublicationDropTarget> createState() => _PublicationDropTargetState();
}

class _PublicationDropTargetState extends State<PublicationDropTarget> {
  bool _dragging = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) _dragging = false;
  }

  @override
  void didUpdateWidget(PublicationDropTarget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) _dragging = false;
  }

  @override
  Widget build(BuildContext context) {
    if (!isDesktopTargetPlatform) return widget.child;
    final enabled =
        widget.enabled && (ModalRoute.of(context)?.isCurrent ?? true);
    return DropTarget(
      enable: enabled,
      onDragEntered: (_) => setState(() => _dragging = true),
      // 插件停用时会在 didUpdateWidget 内发出退出通知，此时直接使用已清理的状态。
      onDragExited: enabled ? (_) => setState(() => _dragging = false) : null,
      onDragDone: (details) {
        setState(() => _dragging = false);
        if (!enabled) return;
        widget.onDrop([
          for (final item in details.files)
            LocalPublicationDrop(
              location: Uri.file(item.path),
              appleBookmark: item.extraAppleBookmark,
            ),
        ]);
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (_dragging && enabled)
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(
                  color: Theme.of(context).colorScheme.surface
                      .withValues(alpha: .9),
                  child: Center(
                    child: Text(
                      AppLocalizations.of(context).dropPublications,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
