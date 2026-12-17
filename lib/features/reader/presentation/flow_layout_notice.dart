import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// 版式声明的降级提示不进入正文坐标或选文内容。
class FlowLayoutNotice extends StatelessWidget {
  const FlowLayoutNotice({super.key, required this.features, this.onPreview});
  final VoidCallback? onPreview;

  final Set<FlowLayoutFeature> features;

  @override
  Widget build(BuildContext context) {
    final fixed = features.contains(FlowLayoutFeature.fixedLayout);
    final vertical = features.contains(FlowLayoutFeature.verticalWriting);
    final l10n = AppLocalizations.of(context);
    final message = fixed && vertical
        ? l10n.readerFixedAndVerticalLayoutNotice
        : fixed
        ? l10n.readerFixedLayoutNotice
        : l10n.readerVerticalLayoutNotice;
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: SelectionContainer.disabled(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  message,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                if (onPreview != null)
                  TextButton(
                    onPressed: onPreview,
                    child: Text(
                      vertical
                          ? l10n.previewVerticalLayout
                          : l10n.previewFixedLayout,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
