import 'package:drift/native.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/theme.dart';
import 'package:fbooks/data/persistence/drift_book_collection_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/collection/book_collection.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/features/collections/presentation/collection_membership_manager.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/source_visual_capture.dart';

Future<void> flush(WidgetTester tester, bool Function() ready) async {
  for (var i = 0; i < 50; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    if (ready()) return;
  }
  fail('Collection state did not settle');
}

void main() {
  setUpAll(loadSourcePreviewFonts);
  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets(
      'new collection rolls back second member failure and keeps draft for retry width $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final database = LocalDatabase.forTesting(NativeDatabase.memory());
        final repository = DriftBookCollectionRepository(database);
        final container = ProviderContainer(
          overrides: [localDatabaseProvider.overrideWithValue(database)],
        );
        addTearDown(() async {
          container.dispose();
          await database.close();
        });
        await tester.runAsync(() async {
          for (final id in ['first', 'second']) {
            await DriftPublicationRepository(database).save(
              Publication(
                id: id,
                source: const LibrarySource(
                  id: 'local',
                  kind: LibrarySourceKind.local,
                  name: 'Library',
                ),
                title: id,
                format: PublicationFormat.text,
              ),
            );
          }
          await database.customStatement(
            "CREATE TRIGGER fail_new_second BEFORE INSERT ON stored_collection_publications WHEN NEW.publication_id = 'second' BEGIN SELECT RAISE(ABORT, 'second member failure'); END",
          );
        });
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: sourcePreviewTheme(buildFbooksTheme(Brightness.light)),
              builder: (context, child) => RepaintBoundary(
                key: const Key('new-collection-preview'),
                child: child!,
              ),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: Consumer(
                  builder: (context, ref, _) => TextButton(
                    onPressed: () => showCollectionMembershipManager(
                      context,
                      ref,
                      {'first', 'second'},
                    ),
                    child: const Text('Manage'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Manage'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('New collection'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Keep draft');
        await tester.pump();
        expect(
          tester
              .widget<FilledButton>(find.widgetWithText(FilledButton, 'Create'))
              .onPressed,
          isNotNull,
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Create'));
        await flush(
          tester,
          () => find
              .byKey(const Key('new-collection-error'))
              .evaluate()
              .isNotEmpty,
        );
        expect(await tester.runAsync(repository.listCollections), isEmpty);
        expect(find.text('Keep draft'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpAndSettle();
        await captureSourcePreview(
          tester,
          const Key('new-collection-preview'),
          '/private/tmp/fbooks-new-collection-${width.toInt()}-20261127.png',
        );
        await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
        await tester.pumpAndSettle();
        expect(await tester.runAsync(repository.listCollections), isEmpty);
        await tester.tap(find.text('New collection'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          isEmpty,
        );
        await tester.enterText(find.byType(TextField), 'Keep draft');
        await tester.pump();
        await tester.tap(find.widgetWithText(FilledButton, 'Create'));
        await flush(
          tester,
          () => find
              .byKey(const Key('new-collection-error'))
              .evaluate()
              .isNotEmpty,
        );
        await tester.runAsync(
          () => database.customStatement('DROP TRIGGER fail_new_second'),
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Create'));
        await flush(
          tester,
          () => find.widgetWithText(FilledButton, 'Create').evaluate().isEmpty,
        );
        final created = (await tester.runAsync(repository.listCollections))!
            .single;
        expect(created.name, 'Keep draft');
        expect(
          await tester.runAsync(
            () => repository.listPublicationIds(created.id),
          ),
          unorderedEquals(['first', 'second']),
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'custom delete failure keeps members and retry requests confirmation again',
    (tester) async {
      final database = LocalDatabase.forTesting(NativeDatabase.memory());
      final repository = DriftBookCollectionRepository(database);
      final container = ProviderContainer(
        overrides: [localDatabaseProvider.overrideWithValue(database)],
      );
      addTearDown(() async {
        container.dispose();
        await database.close();
      });
      await tester.runAsync(() async {
        await DriftPublicationRepository(database).save(
          const Publication(
            id: 'first',
            source: LibrarySource(
              id: 'local',
              kind: LibrarySourceKind.local,
              name: 'Library',
            ),
            title: 'First',
            format: PublicationFormat.text,
          ),
        );
        await repository.save(
          BookCollection(
            id: 'custom',
            name: 'Custom',
            kind: BookCollectionKind.custom,
            createdAt: DateTime(2026),
            updatedAt: DateTime(2026),
          ),
        );
        await repository.addPublication('custom', 'first');
        await database.customStatement(
          "CREATE TRIGGER fail_custom_delete BEFORE DELETE ON stored_book_collections BEGIN SELECT RAISE(ABORT, 'delete failure'); END",
        );
      });
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => TextButton(
                  onPressed: () =>
                      showCollectionMembershipManager(context, ref, {'first'}),
                  child: const Text('Manage'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Manage'));
      const membership = ValueKey('collection-membership-custom');
      const retry = ValueKey('collection-membership-retry-custom');
      await flush(
        tester,
        () =>
            find.byKey(membership).evaluate().isNotEmpty &&
            tester.widget<CheckboxListTile>(find.byKey(membership)).onChanged !=
                null,
      );
      final delete = find.descendant(
        of: find.byKey(membership),
        matching: find.byType(IconButton),
      );
      await tester.tap(delete);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await flush(tester, () => find.byKey(retry).evaluate().isNotEmpty);
      expect(
        await tester.runAsync(() => repository.listPublicationIds('custom')),
        ['first'],
      );
      expect(
        tester.widget<CheckboxListTile>(find.byKey(membership)).value,
        isTrue,
      );
      await tester.ensureVisible(find.byKey(retry));
      await tester.tap(find.byKey(retry));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.widgetWithText(FilledButton, 'Delete'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await flush(
        tester,
        () =>
            tester.widget<CheckboxListTile>(find.byKey(membership)).onChanged !=
            null,
      );
      expect(
        await tester.runAsync(() => repository.findById('custom')),
        isNotNull,
      );
      await tester.runAsync(
        () => database.customStatement('DROP TRIGGER fail_custom_delete'),
      );
      await tester.ensureVisible(delete);
      await tester.tap(delete);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await flush(tester, () => find.byKey(membership).evaluate().isEmpty);
      expect(
        await tester.runAsync(() => repository.listPublicationIds('custom')),
        isEmpty,
      );
      expect(
        await tester.runAsync(
          () => DriftPublicationRepository(database).findById('first'),
        ),
        isNotNull,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets(
      'membership load failure, atomic write failure and retry fit width $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final database = LocalDatabase.forTesting(NativeDatabase.memory());
        final repository = DriftBookCollectionRepository(database);
        final container = ProviderContainer(
          overrides: [localDatabaseProvider.overrideWithValue(database)],
        );
        addTearDown(() async {
          container.dispose();
          await database.close();
        });
        await tester.runAsync(() async {
          for (final id in ['first', 'second']) {
            await DriftPublicationRepository(database).save(
              Publication(
                id: id,
                source: const LibrarySource(
                  id: 'local',
                  kind: LibrarySourceKind.local,
                  name: 'Library',
                ),
                title: id,
                format: PublicationFormat.text,
              ),
            );
          }
          await database.customStatement(
            'ALTER TABLE stored_collection_publications RENAME TO unavailable_membership',
          );
        });
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: ThemeData(
                brightness: width == 390 ? Brightness.dark : Brightness.light,
              ),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: Consumer(
                  builder: (context, ref, _) => TextButton(
                    onPressed: () => showCollectionMembershipManager(
                      context,
                      ref,
                      {'first', 'second'},
                    ),
                    child: const Text('Manage'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Manage'));
        const membership = ValueKey(
          'collection-membership-${SystemBookCollections.readLater}',
        );
        const retry = ValueKey(
          'collection-membership-retry-${SystemBookCollections.readLater}',
        );
        await flush(tester, () => find.byKey(retry).evaluate().isNotEmpty);
        expect(
          tester.widget<CheckboxListTile>(find.byKey(membership)).onChanged,
          isNull,
        );
        expect(
          find.text(
            'Collection membership could not be loaded. Retry before changing it.',
          ),
          findsNWidgets(3),
        );
        await tester.runAsync(
          () => database.customStatement(
            'ALTER TABLE unavailable_membership RENAME TO stored_collection_publications',
          ),
        );
        await tester.tap(find.byKey(retry));
        await flush(
          tester,
          () =>
              tester
                  .widget<CheckboxListTile>(find.byKey(membership))
                  .onChanged !=
              null,
        );
        await tester.runAsync(
          () => database.customStatement(
            "CREATE TRIGGER fail_membership BEFORE INSERT ON stored_collection_publications WHEN NEW.publication_id = 'second' BEGIN SELECT RAISE(ABORT, 'membership failure'); END",
          ),
        );
        await tester.tap(find.byKey(membership));
        await flush(
          tester,
          () => find
              .text(
                'Unable to update this collection. No changes were saved. Retry.',
              )
              .evaluate()
              .isNotEmpty,
        );
        expect(
          tester.widget<CheckboxListTile>(find.byKey(membership)).value,
          isFalse,
        );
        expect(
          await tester.runAsync(
            () =>
                repository.listPublicationIds(SystemBookCollections.readLater),
          ),
          isEmpty,
        );
        await tester.runAsync(
          () => database.customStatement('DROP TRIGGER fail_membership'),
        );
        await tester.tap(find.byKey(retry));
        await flush(
          tester,
          () =>
              tester.widget<CheckboxListTile>(find.byKey(membership)).value ==
              true,
        );
        expect(
          await tester.runAsync(
            () =>
                repository.listPublicationIds(SystemBookCollections.readLater),
          ),
          unorderedEquals(['first', 'second']),
        );
        await tester.tap(find.byKey(membership));
        await flush(
          tester,
          () =>
              tester.widget<CheckboxListTile>(find.byKey(membership)).value ==
                  false &&
              tester
                      .widget<CheckboxListTile>(find.byKey(membership))
                      .onChanged !=
                  null,
        );
        // 三态回调的 null 表示取消整批成员关系，落盘后应明确显示 false。
        expect(
          await tester.runAsync(
            () =>
                repository.listPublicationIds(SystemBookCollections.readLater),
          ),
          isEmpty,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
