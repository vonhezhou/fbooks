import 'package:drift/native.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_metadata.dart';
import 'package:fbooks/features/library/presentation/publication_metadata_editor.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late LocalDatabase db;
  late DriftPublicationRepository books;
  const original = Publication(
    id: 'book',
    source: LibrarySource(
      id: 'local',
      kind: LibrarySourceKind.local,
      name: 'Local',
    ),
    title: 'Source title',
    authors: ['Source author'],
    format: PublicationFormat.text,
  );
  setUp(() async {
    db = LocalDatabase.forTesting(NativeDatabase.memory());
    books = DriftPublicationRepository(db);
    await books.save(original);
  });
  tearDown(() => db.close());
  Future<void> open(WidgetTester tester, {Publication? publication}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [localDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showDialog<Publication>(
                  context: context,
                  builder: (_) => PublicationMetadataEditor(
                    publication: publication ?? original,
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  Future<void> enter(WidgetTester tester, String key, String text) async {
    final field = find.byKey(ValueKey('metadata-$key'));
    await tester.ensureVisible(field);
    await tester.enterText(field, text);
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('metadata-save')));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'validates calendar date and saves rating and rich fields through actual repository',
    (tester) async {
      await open(tester);
      await tester.tap(find.byKey(const ValueKey('metadata-rating-4')));
      await enter(tester, 'title', 'My title');
      await enter(tester, 'authors', 'One\nTwo');
      await enter(tester, 'publisher', 'Publisher');
      await enter(tester, 'publishedAt', '2024-02-31');
      await save(tester);
      expect(find.text('Enter a valid date as YYYY-MM-DD.'), findsOneWidget);
      expect((await books.findById('book'))!.rating, isNull);
      await enter(tester, 'publishedAt', '2024-02-29');
      await save(tester);
      expect(find.byType(PublicationMetadataEditor), findsNothing);
      final result = (await books.findById('book'))!;
      expect(result.rating, 4);
      expect(result.title, 'My title');
      expect(result.authors, ['One', 'Two']);
      expect(result.publisher, 'Publisher');
      expect(result.publishedAt, DateTime(2024, 2, 29));
      expect(result.withoutMetadataOverrides().title, 'Source title');
    },
  );
  testWidgets('failure keeps draft for retry and cancellation discards edits', (
    tester,
  ) async {
    await open(tester);
    await enter(tester, 'title', 'Draft');
    await db.customStatement('PRAGMA query_only=ON');
    await save(tester);
    expect(find.byKey(const Key('metadata-error')), findsOneWidget);
    expect(find.text('Draft'), findsOneWidget);
    expect((await books.findById('book'))!.title, 'Source title');
    await db.customStatement('PRAGMA query_only=OFF');
    await save(tester);
    expect((await books.findById('book'))!.title, 'Draft');
    await open(tester, publication: (await books.findById('book'))!);
    await enter(tester, 'title', 'Cancelled');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect((await books.findById('book'))!.title, 'Draft');
  });
  testWidgets(
    'untouched fields follow concurrent source refresh and reset removes only selected override',
    (tester) async {
      final own = PublicationMetadataOverrides(
        values: {
          PublicationMetadataField.title: 'Pinned',
          PublicationMetadataField.publisher: 'Own publisher',
        },
        rating: 5,
      );
      final edited = Publication(
        id: 'book',
        source: original.source,
        title: 'Source title',
        format: original.format,
        userMetadata: own,
      );
      await books.delete('book');
      await books.save(edited);
      await open(tester, publication: edited);
      await tester.ensureVisible(
        find.byKey(const ValueKey('metadata-reset-title')),
      );
      await tester.tap(find.byKey(const ValueKey('metadata-reset-title')));
      await tester.pumpAndSettle();
      await books.save(
        Publication(
          id: 'book',
          source: original.source,
          title: 'Refreshed source',
          format: original.format,
        ),
      );
      await save(tester);
      final result = (await books.findById('book'))!;
      expect(result.title, 'Refreshed source');
      expect(result.publisher, 'Own publisher');
      expect(result.rating, 5);
      expect(
        result.userMetadata.values.containsKey(PublicationMetadataField.title),
        false,
      );
    },
  );
}
