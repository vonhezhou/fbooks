import 'package:fbooks/l10n/app_localizations.dart';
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

class ReaderSettingsPanel extends StatelessWidget {
  const ReaderSettingsPanel({
    super.key,
    required this.surfaceKey,
    required this.children,
  });

  final Key surfaceKey;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        sliderTheme: theme.sliderTheme.copyWith(padding: EdgeInsets.zero),
        switchTheme: theme.switchTheme.copyWith(
          padding: const EdgeInsets.symmetric(vertical: 8),
        ),
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
        ),
        segmentedButtonTheme: SegmentedButtonThemeData(
          style: ButtonStyle(
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            padding: const WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            ),
          ),
        ),
      ),
      child: Material(
        key: surfaceKey,
        color: theme.colorScheme.surface,
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        AppLocalizations.of(context).readingSettings,
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: AppLocalizations.of(context).closeSettings,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Divider(
                height: 1,
                color: theme.colorScheme.outlineVariant.withValues(alpha: .5),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ReaderSettingsField extends StatelessWidget {
  const ReaderSettingsField({
    super.key,
    required this.label,
    this.valueLabel,
    required this.child,
  });

  final String label;
  final String? valueLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: style)),
            if (valueLabel case final value?) Text(value, style: style),
          ],
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}
