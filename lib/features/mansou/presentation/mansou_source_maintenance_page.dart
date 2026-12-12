import 'package:fbooks/app/page_layout.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/window/window_caption.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/application/mansou/mansou_source_maintenance.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/mansou/presentation/mansou_maintenance_forms.dart';
import 'package:fbooks/features/mansou/presentation/mansou_maintenance_error.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MansouSourceMaintenancePage extends ConsumerStatefulWidget {
  const MansouSourceMaintenancePage({super.key, required this.source});
  final LibrarySource source;
  @override
  ConsumerState<MansouSourceMaintenancePage> createState() =>
      _MaintenanceState();
}

class _MaintenanceState extends ConsumerState<MansouSourceMaintenancePage> {
  List<MansouManagedSource> _installed = [];
  List<MansouInstallableSource> _available = [];
  List<MansouSubscription> _subscriptions = [];
  final _selected = <MansouManagedSourceKey>{};
  Map<MansouManagedSourceKey, Object> _failed = {};
  MansouImportCancellation? _request;
  bool _loading = true, _busy = false, _ready = false, _needsRead = false;
  String? _message;
  String _query = '';
  MansouManagedSourceKind? _kind;
  int _tab = 0;
  MansouSourceMaintenanceClient get _client =>
      ref.read(mansouSourceMaintenanceClientProvider);
  bool get _canEdit => _ready && !_loading && !_busy && !_needsRead;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _request?.isCancelled = true;
    super.dispose();
  }

  Future<void> _load() async {
    _request?.isCancelled = true;
    final request = _request = MansouImportCancellation();
    setState(() {
      _loading = true;
      _ready = false;
    });
    try {
      final values = await Future.wait<Object>([
        ref
            .read(mansouSourceAdministrationClientProvider)
            .list(widget.source, request),
        _client.available(widget.source, request),
        _client.subscriptions(widget.source, request),
      ]);
      request.check();
      if (!mounted || _request != request) return;
      setState(() {
        _installed = values[0] as List<MansouManagedSource>;
        _available = values[1] as List<MansouInstallableSource>;
        _subscriptions = values[2] as List<MansouSubscription>;
        final existing = _installed
            .where((r) => r.canRemove)
            .map((r) => r.key)
            .toSet();
        _selected.removeWhere((k) => !existing.contains(k));
        _failed.removeWhere((k, _) => !existing.contains(k));
        _ready = true;
        _needsRead = false;
      });
      ref.invalidate(catalogRemoteSourcesProvider(widget.source));
    } on MansouImportCancelled {
      /* 新请求或退出后不接受旧结果。 */
    } catch (error) {
      if (mounted && _request == request) {
        setState(
          () =>
              _message = AppLocalizations.of(context)
                  .mansouMaintenanceLoadFailed,
        );
      }
    } finally {
      if (mounted && _request == request) setState(() => _loading = false);
    }
  }

  Future<bool> _confirm(
    String title,
    String targets,
    String warning, {
    bool destructive = false,
  }) async {
    final l = AppLocalizations.of(context);
    return await showDialog<bool>(
          context: context,
          builder: (context) => FbooksDialog(
            title: Text(title),
            destructive: destructive,
            content: Text(
              '${l.mansouMaintenanceConfirm(widget.source.name, targets)}\n\n$warning',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(l.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(title),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _run(
    Future<void> Function(MansouImportCancellation) action,
  ) async {
    if (!_canEdit) return;
    final request = _request = MansouImportCancellation();
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await action(request);
      request.check();
      if (!mounted) return;
      setState(
        () => _message ??= AppLocalizations.of(context).mansouOperationComplete,
      );
      await _load();
    } catch (error) {
      if (mounted) {
        setState(() {
          _message = mansouMaintenanceError(
            AppLocalizations.of(context),
            error,
          );
          _needsRead = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(
    Set<MansouManagedSourceKey> keys, {
    bool retry = false,
  }) async {
    if (!_canEdit || keys.isEmpty) return;
    final targets = Set<MansouManagedSourceKey>.of(keys);
    final names = _installed
        .where((r) => targets.contains(r.key))
        .map((r) => '${r.name} (${r.key.id})')
        .join('\n');
    final l = AppLocalizations.of(context);
    if (!retry &&
        !await _confirm(
          l.mansouRemoveSources,
          names,
          l.mansouRemoteRemoveWarning,
          destructive: true,
        )) {
      return;
    }
    if (!mounted || !_canEdit) return;
    await _run((request) async {
      final result = await ref
          .read(mansouSourceMaintenanceProvider)
          .remove(widget.source, targets, request);
      if (!mounted) return;
      setState(() {
        _failed = Map.of(result.failed);
        _selected.removeAll(result.succeeded);
        if (result.failed.isNotEmpty) {
          _message = AppLocalizations.of(context)
              .mansouSourceChangesFailed(result.failed.length);
        }
      });
    });
  }

  Future<void> _install(MansouInstallableSource row) async {
    final l = AppLocalizations.of(context);
    if (!await _confirm(
      l.mansouInstall,
      '${row.name}\n${row.version}\n${row.subscription}\n${row.variant}',
      l.mansouInstallWarning,
    )) {
      return;
    }
    if (mounted) {
      await _run((request) => _client.install(widget.source, row, request));
    }
  }

  Future<void> _subscriptionAction(
    MansouSubscription row, {
    required bool remove,
  }) async {
    final l = AppLocalizations.of(context);
    final warning = remove
        ? (row.kind == MansouManagedSourceKind.comic
              ? l.mansouComicSubscriptionRemoveWarning
              : l.mansouNovelSubscriptionRemoveWarning)
        : (row.kind == MansouManagedSourceKind.novel
              ? l.mansouNovelRefreshWarning
              : l.mansouAdministrationScope(widget.source.name));
    if (!await _confirm(
      remove ? l.mansouRemoveSubscription : l.mansouRefreshSubscription,
      '${row.name} (${row.id})',
      warning,
      destructive: remove,
    )) {
      return;
    }
    if (mounted) {
      await _run(
        (request) => remove
            ? _client.removeSubscription(widget.source, row, request)
            : _client.refreshSubscription(widget.source, row, request),
      );
    }
  }

  Future<void> _editSubscription([MansouSubscription? row]) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          MansouSubscriptionEditor(source: widget.source, subscription: row),
    );
    if (!mounted) return;
    if (result != null) {
      setState(
        () => _message = result
            ? AppLocalizations.of(context).mansouOperationComplete
            : AppLocalizations.of(context).mansouMutationUnknown,
      );
    }
    await _load();
  }

  Future<void> _import() async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => MansouNovelImportDialog(source: widget.source),
    );
    if (mounted) {
      if (result == false) {
        setState(
          () => _message = AppLocalizations.of(context).mansouMutationUnknown,
        );
      }
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final installed = _installed
        .where(
          (r) =>
              (_kind == null || r.key.kind == _kind) &&
              r.name.toLowerCase().contains(_query),
        )
        .toList();
    final available = _available
        .where((r) => r.name.toLowerCase().contains(_query))
        .toList();
    final subscriptions = _subscriptions
        .where(
          (r) =>
              (_kind == null || r.kind == _kind) &&
              r.name.toLowerCase().contains(_query),
        )
        .toList();
    final count = switch (_tab) {
      0 => installed.length,
      1 => available.length,
      _ => subscriptions.length,
    };
    return Scaffold(
      appBar: fbooksAppBar(
        title: Text(l.mansouMaintenance),
        actions: [
          IconButton(
            tooltip: l.retry,
            onPressed: _busy || _loading
                ? null
                : () async {
                    setState(() => _message = null);
                    await _load();
                  },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: pageHorizontalPadding(context),
            ),
            child: CustomScrollView(
              key: const PageStorageKey('mansou-maintenance'),
              slivers: [
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          l.mansouAdministrationScope(widget.source.name),
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final entry in [
                            (l.mansouInstalled, 0),
                            (l.mansouAvailable, 1),
                            (l.mansouSubscriptions, 2),
                          ])
                            ChoiceChip(
                              label: Text(entry.$1),
                              selected: _tab == entry.$2,
                              onSelected: _busy
                                  ? null
                                  : (_) => setState(() {
                                      _tab = entry.$2;
                                      _selected.clear();
                                    }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        decoration: InputDecoration(
                          hintText: l.searchSources,
                          prefixIcon: const Icon(Icons.search),
                        ),
                        onChanged: (value) => setState(() {
                          _query = value.trim().toLowerCase();
                          _selected.clear();
                        }),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (_tab != 1)
                            DropdownButton<MansouManagedSourceKind?>(
                              value: _kind,
                              hint: Text(l.sourceAllTypes),
                              items: [
                                DropdownMenuItem(
                                  value: null,
                                  child: Text(l.sourceAllTypes),
                                ),
                                DropdownMenuItem(
                                  value: MansouManagedSourceKind.comic,
                                  child: Text(l.sourceComics),
                                ),
                                DropdownMenuItem(
                                  value: MansouManagedSourceKind.novel,
                                  child: Text(l.sourceBooks),
                                ),
                              ],
                              onChanged: _busy
                                  ? null
                                  : (value) => setState(() {
                                      _kind = value;
                                      _selected.clear();
                                    }),
                            ),
                          if (_tab == 0) ...[
                            TextButton(
                              onPressed: !_canEdit || _failed.isNotEmpty
                                  ? null
                                  : () => setState(
                                      () => _selected.addAll(
                                        installed
                                            .where((r) => r.canRemove)
                                            .map((r) => r.key),
                                      ),
                                    ),
                              child: Text(l.mansouSelectFiltered),
                            ),
                            FilledButton(
                              onPressed:
                                  !_canEdit ||
                                      _selected.isEmpty ||
                                      _failed.isNotEmpty
                                  ? null
                                  : () => _remove(_selected),
                              child: Text(
                                '${l.mansouRemoveSources} (${_selected.length})',
                              ),
                            ),
                            OutlinedButton(
                              onPressed: _canEdit ? _import : null,
                              child: Text(l.mansouImportRules),
                            ),
                          ],
                          if (_tab == 2)
                            FilledButton(
                              onPressed: _canEdit
                                  ? () => _editSubscription()
                                  : null,
                              child: Text(l.mansouAddSubscription),
                            ),
                        ],
                      ),
                      if (_loading || _busy) const LinearProgressIndicator(),
                      if (_busy)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () => _request?.isCancelled = true,
                            child: Text(l.cancel),
                          ),
                        ),
                      if (_message != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(_message!),
                        ),
                      if (_failed.isNotEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  l.mansouSourceChangesFailed(_failed.length),
                                ),
                                for (final e in _failed.entries)
                                  Text(
                                    '${_installed.where((r) => r.key == e.key).firstOrNull?.name ?? e.key.id}: ${mansouMaintenanceError(l, e.value)}',
                                  ),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    TextButton(
                                      onPressed: _canEdit
                                          ? () => _remove(
                                              _failed.keys.toSet(),
                                              retry: true,
                                            )
                                          : null,
                                      child: Text(l.retry),
                                    ),
                                    TextButton(
                                      onPressed: _busy
                                          ? null
                                          : () => setState(() => _failed = {}),
                                      child: Text(l.cancel),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                SliverList.builder(
                  itemCount: count,
                  itemBuilder: (context, index) {
                    if (_tab == 0) {
                      final row = installed[index];
                      return Card(
                        child: Row(
                          children: [
                            Expanded(
                              child: CheckboxListTile(
                                key: ValueKey(
                                  'source-${row.key.kind.name}-${row.key.id}',
                                ),
                                value: _selected.contains(row.key),
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                onChanged:
                                    !_canEdit ||
                                        !row.canRemove ||
                                        _failed.isNotEmpty
                                    ? null
                                    : (value) => setState(() {
                                        value == true
                                            ? _selected.add(row.key)
                                            : _selected.remove(row.key);
                                      }),
                                title: Text(row.name),
                                subtitle: Text(
                                  '${row.key.kind == MansouManagedSourceKind.comic ? l.sourceComics : l.sourceBooks} · ${row.version ?? ''}${row.canRemove ? '' : '\n${l.mansouBuiltinProtected}'}',
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: l.mansouRemoveSources,
                              onPressed:
                                  _canEdit && row.canRemove && _failed.isEmpty
                                  ? () => _remove({row.key})
                                  : null,
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                      );
                    }
                    if (_tab == 1) {
                      final row = available[index];
                      final current = _installed
                          .where(
                            (r) =>
                                r.key.kind == MansouManagedSourceKind.comic &&
                                r.key.id == row.key,
                          )
                          .firstOrNull;
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                row.name,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text('${row.subscription} · ${row.variant}'),
                              Text(
                                l.mansouVersionDetails(
                                  row.version,
                                  current?.version ?? '—',
                                ),
                              ),
                              if (current?.version == row.version)
                                Text(l.mansouNoUpdates),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  key: ValueKey('install-${row.reference}'),
                                  onPressed: _canEdit
                                      ? () => _install(row)
                                      : null,
                                  child: Text(
                                    current == null
                                        ? l.mansouInstall
                                        : l.mansouInstallVersion,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    final row = subscriptions[index];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              row.name,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              '${row.kind == MansouManagedSourceKind.comic ? l.sourceComics : l.sourceBooks} · ${l.mansouSourceCount(row.count)}',
                            ),
                            if (row.error != null)
                              Text(l.mansouSubscriptionIssue),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                TextButton(
                                  onPressed: _canEdit && row.editable
                                      ? () => _editSubscription(row)
                                      : null,
                                  child: Text(l.mansouEditSubscription),
                                ),
                                TextButton(
                                  onPressed:
                                      _canEdit &&
                                          row.editable &&
                                          (row.kind ==
                                                  MansouManagedSourceKind
                                                      .novel ||
                                              row.enabled)
                                      ? () => _subscriptionAction(
                                          row,
                                          remove: false,
                                        )
                                      : null,
                                  child: Text(l.mansouRefreshSubscription),
                                ),
                                TextButton(
                                  onPressed: _canEdit && row.editable
                                      ? () => _subscriptionAction(
                                          row,
                                          remove: true,
                                        )
                                      : null,
                                  child: Text(l.mansouRemoveSubscription),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 96)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
