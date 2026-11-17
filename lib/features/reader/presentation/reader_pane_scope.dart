import 'package:fbooks/features/reader/presentation/reader_pair_navigation.dart';
import 'package:flutter/widgets.dart';

/// 将窗格焦点与阅读器实例绑定，普通单书入口保持默认激活。
class ReaderPaneScope extends InheritedWidget {
  const ReaderPaneScope({
    super.key,
    this.navigation,
    this.publicationId,
    required this.active,
    required this.paired,
    required this.onClose,
    required this.onOpenCompanion,
    required super.child,
  });

  final ReaderPairNavigation? navigation;
  final String? publicationId;
  final bool active;
  final bool paired;
  final VoidCallback onClose;
  final VoidCallback? onOpenCompanion;

  static ReaderPaneScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ReaderPaneScope>();

  static bool isActive(BuildContext context) =>
      maybeOf(context)?.active ?? true;

  @override
  bool updateShouldNotify(ReaderPaneScope oldWidget) =>
      active != oldWidget.active ||
      paired != oldWidget.paired ||
      publicationId != oldWidget.publicationId ||
      navigation != oldWidget.navigation;
}
