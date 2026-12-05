import 'dart:math' as math;

import 'package:fbooks/domain/reading/reading_mode.dart';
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
  final size = MediaQuery.sizeOf(context);
  final compact = size.width < 600;
  final desktop = size.width >= 1200;
  final content = InheritedTheme.captureAll(context, child);
  final contents = panel == ReaderPanel.contents;
  final barrierLabel = MaterialLocalizations.of(context)
      .modalBarrierDismissLabel;
  if (compact) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black45,
      barrierLabel: barrierLabel,
      isScrollControlled: true,
      constraints: BoxConstraints(maxWidth: 640, maxHeight: size.height * .9),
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
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: barrierLabel,
    barrierColor: Colors.black45,
    pageBuilder: (context, animation, secondaryAnimation) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: LayoutBuilder(
          builder: (context, constraints) => Align(
            alignment: desktop
                ? (contents ? Alignment.centerLeft : Alignment.centerRight)
                : Alignment.center,
            child: SizedBox(
              key: desktopKey,
              width: math.min(
                desktop ? desktopWidth : 640,
                constraints.maxWidth,
              ),
              height: math.min(840, constraints.maxHeight),
              child: Material(
                elevation: 24,
                shadowColor: Colors.black54,
                borderRadius: BorderRadius.circular(20),
                clipBehavior: Clip.antiAlias,
                child: content,
              ),
            ),
          ),
        ),
      ),
    ),
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOut);
      if (!desktop) {
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: .96, end: 1).animate(curved),
            child: child,
          ),
        );
      }
      return SlideTransition(
        position: Tween<Offset>(
          begin: Offset(contents ? -1 : 1, 0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      );
    },
  );
}

class ReaderSettingsPanel extends StatelessWidget {
  const ReaderSettingsPanel({
    super.key,
    required this.surfaceKey,
    required this.readingMode,
    required this.pageLayout,
    required this.background,
    required this.timeSetting,
    this.curlRenderer,
    this.scopeSetting,
    this.children = const [],
  });

  final Key surfaceKey;
  final Widget readingMode;
  final Widget pageLayout;
  final Widget background;
  final Widget timeSetting;
  final Widget? curlRenderer;
  final Widget? scopeSetting;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final systemGestures = MediaQuery.systemGestureInsetsOf(context);
    final panel = Theme(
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
                  // 最小／最大值的滑柄也必须避开系统边缘返回手势。
                  padding: EdgeInsets.fromLTRB(
                    math.max(24, systemGestures.left),
                    12,
                    math.max(24, systemGestures.right),
                    24,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (scopeSetting case final scope?) ...[
                        scope,
                        const SizedBox(height: 16),
                      ],
                      readingMode,
                      if (curlRenderer case final renderer?) ...[
                        const SizedBox(height: 16),
                        renderer,
                      ],
                      const SizedBox(height: 16),
                      pageLayout,
                      const SizedBox(height: 16),
                      background,
                      const SizedBox(height: 8),
                      timeSetting,
                      if (children.isNotEmpty) ...[
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Divider(height: 1),
                        ),
                        for (
                          var index = 0;
                          index < children.length;
                          index++
                        ) ...[
                          if (index > 0) const SizedBox(height: 16),
                          children[index],
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    // 保留独立控件节点，避免复杂面板在 iOS 原生无障碍树中丢失内容。
    return Semantics(container: true, explicitChildNodes: true, child: panel);
  }
}

class ReaderSettingsMode<T> extends StatelessWidget {
  const ReaderSettingsMode({
    super.key,
    this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String? label;
  final T value;
  final List<(T, String)> options;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) => ReaderSettingsField(
    label: label ?? AppLocalizations.of(context).readingMode,
    child: SegmentedButton<T>(
      showSelectedIcon: false,
      expandedInsets: EdgeInsets.zero,
      segments: [
        for (final (value, label) in options)
          ButtonSegment(
            value: value,
            label: Text(label, textAlign: TextAlign.center, maxLines: 2),
          ),
      ],
      selected: {value},
      onSelectionChanged: onChanged == null
          ? null
          : (selection) => onChanged!(selection.single),
    ),
  );
}

class ReaderSettingsPageLayout extends StatelessWidget {
  const ReaderSettingsPageLayout({
    super.key,
    required this.controlKey,
    required this.value,
    required this.onChanged,
    this.disabledHint,
  });

  final Key controlKey;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? disabledHint;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReaderSettingsField(
          label: l10n.doublePageSpread,
          child: SegmentedButton<bool>(
            key: controlKey,
            showSelectedIcon: false,
            expandedInsets: EdgeInsets.zero,
            segments: [
              ButtonSegment(value: false, label: Text(l10n.singlePage)),
              ButtonSegment(value: true, label: Text(l10n.doublePage)),
            ],
            selected: {value},
            onSelectionChanged: onChanged == null
                ? null
                : (selection) => onChanged!(selection.single),
          ),
        ),
        if (disabledHint case final hint?) ...[
          const SizedBox(height: 8),
          Text(
            hint,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class ReaderSettingsBackground<T> extends StatelessWidget {
  const ReaderSettingsBackground({
    super.key,
    required this.value,
    required this.light,
    required this.gray,
    required this.sepia,
    required this.dark,
    required this.onChanged,
  });

  final T value;
  final T light;
  final T gray;
  final T sepia;
  final T dark;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ReaderSettingsField(
      label: l10n.readerBackground,
      child: DropdownButtonFormField<T>(
        initialValue: value,
        isExpanded: true,
        decoration: const InputDecoration(),
        items: [
          DropdownMenuItem(value: light, child: Text(l10n.light)),
          DropdownMenuItem(value: gray, child: Text(l10n.readerBackgroundGray)),
          DropdownMenuItem(value: sepia, child: Text(l10n.sepia)),
          DropdownMenuItem(value: dark, child: Text(l10n.dark)),
        ],
        onChanged: onChanged == null
            ? null
            : (value) {
                if (value != null) onChanged!(value);
              },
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

class ReaderSettingsReadingMode extends StatelessWidget {
  const ReaderSettingsReadingMode({
    super.key,
    required this.value,
    this.onChanged,
  });
  final ReadingMode value;
  final ValueChanged<ReadingMode>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final options = [
      (ReadingMode.horizontalScroll, l10n.readerHorizontalScroll),
      (ReadingMode.verticalScroll, l10n.readerVerticalScroll),
      (ReadingMode.paperCurl, l10n.readerPaperCurl),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        if (constraints.maxWidth < 108 * options.length * scale) {
          return ReaderSettingsField(
            label: l10n.readingMode,
            child: DropdownButtonFormField<ReadingMode>(
              key: ValueKey(value),
              initialValue: value,
              isExpanded: true,
              items: [
                for (final (mode, label) in options)
                  DropdownMenuItem(value: mode, child: Text(label)),
              ],
              onChanged: onChanged == null
                  ? null
                  : (mode) {
                      if (mode != null) onChanged!(mode);
                    },
            ),
          );
        }
        return ReaderSettingsMode<ReadingMode>(
          value: value,
          options: options,
          onChanged: onChanged,
        );
      },
    );
  }
}
