import 'package:fbooks/features/mansou/presentation/mansou_source_settings_page.dart';
import 'package:fbooks/features/mansou/presentation/mansou_source_account_page.dart';
import 'package:fbooks/app/page_layout.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/window/window_caption.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/mansou/presentation/mansou_source_maintenance_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MansouSourceAdministrationPage extends ConsumerStatefulWidget {
  const MansouSourceAdministrationPage({super.key, required this.source});
  final LibrarySource source;
  @override
  ConsumerState<MansouSourceAdministrationPage> createState() =>
      _AdministrationState();
}

class _AdministrationState
    extends ConsumerState<MansouSourceAdministrationPage> {
  List<MansouManagedSource> _items = const [];
  final _selected = <MansouManagedSourceKey>{};
  Map<MansouManagedSourceKey, Object> _errors = {};
  ({Set<MansouManagedSourceKey> keys, bool value, bool favorite})? _retry;
  MansouImportCancellation? _request;
  bool _loading = true;
  bool _loadFailed = false;
  Object? _loadError;
  bool _busy = false;
  String _query = '';
  MansouManagedSourceKind? _kind;
  bool? _enabled;
  bool? _favorite;
  bool get _canEdit => !_loading && !_loadFailed && !_busy && _retry == null;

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
      _loadFailed = false;
    });
    try {
      final items = await ref
          .read(mansouSourceAdministrationClientProvider)
          .list(widget.source, request);
      request.check();
      if (!mounted || _request != request) return;
      final available = items.map((item) => item.key).toSet();
      setState(() {
        _items = items;
        _selected.removeWhere((key) => !available.contains(key));
      });
      ref.invalidate(catalogRemoteSourcesProvider(widget.source));
    } on MansouImportCancelled {
      // 页面退出或更新加载使旧结果失效。
    } catch (error) {
      if (mounted && _request == request) {
        setState(() {
          _loadFailed = true;
          _loadError = error;
        });
      }
    } finally {
      if (mounted && _request == request) setState(() => _loading = false);
    }
  }

  Future<void> _change(
    Set<MansouManagedSourceKey> keys,
    bool value, {
    bool favorite = false,
    bool retry = false,
  }) async {
    if (_busy ||
        _loading ||
        _loadFailed ||
        (!retry && _retry != null) ||
        keys.isEmpty) {
      return;
    }
    final targets = Set<MansouManagedSourceKey>.of(keys);
    final request = _request = MansouImportCancellation();
    setState(() {
      _busy = true;
      _errors = {};
    });
    try {
      MansouSourceChangeResult result;
      if (favorite) {
        try {
          await ref
              .read(mansouSourceAdministrationClientProvider)
              .setFavorite(widget.source, targets.single, value, request);
          request.check();
          result = MansouSourceChangeResult(succeeded: targets, failed: {});
        } on MansouImportCancelled {
          rethrow;
        } catch (error) {
          result = MansouSourceChangeResult(
            succeeded: {},
            failed: {targets.single: error},
          );
        }
      } else {
        result = await ref
            .read(mansouSourceAdministrationProvider)
            .setEnabled(widget.source, targets, value, request);
      }
      request.check();
      if (!mounted) return;
      setState(() {
        _errors = result.failed;
        _retry = result.failed.isEmpty
            ? null
            : (
                keys: result.failed.keys.toSet(),
                value: value,
                favorite: favorite,
              );
        _selected.removeAll(result.succeeded);
      });
      if (result.succeeded.isNotEmpty) {
        ref.invalidate(catalogRemoteSourcesProvider(widget.source));
        await _load();
      }
    } on MansouImportCancelled {
      // 已发送的幂等目标不回滚，重开后从服务器重新读取。
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final visible = _items
        .where(
          (item) =>
              (_kind == null || item.key.kind == _kind) &&
              (_enabled == null || item.enabled == _enabled) &&
              (_favorite == null || item.favorite == _favorite) &&
              item.name.toLowerCase().contains(_query),
        )
        .toList();
    final checked = visible
        .where((item) => _selected.contains(item.key))
        .length;
    final pending = _retry;
    return Scaffold(
      appBar: fbooksAppBar(
        title: Text(l10n.mansouManageSources),
        actions: [
          IconButton(
            tooltip: l10n.mansouMaintenance,
            onPressed: !_canEdit
                ? null
                : () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            MansouSourceMaintenancePage(source: widget.source),
                      ),
                    );
                    if (mounted) await _load();
                  },
            icon: const Icon(Icons.extension_outlined),
          ),
          IconButton(
            tooltip: l10n.retry,
            onPressed: _busy || _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: pageHorizontalPadding(context),
        ),
        child: CustomScrollView(
          key: const PageStorageKey('mansou-managed-sources'),
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      l10n.mansouAdministrationScope(widget.source.name),
                    ),
                  ),
                  TextField(
                    decoration: InputDecoration(
                      hintText: l10n.searchSources,
                      prefixIcon: const Icon(Icons.search),
                    ),
                    onChanged: (value) =>
                        setState(() => _query = value.trim().toLowerCase()),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      DropdownButton<MansouManagedSourceKind>(
                        hint: Text(l10n.sourceAllTypes),
                        value: _kind,
                        items: [
                          DropdownMenuItem(
                            value: null,
                            child: Text(l10n.sourceAllTypes),
                          ),
                          DropdownMenuItem(
                            value: MansouManagedSourceKind.comic,
                            child: Text(l10n.sourceComics),
                          ),
                          DropdownMenuItem(
                            value: MansouManagedSourceKind.novel,
                            child: Text(l10n.sourceBooks),
                          ),
                        ],
                        onChanged: (value) => setState(() => _kind = value),
                      ),
                      DropdownButton<bool>(
                        hint: Text(l10n.mansouAllEnabledStates),
                        value: _enabled,
                        items: [
                          DropdownMenuItem(
                            value: null,
                            child: Text(l10n.mansouAllEnabledStates),
                          ),
                          DropdownMenuItem(
                            value: true,
                            child: Text(l10n.mansouSourceEnabled),
                          ),
                          DropdownMenuItem(
                            value: false,
                            child: Text(l10n.mansouSourceDisabled),
                          ),
                        ],
                        onChanged: (value) => setState(() => _enabled = value),
                      ),
                      FilterChip(
                        label: Text(l10n.mansouFavoriteSources),
                        selected: _favorite == true,
                        onSelected: (value) =>
                            setState(() => _favorite = value ? true : null),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Checkbox(
                        key: const Key('select-visible-managed-sources'),
                        tristate: true,
                        value: checked == 0
                            ? false
                            : checked == visible.length
                            ? true
                            : null,
                        onChanged: !_canEdit || visible.isEmpty
                            ? null
                            : (_) => setState(() {
                                if (checked == visible.length) {
                                  _selected.removeAll(
                                    visible.map((item) => item.key),
                                  );
                                } else {
                                  _selected.addAll(
                                    visible.map((item) => item.key),
                                  );
                                }
                              }),
                      ),
                      Expanded(
                        child: Text(
                          l10n.mansouSourcesSelected(_selected.length),
                        ),
                      ),
                      TextButton(
                        onPressed: !_canEdit || _selected.isEmpty
                            ? null
                            : () => _change(_selected, true),
                        child: Text(l10n.mansouEnableSources),
                      ),
                      TextButton(
                        onPressed: !_canEdit || _selected.isEmpty
                            ? null
                            : () => _change(_selected, false),
                        child: Text(l10n.mansouDisableSources),
                      ),
                    ],
                  ),
                  if (_loading || _busy) const LinearProgressIndicator(),
                  if (_loadFailed)
                    ListTile(
                      title: Text(_safeError(l10n, _loadError)),
                      trailing: TextButton(
                        onPressed: _busy ? null : _load,
                        child: Text(l10n.retry),
                      ),
                    ),
                  if (pending != null)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              l10n.mansouSourceChangesFailed(
                                pending.keys.length,
                              ),
                            ),
                            Text(_safeError(l10n, _errors.values.firstOrNull)),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton(
                                  onPressed: _loading || _loadFailed || _busy
                                      ? null
                                      : () => _change(
                                          pending.keys,
                                          pending.value,
                                          favorite: pending.favorite,
                                          retry: true,
                                        ),
                                  child: Text(l10n.retry),
                                ),
                                TextButton(
                                  onPressed: _busy
                                      ? null
                                      : () => setState(() {
                                          _retry = null;
                                          _errors = {};
                                        }),
                                  child: Text(l10n.cancel),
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
            if (!_loading && !_loadFailed && visible.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Text(l10n.mansouNoSources)),
              )
            else
              SliverList.builder(
                itemCount: visible.length,
                itemBuilder: (context, index) {
                  final item = visible[index];
                  final kind = item.key.kind == MansouManagedSourceKind.comic
                      ? l10n.sourceComics
                      : l10n.sourceBooks;
                  return Card(
                    margin: EdgeInsets.only(
                      top: index == 0 ? 12 : 0,
                      bottom: 12,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Checkbox(
                                key: ValueKey(('select', item.key)),
                                value: _selected.contains(item.key),
                                onChanged: !_canEdit
                                    ? null
                                    : (value) => setState(() {
                                        if (value == true) {
                                          _selected.add(item.key);
                                        } else {
                                          _selected.remove(item.key);
                                        }
                                      }),
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.name,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                    Text(
                                      [
                                        kind,
                                        if (item.version?.isNotEmpty == true)
                                          item.version!,
                                        if (item.subscription?.isNotEmpty ==
                                            true)
                                          item.subscription!,
                                      ].join(' · '),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                key: ValueKey(('favorite', item.key)),
                                tooltip: l10n.mansouFavoriteSources,
                                onPressed: !_canEdit
                                    ? null
                                    : () => _change(
                                        {item.key},
                                        !item.favorite,
                                        favorite: true,
                                      ),
                                icon: Icon(
                                  item.favorite
                                      ? Icons.star
                                      : Icons.star_border,
                                ),
                              ),
                              Switch(
                                key: ValueKey(('enabled', item.key)),
                                value: item.enabled,
                                onChanged: !_canEdit
                                    ? null
                                    : (value) => _change({item.key}, value),
                              ),
                            ],
                          ),
                          Padding(
                            padding: const EdgeInsetsDirectional.only(
                              start: 48,
                              top: 4,
                            ),
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                [
                                  _health(l10n, item.health),
                                  if (item.quality != null)
                                    _quality(l10n, item.quality!),
                                  if (item.qualityScore != null)
                                    '${item.qualityScore}/100',
                                  if (item.searchSupported == false ||
                                      item.downloadSupported == false)
                                    l10n.mansouSourceLimited,
                                ].join(' · '),
                              ),
                            ),
                          ),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: TextButton.icon(
                              key: ValueKey(('account', item.key)),
                              onPressed:
                                  !_canEdit ||
                                      (!item.enabled &&
                                          item.key.kind ==
                                              MansouManagedSourceKind.comic)
                                  ? null
                                  : () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => MansouSourceAccountPage(
                                          server: widget.source,
                                          source: item,
                                        ),
                                      ),
                                    ),
                              icon: const Icon(Icons.person_outline),
                              label: Text(l10n.mansouSourceAccount),
                            ),
                          ),
                          if (item.key.kind == MansouManagedSourceKind.comic)
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: TextButton.icon(
                                key: ValueKey(('settings', item.key)),
                                onPressed: !_canEdit || !item.enabled
                                    ? null
                                    : () => Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) =>
                                              MansouSourceSettingsPage(
                                                server: widget.source,
                                                source: item,
                                              ),
                                        ),
                                      ),
                                icon: const Icon(Icons.tune),
                                label: Text(l10n.mansouSourceSettings),
                              ),
                            ),
                          if (_errors.containsKey(item.key))
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                start: 48,
                                top: 4,
                              ),
                              child: Text(
                                _safeError(l10n, _errors[item.key]),
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

String _safeError(AppLocalizations l10n, Object? error) =>
    error is MansouRequestException
    ? '${l10n.sourceSearchFailed} (HTTP ${error.statusCode})'
    : l10n.sourceSearchFailed;
String _health(AppLocalizations l10n, MansouSourceHealth health) =>
    switch (health) {
      MansouSourceHealth.unknown => l10n.mansouHealthUnknown,
      MansouSourceHealth.available => l10n.mansouHealthAvailable,
      MansouSourceHealth.unstable => l10n.mansouHealthUnstable,
      MansouSourceHealth.suspectedBroken => l10n.mansouHealthSuspectedBroken,
      MansouSourceHealth.restricted => l10n.mansouHealthRestricted,
    };
String _quality(AppLocalizations l10n, String quality) => switch (quality) {
  'normal' => l10n.mansouQualityNormal,
  'preferred' => l10n.mansouQualityPreferred,
  'degraded' => l10n.mansouQualityDegraded,
  'isolated' => l10n.mansouQualityIsolated,
  _ => l10n.mansouQualityObserving,
};
