import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class ReaderContentsPanel extends StatelessWidget {
  const ReaderContentsPanel({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.loading = false,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final bool loading;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 12, 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  AppLocalizations.of(context).tableOfContents,
                  style: Theme.of(context).textTheme.titleLarge,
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
              : ListView.builder(
                  itemCount: itemCount,
                  itemBuilder: itemBuilder,
                ),
        ),
      ],
    ),
  );
}
