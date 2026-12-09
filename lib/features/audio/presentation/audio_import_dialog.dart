import 'package:fbooks/application/audio/audio_import_plan.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as path;

class AudioImportDialog extends StatefulWidget {
  const AudioImportDialog({
    super.key,
    required this.candidates,
    required this.books,
  });
  final List<LocalPublicationCandidate> candidates;
  final List<Publication> books;
  @override
  State<AudioImportDialog> createState() => _AudioImportDialogState();
}

class _AudioImportDialogState extends State<AudioImportDialog> {
  late final _files = [...widget.candidates]
    ..sort((a, b) => compareAudioFileNames(a.fileName, b.fileName));
  late final _title = TextEditingController(
    text: path.basenameWithoutExtension(_files.first.fileName),
  );
  AudioBatchMode _mode = AudioBatchMode.newBook;
  String? _target;
  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FbooksDialog(
      title: Text(l10n.audioImportOrganization),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.audioImportOrganizationHint),
          const SizedBox(height: 12),
          DropdownButton<AudioBatchMode>(
            isExpanded: true,
            value: _mode,
            onChanged: (value) {
              if (value != null) setState(() => _mode = value);
            },
            items: [
              DropdownMenuItem(
                value: AudioBatchMode.newBook,
                child: Text(l10n.audioImportAsBook),
              ),
              DropdownMenuItem(
                value: AudioBatchMode.existingBook,
                child: Text(l10n.audioImportToBook),
              ),
              DropdownMenuItem(
                value: AudioBatchMode.separate,
                child: Text(l10n.audioImportSeparately),
              ),
            ],
          ),
          if (_mode == AudioBatchMode.newBook)
            TextField(
              controller: _title,
              decoration: InputDecoration(labelText: l10n.metadataTitle),
              onChanged: (_) => setState(() {}),
            ),
          if (_mode == AudioBatchMode.existingBook)
            DropdownButton<String>(
              isExpanded: true,
              value: _target,
              hint: Text(l10n.audioChooseTargetBook),
              onChanged: (value) => setState(() => _target = value),
              items: [
                for (final book in widget.books)
                  DropdownMenuItem(
                    value: book.id,
                    child: Text(
                      [
                        book.title,
                        ...book.authors,
                        book.source.name,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 12),
          Text(l10n.audioImportOrderHint),
          Text(l10n.audioTracksCount(_files.length)),
          SizedBox(
            height: 220,
            child: ListView.builder(
              itemCount: _files.length,
              itemBuilder: (context, index) => ListTile(
                key: ValueKey(_files[index].location),
                leading: Text('${index + 1}'),
                title: Text(
                  _files[index].fileName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: _mode == AudioBatchMode.separate
                    ? null
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: l10n.audioMoveUp,
                            icon: const Icon(Icons.arrow_upward),
                            onPressed: index == 0
                                ? null
                                : () => setState(() {
                                    final item = _files.removeAt(index);
                                    _files.insert(index - 1, item);
                                  }),
                          ),
                          IconButton(
                            tooltip: l10n.audioMoveDown,
                            icon: const Icon(Icons.arrow_downward),
                            onPressed: index == _files.length - 1
                                ? null
                                : () => setState(() {
                                    final item = _files.removeAt(index);
                                    _files.insert(index + 1, item);
                                  }),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed:
              (_mode == AudioBatchMode.newBook && _title.text.trim().isEmpty ||
                  _mode == AudioBatchMode.existingBook && _target == null)
              ? null
              : () => Navigator.pop(
                  context,
                  AudioImportPlan(
                    mode: _mode,
                    candidates: List.unmodifiable(_files),
                    title: _title.text.trim(),
                    targetId: _target,
                  ),
                ),
          child: Text(l10n.audioConfirmImport),
        ),
      ],
    );
  }
}
