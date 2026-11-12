import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

// 目录项表示其后的一段内容；同一位置的多个标题沿用第一个入口。
int? readerContentsIndexForPosition(List<int?> positions, int position) {
  int? selected;
  int? nearest;
  for (final (index, start) in positions.indexed) {
    if (start != null &&
        start <= position &&
        (nearest == null || start > nearest)) {
      nearest = start;
      selected = index;
    }
  }
  return selected;
}

class ReaderContentsPanel extends StatelessWidget {
  const ReaderContentsPanel({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.selectedIndex,
    this.currentPosition,
    this.loading = false,
  }) : assert(
         selectedIndex == null ||
             (selectedIndex >= 0 && selectedIndex < itemCount),
       );

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final int? selectedIndex;
  final String? currentPosition;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final start = selectedIndex ?? 0;
    const centerKey = ValueKey('reader-contents-current-sliver');
    return Material(
      color: theme.colorScheme.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocalizations.of(context).tableOfContents,
                        style: theme.textTheme.titleLarge,
                      ),
                      if (currentPosition case final position?) ...[
                        const SizedBox(height: 4),
                        Text(
                          AppLocalizations.of(context)
                              .currentReadingPosition(position),
                          key: const Key('reader-contents-position'),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: AppLocalizations.of(context).closeTableOfContents,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : ListTileTheme(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                    selectedColor: theme.colorScheme.onSecondaryContainer,
                    selectedTileColor: theme.colorScheme.secondaryContainer,
                    // 从当前项向上下两侧惰性布局，兼容换行标题和大字号。
                    child: CustomScrollView(
                      key: ValueKey((start, itemCount)),
                      center: centerKey,
                      anchor: start == 0 ? 0 : .35,
                      semanticChildCount: itemCount,
                      slivers: [
                        if (start > 0)
                          SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) =>
                                  itemBuilder(context, start - index - 1),
                              childCount: start,
                              semanticIndexCallback: (_, index) =>
                                  start - index - 1,
                            ),
                          ),
                        SliverList(
                          key: centerKey,
                          delegate: SliverChildBuilderDelegate(
                            (context, index) =>
                                itemBuilder(context, start + index),
                            childCount: itemCount - start,
                            semanticIndexOffset: start,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
