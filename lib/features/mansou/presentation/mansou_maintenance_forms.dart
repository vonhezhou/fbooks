import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/application/mansou/mansou_source_maintenance.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/mansou/presentation/mansou_maintenance_error.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MansouSubscriptionEditor extends ConsumerStatefulWidget {
  const MansouSubscriptionEditor({
    super.key,
    required this.source,
    this.subscription,
  });
  final LibrarySource source;
  final MansouSubscription? subscription;
  @override
  ConsumerState<MansouSubscriptionEditor> createState() =>
      _SubscriptionEditorState();
}

class _SubscriptionEditorState extends ConsumerState<MansouSubscriptionEditor> {
  late final _name = TextEditingController(text: widget.subscription?.name);
  late final _url = TextEditingController(
    text: widget.subscription?.url?.toString(),
  );
  late final _cdn = TextEditingController(
    text: widget.subscription?.cdnBaseUrl,
  );
  late var _kind = widget.subscription?.kind ?? MansouManagedSourceKind.comic;
  late var _enabled = widget.subscription?.enabled ?? true;
  bool _saving = false, _uncertain = false;
  String? _error;
  MansouImportCancellation? _request;
  @override
  void dispose() {
    _request?.isCancelled = true;
    _name.dispose();
    _url.dispose();
    _cdn.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final request = _request = MansouImportCancellation();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(mansouSourceMaintenanceClientProvider)
          .saveSubscription(
            widget.source,
            kind: _kind,
            id: widget.subscription?.id,
            name: _name.text,
            url: _url.text,
            cdnBaseUrl: _cdn.text,
            enabled: _enabled,
            cancellation: request,
          );
      request.check();
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = mansouMaintenanceError(AppLocalizations.of(context), error);
          _uncertain =
              error is! MansouRequestException && error is! FormatException;
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PopScope(
      canPop: !_saving,
      child: FbooksDialog(
        title: Text(
          widget.subscription == null
              ? l.mansouAddSubscription
              : l.mansouEditSubscription,
        ),
        canClose: !_saving,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.mansouAdministrationScope(widget.source.name)),
            const SizedBox(height: 12),
            if (widget.subscription == null)
              DropdownButton<MansouManagedSourceKind>(
                value: _kind,
                isExpanded: true,
                items: [
                  DropdownMenuItem(
                    value: MansouManagedSourceKind.comic,
                    child: Text(l.sourceComics),
                  ),
                  DropdownMenuItem(
                    value: MansouManagedSourceKind.novel,
                    child: Text(l.sourceBooks),
                  ),
                ],
                onChanged: _saving ? null : (v) => setState(() => _kind = v!),
              ),
            TextField(
              key: const Key('subscription-name'),
              controller: _name,
              enabled: !_saving,
              decoration: InputDecoration(labelText: l.mansouSubscriptionName),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('subscription-url'),
              controller: _url,
              enabled: !_saving,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(labelText: l.mansouSubscriptionUrl),
            ),
            if (_kind == MansouManagedSourceKind.comic) ...[
              const SizedBox(height: 12),
              TextField(
                key: const Key('subscription-cdn'),
                controller: _cdn,
                enabled: !_saving,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(labelText: l.mansouSubscriptionCdn),
              ),
            ],
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l.mansouSubscriptionEnabled),
              value: _enabled,
              onChanged: _saving ? null : (v) => setState(() => _enabled = v),
            ),
            if (_kind == MansouManagedSourceKind.novel)
              Text(l.mansouNovelRefreshWarning),
            if (_error != null) Text(_error!),
            if (_saving) const LinearProgressIndicator(),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              if (_saving) {
                _request?.isCancelled = true;
                Navigator.pop(context, false);
              } else {
                Navigator.pop(context, _uncertain ? false : null);
              }
            },
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: _saving || _uncertain ? null : _save,
            child: Text(l.save),
          ),
        ],
      ),
    );
  }
}

class MansouNovelImportDialog extends ConsumerStatefulWidget {
  const MansouNovelImportDialog({super.key, required this.source});
  final LibrarySource source;
  @override
  ConsumerState<MansouNovelImportDialog> createState() => _NovelImportState();
}

class _NovelImportState extends ConsumerState<MansouNovelImportDialog> {
  final _json = TextEditingController();
  MansouImportCancellation? _request;
  MansouNovelImportResult? _result;
  bool _saving = false, _uncertain = false;
  String? _error;
  @override
  void dispose() {
    _request?.isCancelled = true;
    _json.dispose();
    super.dispose();
  }

  Future<void> _import() async {
    final request = _request = MansouImportCancellation();
    setState(() {
      _saving = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await ref
          .read(mansouSourceMaintenanceClientProvider)
          .importNovels(widget.source, _json.text, request);
      request.check();
      if (mounted) setState(() => _result = result);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = mansouMaintenanceError(AppLocalizations.of(context), error);
          _uncertain =
              error is! MansouRequestException && error is! FormatException;
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final result = _result;
    return PopScope(
      canPop: !_saving,
      child: FbooksDialog(
        title: Text(l.mansouImportRules),
        canClose: !_saving,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.mansouAdministrationScope(widget.source.name)),
            const SizedBox(height: 12),
            TextField(
              key: const Key('novel-rules-json'),
              controller: _json,
              enabled: !_saving,
              minLines: 6,
              maxLines: 10,
              decoration: InputDecoration(labelText: l.mansouRulesJson),
            ),
            if (_saving) const LinearProgressIndicator(),
            if (_error != null) Text(_error!),
            if (result != null) ...[
              Text(
                l.mansouImportSummary(result.imported, result.rejected.length),
              ),
              for (final row in result.rejected)
                Text(
                  '${row.name}: ${switch (row.reason) {
                    MansouRuleRejection.browser => l.mansouRuleBrowser,
                    MansouRuleRejection.missingDownload => l.mansouRuleMissingDownload,
                    MansouRuleRejection.unsupportedDownload => l.mansouRuleUnsupportedDownload,
                  }}',
                ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              if (_saving) {
                _request?.isCancelled = true;
                Navigator.pop(context, false);
              } else {
                Navigator.pop(
                  context,
                  result != null
                      ? true
                      : _uncertain
                      ? false
                      : null,
                );
              }
            },
            child: Text(result != null ? l.close : l.cancel),
          ),
          FilledButton(
            onPressed: _saving || _uncertain ? null : _import,
            child: Text(l.mansouImportRules),
          ),
        ],
      ),
    );
  }
}
