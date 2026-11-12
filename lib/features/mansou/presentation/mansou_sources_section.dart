import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/mansou/mansou_source_manager.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/mansou/presentation/mansou_downloads_page.dart';
import 'package:fbooks/features/mansou/presentation/mansou_source_editor.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MansouSourcesSection extends ConsumerWidget {
  const MansouSourcesSection({super.key, required this.query});

  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final sources = ref.watch(librarySourcesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: () => showMansouSourceEditor(context),
            icon: const Icon(Icons.add),
            label: Text(l10n.mansouAddServer),
          ),
        ),
        const SizedBox(height: 12),
        sources.when(
          data: (items) {
            final matchesSection = 'mansou ${l10n.mansouDescription}'
                .toLowerCase()
                .contains(query.trim().toLowerCase());
            final visible = items
                .where((source) => source.kind == LibrarySourceKind.mansou)
                .where(
                  (source) =>
                      matchesSection ||
                      '${source.name} ${source.endpoint}'
                          .toLowerCase()
                          .contains(query.trim().toLowerCase()),
                )
                .toList();
            if (visible.isEmpty) return Text(l10n.mansouNoServers);
            return Column(
              children: [
                for (final source in visible)
                  _MansouSourceTile(key: ValueKey(source.id), source: source),
              ],
            );
          },
          loading: () => const LinearProgressIndicator(),
          error: (error, stackTrace) => TextButton(
            onPressed: () => ref.invalidate(librarySourcesProvider),
            child: Text(l10n.mansouServersLoadFailed),
          ),
        ),
      ],
    );
  }
}

class _MansouSourceTile extends ConsumerStatefulWidget {
  const _MansouSourceTile({super.key, required this.source});

  final LibrarySource source;

  @override
  ConsumerState<_MansouSourceTile> createState() => _MansouSourceTileState();
}

class _MansouSourceTileState extends ConsumerState<_MansouSourceTile> {
  bool _busy = false;
  String? _result;

  @override
  void didUpdateWidget(covariant _MansouSourceTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.source, widget.source)) _result = null;
  }

  Future<void> _test() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _result = null;
    });
    try {
      final token = await ref
          .read(mansouTokenRepositoryProvider)
          .load(widget.source.id);
      await ref
          .read(mansouClientProvider)
          .listDownloads(widget.source, token: token);
      if (mounted) {
        setState(
          () =>
              _result = AppLocalizations.of(context).catalogConnectionSucceeded,
        );
      }
    } catch (error) {
      if (mounted) setState(() => _result = mansouErrorMessage(context, error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove() async {
    if (_busy) return;
    setState(() => _busy = true);
    final l10n = AppLocalizations.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => FbooksDialog(
        destructive: true,
        title: Text(l10n.mansouRemoveServer),
        content: Text(widget.source.endpoint.toString()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.remove),
          ),
        ],
      ),
    );
    if (!mounted) return;
    try {
      if (confirm == true) {
        await ref.read(mansouSourceManagerProvider).remove(widget.source);
        ref.invalidate(librarySourcesProvider);
        ref.invalidate(mansouDownloadsProvider);
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _result = error is MansouSourceHasPublications
              ? l10n.mansouServerHasBooks
              : l10n.catalogSaveFailed,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.source.name,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          Text(widget.source.endpoint.toString()),
          if (_busy) const LinearProgressIndicator(),
          if (_result != null) Text(_result!),
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                onPressed: _busy
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (context) =>
                              MansouDownloadsPage(source: widget.source),
                        ),
                      ),
                child: Text(l10n.mansouCompletedDownloads),
              ),
              TextButton(
                onPressed: _busy ? null : _test,
                child: Text(l10n.testCatalogConnection),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => showMansouSourceEditor(
                        context,
                        source: widget.source,
                      ),
                child: Text(l10n.mansouEditServer),
              ),
              TextButton(
                onPressed: _busy ? null : _remove,
                child: Text(l10n.mansouRemoveServer),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
