import 'package:fbooks/features/opds/presentation/opds_catalog_page.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/opds/opds_catalog.dart';
import 'package:fbooks/application/opds/opds_catalog_client.dart';
import 'package:fbooks/application/opds/opds_credentials.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/sources/presentation/browse_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/opds_fakes.dart';
import '../../../support/source_visual_capture.dart';

class _Catalog implements OpdsCatalogClient {
  bool fail = false;
  final requests = <Uri>[];
  @override
  Future<OpdsCatalog> fetch(
    Uri endpoint, {
    OpdsCredentials? credentials,
    Future<void>? abortTrigger,
  }) async {
    requests.add(endpoint);
    if (fail) throw StateError('Offline');
    return OpdsCatalog(
      title: endpoint.path == '/opds' ? 'Root catalog' : 'Category catalog',
      publications: const [],
      navigation: [
        for (var i = 0; i < 40; i++)
          OpdsNavigationLink(
            title: 'Category $i',
            href: endpoint.resolve('/category/$i'),
          ),
      ],
      next: endpoint.path == '/opds' ? endpoint.resolve('/page/2') : null,
    );
  }
}

const _opds = LibrarySource(
  id: 'opds',
  kind: LibrarySourceKind.opds,
  name: 'Home catalog',
  endpoint: null,
);

void main() {
  setUpAll(loadSourcePreviewFonts);
  for (final width in [390.0, 800.0, 1280.0]) {
    for (final brightness in Brightness.values) {
      testWidgets('browse retains directory and scroll at $width $brightness', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final sources = FakeLibrarySourceRepository()
          ..items.addAll([
            LibrarySource(
              id: _opds.id,
              kind: _opds.kind,
              name: _opds.name,
              endpoint: Uri.parse('https://books.test/opds'),
            ),
            LibrarySource(
              id: 'abs',
              kind: LibrarySourceKind.audiobookshelf,
              name: 'Audio library',
              endpoint: Uri.parse('https://audio.test'),
            ),
            LibrarySource(
              id: 'mansou',
              kind: LibrarySourceKind.mansou,
              name: 'Search server',
              endpoint: Uri.parse('https://mansou.test'),
            ),
          ]);
        final catalog = _Catalog();
        final container = ProviderContainer(
          overrides: [
            librarySourceRepositoryProvider.overrideWithValue(sources),
            opdsCatalogClientProvider.overrideWithValue(catalog),
            opdsCredentialsRepositoryProvider.overrideWithValue(
              FakeOpdsCredentialsRepository(),
            ),
          ],
        );
        addTearDown(container.dispose);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: sourcePreviewTheme(buildFbooksTheme(brightness)),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const _Tabs(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Audio library'), findsOneWidget);
        expect(find.text('Search server'), findsNothing);
        await captureSourcePreview(
          tester,
          const Key('browse-preview'),
          '/tmp/fbooks-browse-${width.toInt()}-${brightness.name}.png',
        );
        await tester.tap(find.text('Home catalog'));
        await tester.pumpAndSettle();
        // A catalog without a search link remains browsable.
        expect(find.byTooltip('Search'), findsNothing);
        await tester.tap(find.text('Category 0'));
        await tester.pumpAndSettle();
        expect(catalog.requests.last.path, '/category/0');
        final list = find.byType(Scrollable).last;
        await tester.drag(list, const Offset(0, -800));
        await tester.pumpAndSettle();
        final offset = tester.state<ScrollableState>(list).position.pixels;
        expect(offset, greaterThan(0));
        await tester.tap(find.text('Other tab'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Browse tab'));
        await tester.pumpAndSettle();
        expect(
          tester
              .state<ScrollableState>(find.byType(Scrollable).last)
              .position
              .pixels,
          offset,
        );
        expect(catalog.requests.length, 2);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(
          tester.widget<OpdsCatalogPage>(find.byType(OpdsCatalogPage)).endpoint,
          isNull,
        );
        // A fresh source snapshot invalidates old authentication and directory routes.
        sources.items.clear();
        container.invalidate(librarySourcesProvider);
        await tester.pumpAndSettle();
        expect(
          find.text(
            'The source configuration changed. Open the source again to continue.',
          ),
          findsOneWidget,
        );
        expect(
          find.text(
            'Add a catalog, book server or network folder in Sources to start browsing.',
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  testWidgets('source list and catalog failures are retryable', (tester) async {
    final sources = FakeLibrarySourceRepository()..failList = true;
    final catalog = _Catalog()..fail = true;
    sources.items.add(
      LibrarySource(
        id: 'opds',
        kind: LibrarySourceKind.opds,
        name: 'Catalog',
        endpoint: Uri.parse('https://books.test/opds'),
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          librarySourceRepositoryProvider.overrideWithValue(sources),
          opdsCatalogClientProvider.overrideWithValue(catalog),
          opdsCredentialsRepositoryProvider.overrideWithValue(
            FakeOpdsCredentialsRepository(),
          ),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: _Tabs(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    sources.failList = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Catalog'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Offline'), findsOneWidget);
    catalog.fail = false;
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pumpAndSettle();
    expect(
      tester.widget<OpdsCatalogPage>(find.byType(OpdsCatalogPage)).endpoint,
      isNull,
    );
    expect(tester.takeException(), isNull);
  });
}

class _Tabs extends StatefulWidget {
  const _Tabs();
  @override
  State<_Tabs> createState() => _TabsState();
}

class _TabsState extends State<_Tabs> {
  bool active = true;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: RepaintBoundary(
      key: const Key('browse-preview'),
      child: IndexedStack(
        index: active ? 0 : 1,
        children: [
          BrowsePage(active: active),
          const Text('Other content'),
        ],
      ),
    ),
    bottomNavigationBar: Row(
      children: [
        TextButton(
          onPressed: () => setState(() => active = true),
          child: const Text('Browse tab'),
        ),
        TextButton(
          onPressed: () => setState(() => active = false),
          child: const Text('Other tab'),
        ),
      ],
    ),
  );
}
