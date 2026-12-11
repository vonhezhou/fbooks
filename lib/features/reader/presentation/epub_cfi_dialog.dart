import 'dart:async';

import 'package:fbooks/application/reader/epub_cfi_mapping.dart';
import 'package:fbooks/domain/reading/epub_cfi_mapping.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// 对话框独占映射句柄，关闭或修改输入后丢弃在途结果。
class EpubCfiDialog extends StatefulWidget {
  const EpubCfiDialog({super.key, required this.open});
  final Future<EpubCfiMappingSession> Function() open;

  @override
  State<EpubCfiDialog> createState() => _EpubCfiDialogState();
}

class _EpubCfiDialogState extends State<EpubCfiDialog> {
  final _input = TextEditingController();
  Future<EpubCfiMappingSession>? _opening;
  EpubCfiMapping? _preview;
  bool _busy = false;
  bool _failed = false;
  int _generation = 0;

  @override
  void dispose() {
    _generation++;
    _input.dispose();
    final opening = _opening;
    if (opening != null) {
      unawaited(
        opening.then<void>(
          (mapper) => mapper.close(),
          onError: (Object _, StackTrace _) {},
        ),
      );
    }
    super.dispose();
  }

  Future<void> _validate({bool confirm = false}) async {
    final generation = ++_generation;
    final previous = _preview;
    final value = _input.text;
    setState(() {
      _busy = true;
      _failed = false;
    });
    bool cancelled() => !mounted || generation != _generation;
    try {
      final mapper = await (_opening ??= widget.open());
      if (!mounted || cancelled()) return;
      final result = await mapper.resolve(
        value,
        expectedSource: confirm ? previous?.source : null,
        expectedQuote: confirm ? previous?.quote : null,
        isCancelled: cancelled,
      );
      if (!mounted || cancelled()) return;
      if (confirm && previous != null) {
        Navigator.of(context).pop<ReadingLocator>(result.locator);
      } else {
        setState(() {
          _preview = result;
          _busy = false;
        });
      }
    } on Exception {
      if (!cancelled()) {
        setState(() {
          _preview = null;
          _failed = true;
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      constraints: const BoxConstraints(maxWidth: 560),
      title: Text(l10n.epubCfiTitle),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _input,
                minLines: 2,
                maxLines: 5,
                decoration: InputDecoration(labelText: l10n.epubCfiInput),
                onChanged: (_) => setState(() {
                  _generation++;
                  _preview = null;
                  _failed = false;
                  _busy = false;
                }),
              ),
              if (_busy) const LinearProgressIndicator(),
              if (_failed)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(l10n.epubCfiFailure),
                ),
              if (_preview case final preview?) ...[
                const SizedBox(height: 16),
                Text(l10n.epubCfiHint),
                const SizedBox(height: 12),
                SelectableText(preview.previewText),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: _busy || _input.text.trim().isEmpty
              ? null
              : () => _validate(),
          child: Text(l10n.epubCfiValidate),
        ),
        if (_preview != null)
          FilledButton(
            onPressed: _busy ? null : () => _validate(confirm: true),
            child: Text(l10n.epubCfiJump),
          ),
      ],
    );
  }
}
