import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class FlowFootnoteDialog extends StatelessWidget {
  const FlowFootnoteDialog({
    super.key,
    required this.footnote,
    required this.onLinkSelected,
    required this.onShowInText,
  });
  final FlowFootnote footnote;
  final ValueChanged<FlowLinkTarget> onLinkSelected;
  final VoidCallback onShowInText;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.footnote),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(footnote.text),
              for (final link in footnote.links)
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    onLinkSelected(link.target);
                  },
                  child: Text(
                    link.label.isEmpty ? l10n.openFootnoteTarget : link.label,
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.close),
        ),
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
            onShowInText();
          },
          child: Text(l10n.showFootnoteInText),
        ),
      ],
    );
  }
}
