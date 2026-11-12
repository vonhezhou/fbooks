import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/reader/presentation/annotation_colors.dart';
import 'package:fbooks/features/reader/presentation/reader_settings_surface.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<bool?> editReadingAnnotation(
  BuildContext context,
  ReadingAnnotation annotation,
  ReadingAnnotationRepository repository,
) => showDialog<bool>(
  context: context,
  builder: (context) =>
      AnnotationEditorDialog(annotation: annotation, repository: repository),
);

Future<void> showReaderAnnotations(
  BuildContext context, {
  required PublicationId publicationId,
  required ValueChanged<ReadingLocator> onSelected,
}) => showReaderPanel(
  context,
  panel: ReaderPanel.contents,
  desktopKey: const Key('reader-annotations-desktop'),
  child: ReaderAnnotationsPanel(
    publicationId: publicationId,
    onSelected: onSelected,
  ),
);

class ReaderAnnotationsButton extends StatelessWidget {
  const ReaderAnnotationsButton({
    super.key,
    required this.publicationId,
    required this.onSelected,
  });
  final PublicationId publicationId;
  final ValueChanged<ReadingLocator> onSelected;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: AppLocalizations.of(context).annotations,
    icon: const Icon(Icons.edit_note),
    onPressed: () => showReaderAnnotations(
      context,
      publicationId: publicationId,
      onSelected: onSelected,
    ),
  );
}

class ReaderAnnotationsPanel extends ConsumerStatefulWidget {
  const ReaderAnnotationsPanel({
    super.key,
    required this.publicationId,
    required this.onSelected,
  });
  final PublicationId publicationId;
  final ValueChanged<ReadingLocator> onSelected;
  @override
  ConsumerState<ReaderAnnotationsPanel> createState() =>
      _ReaderAnnotationsPanelState();
}

class _ReaderAnnotationsPanelState
    extends ConsumerState<ReaderAnnotationsPanel> {
  bool _deleting = false;

  Future<void> _edit(ReadingAnnotation annotation) async {
    final saved = await editReadingAnnotation(
      context,
      annotation,
      ref.read(readingAnnotationRepositoryProvider),
    );
    if (saved == true && mounted) {
      ref.invalidate(readingAnnotationsProvider(widget.publicationId));
    }
  }

  Future<void> _delete(ReadingAnnotation annotation) async {
    setState(() => _deleting = true);
    try {
      await ref
          .read(readingAnnotationRepositoryProvider)
          .delete(widget.publicationId, annotation.id);
      if (mounted) {
        ref.invalidate(readingAnnotationsProvider(widget.publicationId));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).annotationWriteFailed),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(readingAnnotationsProvider(widget.publicationId));
    final l10n = AppLocalizations.of(context);
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.annotations,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: l10n.close,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Expanded(
            child: items.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: TextButton(
                  onPressed: () => ref.invalidate(
                    readingAnnotationsProvider(widget.publicationId),
                  ),
                  child: Text(l10n.annotationsLoadFailed),
                ),
              ),
              data: (annotations) => annotations.isEmpty
                  ? Center(child: Text(l10n.noAnnotations))
                  : ListView.builder(
                      itemCount: annotations.length,
                      itemBuilder: (context, index) {
                        final annotation = annotations[index];
                        return ListTile(
                          key: ValueKey(annotation.id),
                          leading: Icon(
                            Icons.format_quote,
                            color: annotationColor(annotation.color),
                          ),
                          title: Text(
                            annotation.quote,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: annotation.note.isEmpty
                              ? null
                              : Text(
                                  annotation.note,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                          onTap: _deleting
                              ? null
                              : () {
                                  Navigator.of(context).pop();
                                  widget.onSelected(annotation.locator);
                                },
                          trailing: PopupMenuButton<String>(
                            enabled: !_deleting,
                            tooltip: l10n.edit,
                            onSelected: (value) {
                              if (value == 'edit') {
                                _edit(annotation);
                              } else {
                                _delete(annotation);
                              }
                            },
                            itemBuilder: (context) => [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text(l10n.edit),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text(l10n.delete),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class AnnotationEditorDialog extends StatefulWidget {
  const AnnotationEditorDialog({
    super.key,
    required this.annotation,
    required this.repository,
  });
  final ReadingAnnotation annotation;
  final ReadingAnnotationRepository repository;
  @override
  State<AnnotationEditorDialog> createState() => _AnnotationEditorDialogState();
}

class _AnnotationEditorDialogState extends State<AnnotationEditorDialog> {
  late final _note = TextEditingController(text: widget.annotation.note);
  late AnnotationColor _color = widget.annotation.color;
  bool _saving = false;
  bool _failed = false;

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await widget.repository.save(
        widget.annotation.edit(
          color: _color,
          note: _note.text,
          updatedAt: DateTime.now(),
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(l10n.annotationNote),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.annotation.quote,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final color in AnnotationColor.values)
                      IconButton(
                        key: ValueKey('annotation-color-${color.name}'),
                        tooltip: switch (color) {
                          AnnotationColor.yellow => l10n.highlightYellow,
                          AnnotationColor.green => l10n.highlightGreen,
                          AnnotationColor.blue => l10n.highlightBlue,
                          AnnotationColor.pink => l10n.highlightPink,
                        },
                        onPressed: _saving
                            ? null
                            : () => setState(() => _color = color),
                        icon: Icon(
                          _color == color ? Icons.check_circle : Icons.circle,
                          color: annotationColor(color),
                        ),
                      ),
                  ],
                ),
                TextField(
                  key: const Key('annotation-note'),
                  controller: _note,
                  enabled: !_saving,
                  minLines: 3,
                  maxLines: 6,
                  decoration: InputDecoration(hintText: l10n.annotationNote),
                ),
                if (_failed) Text(l10n.annotationWriteFailed),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(onPressed: _saving ? null : _save, child: Text(l10n.save)),
        ],
      ),
    );
  }
}
