import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/features/library/presentation/publication_browser_controls.dart';
import 'package:fbooks/features/library/presentation/publication_list.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final example in [
    (hasProgress: false, progression: null, label: 'TXT'),
    (hasProgress: true, progression: null, label: 'Continue reading'),
    (hasProgress: true, progression: 0.42, label: '42%'),
    (hasProgress: true, progression: 1.0, label: '100%'),
  ]) {
    testWidgets('thumbnail progress displays ${example.label}', (tester) async {
      const publication = Publication(
        id: 'book',
        title: 'A book',
        source: LibrarySource(
          id: 'local',
          kind: LibrarySourceKind.local,
          name: 'Local',
        ),
        format: PublicationFormat.text,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            readingProgressProvider.overrideWith(
              (ref, id) async => example.hasProgress
                  ? ReadingProgress(
                      publicationId: id,
                      locator: const TextOffsetLocator(
                        chapterIndex: 2,
                        offset: 100,
                      ),
                      updatedAt: DateTime(2026),
                      progression: example.progression,
                    )
                  : null,
            ),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: CustomScrollView(
                slivers: [
                  PublicationSliver(
                    publications: const [publication],
                    viewMode: PublicationViewMode.cards,
                    selectionMode: false,
                    selectedPublicationIds: const {},
                    onSelectionChanged: (_) {},
                    onSelectionStarted: (_) {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final label = tester.widget<Text>(
        find.byKey(const Key('publication-card-progress-book')),
      );
      expect(label.data, example.label);
      expect(tester.takeException(), isNull);
    });
  }
}
