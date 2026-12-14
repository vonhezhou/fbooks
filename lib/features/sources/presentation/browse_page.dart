import 'package:fbooks/features/remote_files/presentation/remote_file_source_page.dart';
import 'package:fbooks/application/opds/opds_url_credentials.dart';
import 'package:fbooks/app/page_layout.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/sources/presentation/sources_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 独立导航栈随 Tab 保留来源、目录层级和各目录的滚动位置。
class BrowsePage extends ConsumerStatefulWidget {
  const BrowsePage({super.key, required this.active});
  final bool active;

  @override
  ConsumerState<BrowsePage> createState() => _BrowsePageState();
}

class _BrowsePageState extends ConsumerState<BrowsePage> {
  final _navigator = GlobalKey<NavigatorState>();
  LibrarySource? _openedSource;
  final _sourceChanged = ValueNotifier(false);

  @override
  void dispose() {
    _sourceChanged.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(librarySourcesProvider, (_, next) {
      final opened = _openedSource;
      final sources = next.asData?.value;
      if (opened == null || sources == null) return;
      final current = sources
          .where((source) => source.id == opened.id)
          .firstOrNull;
      // 保存配置时即使只更改凭据，也要丢弃旧目录和认证结果。
      if (current != opened) {
        _navigator.currentState?.popUntil((route) => route.isFirst);
        setState(() {
          _openedSource = null;
          _sourceChanged.value = true;
        });
      }
    });
    return NavigatorPopHandler<void>(
      enabled: widget.active,
      onPopWithResult: (_) => _navigator.currentState?.pop(),
      child: Navigator(
        key: _navigator,
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          builder: (context) => ValueListenableBuilder<bool>(
            valueListenable: _sourceChanged,
            builder: (context, changed, _) => _BrowseSources(
              sourceChanged: changed,
              onOpen: (source) async {
                _openedSource = source;
                _sourceChanged.value = false;
                await openSource(context, source, embedded: true);
                if (mounted && identical(_openedSource, source)) {
                  _openedSource = null;
                }
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _BrowseSources extends ConsumerWidget {
  const _BrowseSources({required this.onOpen, required this.sourceChanged});
  final ValueChanged<LibrarySource> onOpen;
  final bool sourceChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final sources = ref.watch(librarySourcesProvider);
    return Material(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: pageHorizontalPadding(context),
              vertical: 16,
            ),
            child: Row(
              key: const Key('browse-header'),
              children: [
                Expanded(
                  child: MediaQuery.sizeOf(context).width < 1200
                      ? const SizedBox.shrink()
                      : Text(
                          l10n.browse,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                ),
                TextButton.icon(
                  onPressed: () => showSourceManagement(context),
                  icon: const Icon(Icons.settings_outlined),
                  label: Text(l10n.sourceManage),
                ),
              ],
            ),
          ),
          if (sourceChanged)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(l10n.browseSourceChanged),
            ),
          Expanded(
            child: sources.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: TextButton(
                  onPressed: () => ref.invalidate(librarySourcesProvider),
                  child: Text(l10n.retry),
                ),
              ),
              data: (items) {
                final browsable = items
                    .where(
                      (source) =>
                          source.endpoint != null &&
                          (source.kind == LibrarySourceKind.webdav ||
                              (smbSupported &&
                                  source.kind == LibrarySourceKind.smb) ||
                              source.kind == LibrarySourceKind.plugin ||
                              source.kind == LibrarySourceKind.opds ||
                              source.kind == LibrarySourceKind.audiobookshelf ||
                              source.kind == LibrarySourceKind.kavita),
                    )
                    .toList();
                if (browsable.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l10n.browseNoSources,
                            textAlign: TextAlign.center,
                          ),
                          TextButton(
                            onPressed: () => showSourceManagement(context),
                            child: Text(l10n.addSource),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return ListView(
                  key: const PageStorageKey('browse-sources'),
                  padding: EdgeInsets.symmetric(
                    horizontal: pageHorizontalPadding(context),
                  ),
                  children: [
                    for (final source in browsable)
                      Card(
                        child: ListTile(
                          leading: Icon(
                            source.kind.isFileSource
                                ? Icons.folder_shared_outlined
                                : source.kind == LibrarySourceKind.opds
                                ? Icons.cloud_outlined
                                : source.kind == LibrarySourceKind.kavita
                                ? Icons.menu_book_outlined
                                : Icons.headphones,
                          ),
                          title: Text(source.name),
                          subtitle: Text(
                            source.kind == LibrarySourceKind.opds
                                ? OpdsUrlCredentials.displayEndpoint(
                                    source.endpoint,
                                  )
                                : source.endpoint.toString(),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => onOpen(source),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
