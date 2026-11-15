import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/publication_url_importer.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<LocalPublicationImportResult?> showUrlImportDialog(
  BuildContext context,
) => showDialog<LocalPublicationImportResult>(
  context: context,
  barrierDismissible: false,
  builder: (_) => const UrlImportDialog(),
);

class UrlImportDialog extends ConsumerStatefulWidget {
  const UrlImportDialog({super.key});

  @override
  ConsumerState<UrlImportDialog> createState() => _UrlImportDialogState();
}

class _UrlImportDialogState extends ConsumerState<UrlImportDialog> {
  final _address = TextEditingController();
  UrlImportCancellation? _cancellation;
  UrlImportProgress? _progress;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _cancellation?.cancel();
    _address.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final Uri uri;
    try {
      uri = parsePublicationUrl(_address.text);
    } on FormatException {
      setState(() => _error = l10n.urlImportInvalid);
      return;
    }
    final cancellation = UrlImportCancellation();
    setState(() {
      _busy = true;
      _error = null;
      _cancellation = cancellation;
      _progress = const UrlImportProgress();
    });
    try {
      final result = await ref
          .read(publicationUrlImporterProvider)
          .import(
            uri,
            cancellation: cancellation,
            onProgress: (progress) {
              if (mounted) setState(() => _progress = progress);
            },
          );
      if (mounted) Navigator.pop(context, result);
    } on UrlImportCancelled {
      if (mounted) Navigator.pop(context);
    } on WebDocumentImportRequired {
      if (mounted) setState(() => _error = l10n.urlImportWebDocument);
    } catch (error) {
      if (mounted) {
        setState(() => _error = l10n.unableToAddPublications(error.toString()));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _cancel() {
    if (_progress?.importing == true && _busy) return;
    if (_busy) {
      _cancellation?.cancel();
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final progress = _progress;
    return PopScope(
      canPop: !_busy,
      child: FbooksDialog(
        title: Text(l10n.urlImportTitle),
        canClose: !_busy,
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _address,
                autofocus: true,
                enabled: !_busy,
                autocorrect: false,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.go,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: l10n.urlImportAddress,
                  errorText: _error,
                  errorMaxLines: 4,
                ),
              ),
              if (_busy && progress != null) ...[
                const SizedBox(height: 20),
                LinearProgressIndicator(
                  value: progress.importing ? null : progress.fraction,
                ),
                const SizedBox(height: 8),
                Text(
                  progress.importing
                      ? l10n.importingBooks
                      : l10n.urlImportDownloading,
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy && progress?.importing == true ? null : _cancel,
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(l10n.importBooks),
          ),
        ],
      ),
    );
  }
}
