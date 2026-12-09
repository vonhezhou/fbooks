import 'package:fbooks/application/audio/audio_import_plan.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/features/audio/presentation/audio_import_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/source_visual_capture.dart';

void main() {
  setUpAll(loadSourcePreviewFonts);
  for (final size in [
    const Size(390, 844),
    const Size(800, 1000),
    const Size(1280, 820),
  ]) {
    testWidgets(
      'grouping preview confirms name, numeric order and destination at $size',
      (tester) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        AudioImportPlan? result;
        await tester.pumpWidget(
          RepaintBoundary(
            key: const Key('preview'),
            child: MaterialApp(
              theme: sourcePreviewTheme(ThemeData()),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () async {
                      result = await showDialog<AudioImportPlan>(
                        context: context,
                        builder: (_) => AudioImportDialog(
                          candidates: [
                            for (final number in [10, 2, 1])
                              LocalPublicationCandidate(
                                fileName: 'Book $number.mp3',
                                location: Uri.file('/book$number.mp3'),
                              ),
                          ],
                          books: const [
                            Publication(
                              id: 'target',
                              source: LibrarySource(
                                id: 'local',
                                kind: LibrarySourceKind.local,
                                name: 'Local',
                              ),
                              title: 'Existing book',
                              authors: ['Author'],
                              format: PublicationFormat.audio,
                            ),
                          ],
                        ),
                      );
                    },
                    child: const Text('Import files'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Import files'));
        await tester.pumpAndSettle();
        expect(
          tester.getTopLeft(find.text('Book 1.mp3')).dy,
          lessThan(tester.getTopLeft(find.text('Book 2.mp3')).dy),
        );
        await tester.enterText(find.byType(TextField), 'One complete book');
        await tester.ensureVisible(find.byTooltip('Move down').first);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Move down').first);
        await tester.pumpAndSettle();
        await captureSourcePreview(
          tester,
          const Key('preview'),
          '/tmp/fbooks-audio-import-${size.width}.png',
        );
        final confirm = find.widgetWithText(FilledButton, 'Import');
        await tester.ensureVisible(confirm);
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(result!.mode, AudioBatchMode.newBook);
        expect(result!.title, 'One complete book');
        expect(result!.candidates.map((c) => c.fileName), [
          'Book 2.mp3',
          'Book 1.mp3',
          'Book 10.mp3',
        ]);

        await tester.tap(find.text('Import files'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(DropdownButton<AudioBatchMode>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add to an existing audiobook').last);
        await tester.pumpAndSettle();
        expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
        await tester.tap(find.byType(DropdownButton<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Existing book · Author · Local').last);
        await tester.pumpAndSettle();
        await tester.ensureVisible(confirm);
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(result!.mode, AudioBatchMode.existingBook);
        expect(result!.targetId, 'target');
        expect(tester.takeException(), isNull);
      },
    );
  }
}
