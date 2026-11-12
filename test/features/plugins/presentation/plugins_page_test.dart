import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/opds/opds_catalog.dart';
import 'package:fbooks/application/opds/opds_catalog_client.dart';
import 'package:fbooks/application/opds/opds_credentials.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/features/opds/presentation/opds_catalog_page.dart';
import 'package:fbooks/features/plugins/presentation/plugins_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/opds_fakes.dart';

void main() {
  late FakeLibrarySourceRepository sources;
  late FakeOpdsCredentialsRepository credentials;
  late FakePublicationRepository publications;
  late _Client client;
  final source = LibrarySource(
    id: 'opds:https://books.example/opds',
    kind: LibrarySourceKind.opds,
    name: 'books.example',
    endpoint: Uri.parse('https://books.example/opds'),
  );
  const originalCredentials = OpdsCredentials(
    username: 'reader',
    password: 'old',
  );

  setUp(() {
    sources = FakeLibrarySourceRepository();
    credentials = FakeOpdsCredentialsRepository();
    publications = FakePublicationRepository();
    client = _Client();
  });

  Future<void> pumpPage(
    WidgetTester tester, {
    double width = 1280,
    VoidCallback? onImport,
    VoidCallback? onShowLocalLibrary,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 1000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          librarySourceRepositoryProvider.overrideWithValue(sources),
          opdsCredentialsRepositoryProvider.overrideWithValue(credentials),
          publicationRepositoryProvider.overrideWithValue(publications),
          opdsCatalogClientProvider.overrideWithValue(client),
        ],
        child: MaterialApp(
          theme: buildFbooksTheme(Brightness.light),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: PluginsPage(
              onImport: onImport,
              onShowLocalLibrary: onShowLocalLibrary,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    final finder = find.ancestor(
      of: find.text(text),
      matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
    );
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openEditor(WidgetTester tester) =>
      tap(tester, 'Connect OPDS catalog');

  testWidgets('local actions use callbacks and count only local books', (
    tester,
  ) async {
    publications.items.addAll([
      const Publication(
        id: 'local',
        source: LibrarySource(
          id: 'local',
          kind: LibrarySourceKind.local,
          name: 'Local',
        ),
        title: 'Local book',
        format: PublicationFormat.text,
      ),
      Publication(
        id: 'remote',
        source: source,
        title: 'Remote book',
        format: PublicationFormat.epub,
      ),
    ]);
    var imports = 0;
    var views = 0;
    await pumpPage(
      tester,
      onImport: () => imports++,
      onShowLocalLibrary: () => views++,
    );
    expect(find.text('1 book in your local library'), findsOneWidget);
    await tap(tester, 'Add books');
    await tap(tester, 'View local books');
    expect(imports, 1);
    expect(views, 1);
  });

  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets('adds, edits, browses and removes a catalog at width $width', (
      tester,
    ) async {
      await pumpPage(tester, width: width);
      await openEditor(tester);
      final fields = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.at(0), source.endpoint.toString());
      await tester.enterText(fields.at(1), 'reader');
      await tester.enterText(fields.at(2), 'secret');
      await tap(tester, 'Connect');
      expect(sources.items.single.id, source.id);
      expect(credentials.values[source.id]?.password, 'secret');
      expect(find.text(source.name), findsOneWidget);
      await tap(tester, 'Edit catalog');
      expect(tester.widget<TextField>(fields.at(1)).controller!.text, 'reader');
      await tester.enterText(fields.at(0), 'https://changed.example/opds');
      await tester.enterText(fields.at(1), '');
      await tester.enterText(fields.at(2), '');
      await tap(tester, 'Save');
      expect(sources.items.single.id, source.id);
      expect(credentials.values, isEmpty);
      expect(find.text('changed.example'), findsOneWidget);
      await tap(tester, 'Browse');
      expect(find.byType(OpdsCatalogPage), findsOneWidget);
      expect(find.text('Test catalog'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tap(tester, 'Remove catalog');
      await tap(tester, 'Remove');
      expect(sources.items, isEmpty);
      expect(find.text('changed.example'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('connection failure can be retried with saved credentials', (
    tester,
  ) async {
    sources.items.add(source);
    credentials.values[source.id] = originalCredentials;
    client.fail = true;
    await pumpPage(tester);
    await tap(tester, 'Test connection');
    expect(find.textContaining('offline'), findsOneWidget);
    expect(client.lastCredentials, same(originalCredentials));
    client.fail = false;
    await tap(tester, 'Test connection');
    expect(find.text('Connection succeeded'), findsOneWidget);
    expect(find.textContaining('offline'), findsNothing);
  });

  testWidgets('invalid input and failed save preserve the editor for retry', (
    tester,
  ) async {
    await pumpPage(tester);
    await openEditor(tester);
    final fields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.first, 'file:///tmp/books');
    await tap(tester, 'Connect');
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(sources.items, isEmpty);
    await tester.enterText(fields.first, source.endpoint.toString());
    await tester.enterText(fields.at(1), 'reader');
    await tester.enterText(fields.at(2), 'secret');
    sources.failSave = true;
    await tap(tester, 'Connect');
    expect(
      find.text('Unable to update the catalog. Please retry.'),
      findsOneWidget,
    );
    expect(credentials.values, isEmpty);
    sources.failSave = false;
    await tap(tester, 'Connect');
    expect(find.byType(AlertDialog), findsNothing);
    expect(sources.items, hasLength(1));
  });

  testWidgets('credential load failure must recover before saving', (
    tester,
  ) async {
    sources.items.add(source);
    credentials.values[source.id] = originalCredentials;
    credentials.failLoad = true;
    await pumpPage(tester);
    await tap(tester, 'Edit catalog');
    expect(
      find.text('Unable to load credentials. Retry before editing.'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'))
          .onPressed,
      isNull,
    );
    credentials.failLoad = false;
    await tap(tester, 'Retry catalog');
    final fields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(fields.at(1)).controller!.text, 'reader');
    await tap(tester, 'Save');
    expect(credentials.values[source.id]?.password, 'old');
  });

  testWidgets('catalog list failure can retry and search matches endpoints', (
    tester,
  ) async {
    sources.items.add(source);
    sources.failList = true;
    await pumpPage(tester);
    expect(find.text('Unable to load configured catalogs.'), findsOneWidget);
    sources.failList = false;
    await tap(tester, 'Retry catalog');
    await tester.enterText(find.byType(TextField), '/opds');
    await tester.pumpAndSettle();
    expect(find.text(source.name), findsOneWidget);
    expect(find.text('Local files'), findsNothing);
  });

  testWidgets('removal keeps a source referenced by downloaded books', (
    tester,
  ) async {
    sources.items.add(source);
    publications.items.add(
      Publication(
        id: 'download',
        source: source,
        title: 'Downloaded',
        format: PublicationFormat.epub,
      ),
    );
    await pumpPage(tester);
    await tap(tester, 'Remove catalog');
    await tap(tester, 'Remove');
    expect(sources.items, hasLength(1));
    expect(
      find.text('Remove this catalog’s downloaded publications first.'),
      findsOneWidget,
    );
  });
}

class _Client implements OpdsCatalogClient {
  bool fail = false;
  OpdsCredentials? lastCredentials;

  @override
  Future<OpdsCatalog> fetch(
    Uri endpoint, {
    OpdsCredentials? credentials,
    Future<void>? abortTrigger,
  }) async {
    lastCredentials = credentials;
    if (fail) throw StateError('offline');
    return const OpdsCatalog(
      title: 'Test catalog',
      publications: [],
      navigation: [],
    );
  }
}
