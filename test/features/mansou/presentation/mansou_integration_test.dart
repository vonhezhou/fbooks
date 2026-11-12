import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/library/publication_cover_store.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/mansou/presentation/mansou_downloads_page.dart';
import 'package:fbooks/features/plugins/presentation/plugins_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/mansou_fakes.dart';
import '../../../support/opds_fakes.dart';

void main() {
  late FakeLibrarySourceRepository sources;
  late MemoryMansouTokens tokens;
  late MemoryMansouPublications publications;
  late MemoryMansouAssets assets;
  late FakeMansouClient client;
  setUp(() {
    sources = FakeLibrarySourceRepository();
    tokens = MemoryMansouTokens();
    publications = MemoryMansouPublications();
    assets = MemoryMansouAssets();
    client = FakeMansouClient()
      ..downloads = [
        const MansouDownload(
          id: 'novel',
          title: 'A completed novel',
          kind: MansouDownloadKind.novel,
        ),
      ];
  });
  tearDown(() => publications.close());

  Future<void> tap(WidgetTester tester, String text) async {
    final finder = find.ancestor(
      of: find.text(text),
      matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
    );
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> pumpPage(WidgetTester tester, double width) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 1000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          librarySourceRepositoryProvider.overrideWithValue(sources),
          mansouTokenRepositoryProvider.overrideWithValue(tokens),
          mansouClientProvider.overrideWithValue(client),
          publicationRepositoryProvider.overrideWithValue(publications),
          managedAssetStoreProvider.overrideWithValue(assets),
          publicationFormatInspectorProvider.overrideWithValue(
            FakeMansouInspector(),
          ),
          publicationCoverStoreProvider.overrideWithValue(
            PublicationCoverStore(assets),
          ),
        ],
        child: MaterialApp(
          theme: buildFbooksTheme(Brightness.light),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: PluginsPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Add Mansou server'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
  }

  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets(
      'configures, authenticates, browses and imports at width $width',
      (tester) async {
        await pumpPage(tester, width);
        await tap(tester, 'Add Mansou server');
        final fields = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        );
        await tester.enterText(fields.first, 'https://server.example/api/v1');
        await tester.enterText(fields.at(1), 'private-token');
        await tap(tester, 'Save');
        final source = sources.items.single;
        expect(tokens.values[source.id], 'private-token');
        await tester.ensureVisible(find.byKey(ValueKey(source.id)));
        await tester.pumpAndSettle();
        await tap(tester, 'Test connection');
        expect(client.lastToken, 'private-token');
        expect(find.text('Connection succeeded'), findsOneWidget);
        await tap(tester, 'Completed downloads');
        expect(find.byType(MansouDownloadsPage), findsOneWidget);
        expect(find.text('A completed novel'), findsOneWidget);
        await tap(tester, 'Import TXT');
        expect(publications.items.single.source.kind, LibrarySourceKind.mansou);
        // StreamIterator.cancel 的收尾 Future 需要真实异步区完成。
        await tester.runAsync(() async {
          await Future<void>.delayed(Duration.zero);
        });
        await tester.pumpAndSettle();
        expect(find.text('View imported book'), findsOneWidget);
        expect(assets.files, hasLength(1));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'authentication failure is actionable and retry loads downloads',
    (tester) async {
      sources.items.add(
        LibrarySource(
          id: 'server',
          kind: LibrarySourceKind.mansou,
          name: 'Server',
          endpoint: Uri.parse('https://server.example/'),
        ),
      );
      client.error = const MansouRequestException(401);
      await pumpPage(tester, 800);
      await tap(tester, 'Completed downloads');
      expect(
        find.text('Authentication failed. Check the API Token and its expiry.'),
        findsOneWidget,
      );
      client.error = null;
      await tap(tester, 'Retry');
      expect(find.text('A completed novel'), findsOneWidget);
    },
  );

  testWidgets('credential read failure protects token while editing', (
    tester,
  ) async {
    sources.items.add(
      LibrarySource(
        id: 'server',
        kind: LibrarySourceKind.mansou,
        name: 'Server',
        endpoint: Uri.parse('https://server.example/'),
      ),
    );
    tokens.values['server'] = 'private-token';
    tokens.failLoad = true;
    await pumpPage(tester, 800);
    await tap(tester, 'Edit server');
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'))
          .onPressed,
      isNull,
    );
    tokens.failLoad = false;
    await tap(tester, 'Retry');
    await tap(tester, 'Save');
    expect(tokens.values['server'], 'private-token');
  });
}
