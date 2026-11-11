import 'package:flutter/material.dart';

enum ReaderPanel { contents, settings }

// 三种阅读格式共用断点、弹出方向、遮罩及关闭行为。
Future<void> showReaderPanel(
  BuildContext context, {
  required Key desktopKey,
  required Widget child,
  ReaderPanel panel = ReaderPanel.settings,
  double desktopWidth = 420,
}) {
  final desktop = MediaQuery.sizeOf(context).width >= 1200;
  final content = InheritedTheme.captureAll(context, child);
  final contents = panel == ReaderPanel.contents;
  final barrierLabel = MaterialLocalizations.of(context)
      .modalBarrierDismissLabel;
  if (!desktop) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black26,
      barrierLabel: barrierLabel,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 640),
      useSafeArea: true,
      builder: (context) => SizedBox(
        width: double.infinity,
        height: contents ? MediaQuery.sizeOf(context).height * .8 : null,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          child: content,
        ),
      ),
    );
  }

  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: barrierLabel,
    barrierColor: Colors.black26,
    pageBuilder: (context, animation, secondaryAnimation) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Align(
          alignment: contents ? Alignment.centerLeft : Alignment.centerRight,
          child: SizedBox(
            key: desktopKey,
            width: desktopWidth.clamp(0, MediaQuery.sizeOf(context).width - 40),
            height: MediaQuery.sizeOf(context).height - 40,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: content,
            ),
          ),
        ),
      ),
    ),
    transitionBuilder: (context, animation, secondaryAnimation, child) =>
        SlideTransition(
          position: Tween<Offset>(
            begin: Offset(contents ? -1 : 1, 0),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOut)),
          child: child,
        ),
  );
}
