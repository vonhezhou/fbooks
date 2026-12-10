import 'package:fbooks/app/providers.dart';
import 'package:fbooks/features/library/presentation/publication_versions_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/publication_version_fixture.dart';

void main() {
  for (final size in [
    const Size(360, 800),
    const Size(800, 1000),
    const Size(1280, 900),
  ]) {
    testWidgets(
      'version switching and explicit cleanup preserve original notes at $size',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final fixture = PublicationVersionFixture();
        await fixture.seed();
        addTearDown(fixture.database.close);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              localDatabaseProvider.overrideWithValue(fixture.database),
              publicationRepositoryProvider.overrideWithValue(
                fixture.publications,
              ),
              publicationVersionRepositoryProvider.overrideWithValue(
                fixture.repository,
              ),
              publicationVersionsProvider.overrideWithValue(fixture.service),
              localPublicationPickerProvider.overrideWithValue(
                CancelVersionPicker(),
              ),
            ],
            child: MaterialApp(
              locale: const Locale('en'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: PublicationVersionsPage(publication: fixture.publication),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Version 1'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('Version 2'), 200);
        expect(find.text('Version 2'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.byKey(const Key('publication-add-version')),
          -200,
        );
        expect(find.text('Current reading version'), findsOneWidget);
        await tester.tap(find.byKey(const Key('publication-add-version')));
        await tester.pumpAndSettle();
        expect(await fixture.repository.list('book'), hasLength(2));

        await tester.ensureVisible(find.text('Switch to this version'));
        await tester.tap(find.text('Switch to this version'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(FilledButton, 'Switch to this version'),
        );
        await tester.pumpAndSettle();
        expect((await fixture.repository.head('book'))!.versionId, 'old');
        await tester.ensureVisible(
          find.byKey(const Key('publication-finish-update')),
        );
        await tester.tap(find.byKey(const Key('publication-finish-update')));
        await tester.pumpAndSettle();
        expect(find.textContaining('cannot be undone'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(fixture.files.removed, isEmpty);
        await tester.tap(find.byKey(const Key('publication-finish-update')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(FilledButton, 'Clear old originals'),
        );
        await tester.pumpAndSettle();
        expect(fixture.files.removed, [
          Uri.parse('file:///owned/new/source.txt'),
        ]);
        expect(
          (await fixture.repository.list('book'))
              .singleWhere((v) => v.id == 'new')
              .location,
          isNull,
        );
        expect(
          (await fixture.annotations.list('book')).single.quote,
          'Original quote',
        );
        expect(find.text('Original not retained'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  }
}
