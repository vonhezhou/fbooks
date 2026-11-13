import 'package:flutter/material.dart';

/// 应用弹窗共用尺寸、内容样式和操作区，长内容在操作区上方滚动。
class FbooksDialog extends StatelessWidget {
  const FbooksDialog({
    super.key,
    required this.title,
    required this.content,
    this.actions = const [],
    this.destructive = false,
    this.canClose = true,
  });

  final Widget title;
  final Widget content;
  final List<Widget> actions;
  final bool destructive;
  final bool canClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
    );
    final buttonStyle = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(80, 40)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      ),
      shape: WidgetStatePropertyAll(buttonShape),
    );
    return Theme(
      data: theme.copyWith(
        filledButtonTheme: FilledButtonThemeData(
          style: buttonStyle.merge(
            FilledButton.styleFrom(
              backgroundColor: destructive ? colors.error : null,
              foregroundColor: destructive ? colors.onError : null,
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(style: buttonStyle),
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 16,
          ),
        ),
        listTileTheme: theme.listTileTheme.copyWith(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          selectedTileColor: colors.primary.withValues(alpha: .08),
        ),
        checkboxTheme: theme.checkboxTheme.copyWith(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
          side: BorderSide(color: colors.outline, width: 1.5),
        ),
        expansionTileTheme: theme.expansionTileTheme.copyWith(
          tilePadding: const EdgeInsets.symmetric(horizontal: 12),
          childrenPadding: const EdgeInsets.only(left: 28),
          backgroundColor: Colors.transparent,
          collapsedBackgroundColor: Colors.transparent,
          shape: const Border(),
          collapsedShape: const Border(),
          iconColor: colors.onSurfaceVariant,
          textColor: colors.onSurface,
        ),
      ),
      child: AlertDialog(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        elevation: 4,
        shadowColor: Colors.black.withValues(alpha: .25),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colors.outlineVariant.withValues(alpha: .35)),
        ),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        constraints: BoxConstraints(
          minWidth: 280,
          maxWidth: 520,
          maxHeight: MediaQuery.sizeOf(context).height * .85,
        ),
        scrollable: true,
        titlePadding: const EdgeInsets.fromLTRB(24, 20, 16, 16),
        titleTextStyle: theme.textTheme.titleLarge?.copyWith(
          color: colors.onSurface,
        ),
        title: Row(
          children: [
            Expanded(child: title),
            IconButton(
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              onPressed: canClose
                  ? () => Navigator.of(context).maybePop()
                  : null,
              icon: const Icon(Icons.close, size: 20),
              style: IconButton.styleFrom(
                foregroundColor: colors.onSurfaceVariant,
                minimumSize: const Size(40, 40),
              ),
            ),
          ],
        ),
        contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        contentTextStyle: theme.textTheme.bodyMedium?.copyWith(
          color: colors.onSurfaceVariant,
          height: 1.5,
        ),
        content: SizedBox(width: 440, child: content),
        actionsPadding: EdgeInsets.zero,
        actions: actions.isEmpty
            ? null
            : [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow.withValues(alpha: .55),
                    border: Border(
                      top: BorderSide(
                        color: colors.outlineVariant.withValues(alpha: .35),
                      ),
                    ),
                  ),
                  child: OverflowBar(
                    alignment: MainAxisAlignment.end,
                    overflowAlignment: OverflowBarAlignment.end,
                    spacing: 8,
                    overflowSpacing: 8,
                    children: actions,
                  ),
                ),
              ],
      ),
    );
  }
}
