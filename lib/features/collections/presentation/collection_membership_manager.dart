import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/features/collections/presentation/collection_label.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/collection/book_collection.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

Future<void> showCollectionMembershipManager(
  BuildContext context,
  WidgetRef ref,
  Set<PublicationId> publicationIds,
) async {
  await showDialog<void>(
    context: context,
    builder: (context) =>
        _CollectionMembershipManager(publicationIds: publicationIds),
  );
}

class _CollectionMembershipManager extends ConsumerWidget {
  const _CollectionMembershipManager({required this.publicationIds});
  final Set<PublicationId> publicationIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final custom =
        ref.watch(bookCollectionsProvider).asData?.value ??
        const <BookCollection>[];
    final collections = [...SystemBookCollections.all, ...custom];
    final repository = ref.read(bookCollectionRepositoryProvider);
    return FbooksDialog(
      title: Text(AppLocalizations.of(context).manageCollections),
      content: SizedBox(
        width: 440,
        height: 420,
        child: ListView(
          children: [
            for (final collection in collections)
              _MembershipTile(
                collection: collection,
                publicationIds: publicationIds,
                onDelete: collection.kind == BookCollectionKind.custom
                    ? () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (context) => FbooksDialog(
                            destructive: true,
                            title: Text(
                              AppLocalizations.of(context)
                                  .deleteCollectionTitle,
                            ),
                            content: Text(
                              AppLocalizations.of(context)
                                  .deleteCollectionDescription(collection.name),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: Text(
                                  AppLocalizations.of(context).cancel,
                                ),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(context, true),
                                child: Text(
                                  AppLocalizations.of(context).delete,
                                ),
                              ),
                            ],
                          ),
                        );
                        if (confirmed == true) {
                          await repository.delete(collection.id);
                        }
                      }
                    : null,
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) =>
                _NewCollectionDialog(publicationIds: Set.of(publicationIds)),
          ),
          child: Text(AppLocalizations.of(context).newCollection),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: Text(AppLocalizations.of(context).done),
        ),
      ],
    );
  }
}

class _NewCollectionDialog extends ConsumerStatefulWidget {
  const _NewCollectionDialog({required this.publicationIds});

  final Set<PublicationId> publicationIds;

  @override
  ConsumerState<_NewCollectionDialog> createState() =>
      _NewCollectionDialogState();
}

class _NewCollectionDialogState extends ConsumerState<_NewCollectionDialog> {
  final _controller = TextEditingController();
  final _id = const Uuid().v4();
  var _saving = false;
  var _failed = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final name = _controller.text.trim();
    if (_saving || name.isEmpty) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      final now = DateTime.now();
      await ref
          .read(bookCollectionRepositoryProvider)
          .createWithPublications(
            BookCollection(
              id: _id,
              name: name,
              kind: BookCollectionKind.custom,
              createdAt: now,
              updatedAt: now,
            ),
            widget.publicationIds,
          );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: !_saving,
      child: FbooksDialog(
        canClose: !_saving,
        title: Text(l10n.newCollection),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _controller,
              autofocus: true,
              enabled: !_saving,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: l10n.name),
            ),
            if (_failed)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  l10n.collectionMembershipSaveFailed,
                  key: const Key('new-collection-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: _saving || _controller.text.trim().isEmpty
                ? null
                : _create,
            child: Text(l10n.create),
          ),
        ],
      ),
    );
  }
}

class _MembershipTile extends ConsumerStatefulWidget {
  const _MembershipTile({
    required this.collection,
    required this.publicationIds,
    this.onDelete,
  });
  final BookCollection collection;
  final Set<PublicationId> publicationIds;
  final Future<void> Function()? onDelete;
  @override
  ConsumerState<_MembershipTile> createState() => _MembershipTileState();
}

class _MembershipTileState extends ConsumerState<_MembershipTile> {
  bool? _value;
  bool _busy = true;
  bool _loaded = false;
  bool _failed = false;
  bool? _pendingTarget;
  bool _deleteFailed = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final ids = await ref
          .read(bookCollectionRepositoryProvider)
          .listPublicationIds(widget.collection.id);
      if (mounted) {
        setState(() {
          _value = widget.publicationIds.every(ids.contains)
              ? true
              : widget.publicationIds.any(ids.contains)
              ? null
              : false;
          _loaded = true;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _change(bool? selected) async {
    if (_busy || !_loaded) return;
    final target = selected ?? false;
    setState(() {
      _busy = true;
      _failed = false;
      _pendingTarget = target;
      _deleteFailed = false;
    });
    try {
      await ref
          .read(bookCollectionRepositoryProvider)
          .setPublications(
            widget.collection.id,
            Set.of(widget.publicationIds),
            included: target,
          );
      if (mounted) {
        setState(() {
          _value = target;
          _pendingTarget = null;
        });
      }
    } catch (_) {
      // 事务失败保留原勾选状态，重试使用相同的目标，不再次循环切换三态值。
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
      _deleteFailed = false;
      _pendingTarget = null;
    });
    try {
      await widget.onDelete!();
    } catch (_) {
      if (mounted) {
        setState(() {
          _failed = true;
          _deleteFailed = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return CheckboxListTile(
      key: ValueKey('collection-membership-${widget.collection.id}'),
      controlAffinity: ListTileControlAffinity.leading,
      tristate: true,
      value: _value,
      title: Text(collectionLabel(context, widget.collection)),
      subtitle: !_failed
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _loaded
                      ? l10n.collectionMembershipSaveFailed
                      : l10n.collectionMembershipLoadFailed,
                ),
                TextButton(
                  key: ValueKey(
                    'collection-membership-retry-${widget.collection.id}',
                  ),
                  onPressed: _busy
                      ? null
                      : () {
                          final target = _pendingTarget;
                          if (_deleteFailed) {
                            _delete();
                          } else if (target == null) {
                            _load();
                          } else {
                            _change(target);
                          }
                        },
                  child: Text(l10n.retry),
                ),
              ],
            ),
      secondary: _busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : widget.onDelete == null
          ? const Icon(Icons.lock_outline)
          : IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
      onChanged: _busy || !_loaded ? null : _change,
    );
  }
}
