import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_metadata.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

String metadataFieldLabel(
  AppLocalizations l10n,
  PublicationMetadataField field,
) => switch (field) {
  PublicationMetadataField.title => l10n.metadataTitle,
  PublicationMetadataField.authors => l10n.metadataAuthors,
  PublicationMetadataField.description => l10n.metadataDescription,
  PublicationMetadataField.publishedAt => l10n.published,
  PublicationMetadataField.tags => l10n.tags,
  PublicationMetadataField.publisher => l10n.metadataPublisher,
  PublicationMetadataField.language => l10n.metadataLanguage,
  PublicationMetadataField.identifier => l10n.metadataIdentifier,
  PublicationMetadataField.series => l10n.metadataSeries,
  PublicationMetadataField.seriesNumber => l10n.metadataSeriesNumber,
};

String publicationDateText(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
String _text(Object? value) => switch (value) {
  DateTime() => publicationDateText(value),
  List<String>() => value.join('\n'),
  null => '',
  _ => value.toString(),
};
DateTime? _parseDate(String input) {
  if (input.trim().isEmpty) return null;
  final value = input.trim();
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
    throw const FormatException('Invalid date');
  }
  final parsed = DateTime.tryParse(value);
  if (parsed == null || publicationDateText(parsed) != value) {
    throw const FormatException('Invalid date');
  }
  return parsed;
}

class PublicationMetadataEditor extends ConsumerStatefulWidget {
  const PublicationMetadataEditor({super.key, required this.publication});
  final Publication publication;
  @override
  ConsumerState<PublicationMetadataEditor> createState() =>
      _PublicationMetadataEditorState();
}

class _PublicationMetadataEditorState
    extends ConsumerState<PublicationMetadataEditor> {
  final _form = GlobalKey<FormState>();
  final _changed = <PublicationMetadataField>{};
  late final _source = widget.publication.withoutMetadataOverrides();
  late final _controllers = {
    for (final field in PublicationMetadataField.values)
      field: TextEditingController(
        text: _text(widget.publication.metadataValue(field)),
      ),
  };
  late int? _rating = widget.publication.rating;
  var _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final values = {...widget.publication.userMetadata.values};
    for (final field in _changed) {
      final text = _controllers[field]!.text.trim();
      if (text == _text(_source.metadataValue(field))) {
        values.remove(field);
        continue;
      }
      values[field] = switch (field) {
        PublicationMetadataField.publishedAt => _parseDate(text),
        PublicationMetadataField.authors ||
        PublicationMetadataField.tags => text.split('\n'),
        _ => text,
      };
    }
    final updated = PublicationMetadataOverrides(
      values: values,
      rating: _rating,
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(publicationMetadataRepositoryProvider)
          .save(
            publicationId: widget.publication.id,
            expected: widget.publication.userMetadata,
            updated: updated,
          );
      final publication = await ref
          .read(publicationRepositoryProvider)
          .findById(widget.publication.id);
      if (!mounted) return;
      if (publication == null) {
        setState(() {
          _saving = false;
          _error = AppLocalizations.of(context).metadataMissing;
        });
        return;
      }
      Navigator.of(context).pop(publication);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error is PublicationMetadataConflict
            ? AppLocalizations.of(context).metadataConflict
            : AppLocalizations.of(context).metadataSaveFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: !_saving,
      child: FbooksDialog(
        canClose: !_saving,
        title: Text(l10n.metadataEdit),
        content: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.metadataOverrideHint),
              const SizedBox(height: 16),
              Text(
                l10n.metadataRating,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Wrap(
                children: [
                  for (var value = 1; value <= 5; value++)
                    IconButton(
                      key: ValueKey('metadata-rating-$value'),
                      tooltip: '${l10n.metadataRating} $value / 5',
                      isSelected: (_rating ?? 0) >= value,
                      onPressed: _saving
                          ? null
                          : () => setState(() => _rating = value),
                      icon: const Icon(Icons.star_border),
                      selectedIcon: const Icon(Icons.star),
                    ),
                ],
              ),
              TextButton(
                onPressed: _saving || _rating == null
                    ? null
                    : () => setState(() => _rating = null),
                child: Text(l10n.metadataClearRating),
              ),
              for (final field in PublicationMetadataField.values)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: TextFormField(
                    key: ValueKey('metadata-${field.name}'),
                    controller: _controllers[field],
                    enabled: !_saving,
                    minLines: field == PublicationMetadataField.description
                        ? 3
                        : 1,
                    maxLines: field == PublicationMetadataField.description
                        ? 6
                        : (field == PublicationMetadataField.authors ||
                                  field == PublicationMetadataField.tags
                              ? 4
                              : 1),
                    onChanged: (_) => setState(() {
                      _changed.add(field);
                    }),
                    validator: (value) {
                      if (field == PublicationMetadataField.title &&
                          (value?.trim().isEmpty ?? true)) {
                        return l10n.metadataInvalidTitle;
                      }
                      if (field == PublicationMetadataField.publishedAt) {
                        try {
                          _parseDate(value ?? '');
                        } on FormatException {
                          return l10n.metadataInvalidDate;
                        }
                      }
                      return null;
                    },
                    decoration: InputDecoration(
                      labelText: metadataFieldLabel(l10n, field),
                      helperText:
                          field == PublicationMetadataField.authors ||
                              field == PublicationMetadataField.tags
                          ? l10n.metadataOnePerLine
                          : null,
                      hintText: field == PublicationMetadataField.publishedAt
                          ? l10n.metadataDateHint
                          : null,
                      suffixIcon: IconButton(
                        key: ValueKey('metadata-reset-${field.name}'),
                        tooltip: l10n.metadataFollowSource,
                        onPressed:
                            _saving ||
                                !(_changed.contains(field) ||
                                    widget.publication.userMetadata.values
                                        .containsKey(field))
                            ? null
                            : () => setState(() {
                                _controllers[field]!.text = _text(
                                  _source.metadataValue(field),
                                );
                                _changed.add(field);
                              }),
                        icon: const Icon(Icons.restart_alt),
                      ),
                    ),
                  ),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    _error!,
                    key: const Key('metadata-error'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const Key('metadata-save'),
            onPressed: _saving ? null : _save,
            child: Text(_saving ? l10n.loading : l10n.save),
          ),
        ],
      ),
    );
  }
}
