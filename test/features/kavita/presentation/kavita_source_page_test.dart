import 'package:fbooks/application/kavita/kavita_credentials.dart';

import 'dart:convert';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/data/kavita/http_kavita_client.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/kavita/presentation/kavita_source_page.dart';
import 'package:fbooks/features/sources/presentation/sources_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../../support/mansou_fakes.dart';
import '../../../support/opds_fakes.dart';
import '../../../support/source_visual_capture.dart';
import '../../../support/source_catalog_fakes.dart';

void main() {
  setUpAll(loadSourcePreviewFonts);
  final source = LibrarySource(
    id: 'kavita',
    kind: LibrarySourceKind.kavita,
    name: 'Kavita test',
    endpoint: Uri.parse('https://example.com/reader/'),
  );
  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets('失败恢复、分页与只读卷章详情 $width', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      var fail = true;
      final tokens = MemoryMansouTokens();
      await tokens.save(source.id, bindKavitaToken(source, 'key'));
      final transport = MockClient((r) async {
        if (fail) return http.Response('', 401);
        if (r.url.path.endsWith('/libraries')) {
          return http.Response(
            '[{"id":1,"name":"Books"},{"id":2,"name":"Empty Books"}]',
            200,
          );
        }
        if (r.url.path.endsWith('/series-cover')) return http.Response('', 404);
        if (r.url.path.endsWith('/metadata')) {
          return http.Response(
            '{"seriesId":1,"summary":"Original summary","writers":[{"name":"Author"}]}',
            200,
          );
        }
        if (r.url.path.endsWith('/volumes')) {
          return http.Response(
            '[{"id":7,"seriesId":1,"name":"Volume 1","chapters":[{"id":8,"volumeId":7,"titleName":"Chapter 1"}]}]',
            200,
          );
        }
        if (r.url.path.endsWith('/1')) {
          return http.Response(
            '{"id":1,"libraryId":1,"format":3,"name":"First book"}',
            200,
          );
        }
        if ((jsonDecode(r.body)['statements'] as List).any(
          (s) => s['field'] == 19 && s['value'] == '2',
        )) {
          return http.Response(
            '[]',
            200,
            headers: {
              'pagination':
                  '{"currentPage":1,"itemsPerPage":30,"totalPages":0}',
            },
          );
        }
        final second = r.url.queryParameters['PageNumber'] == '2';
        return http.Response(
          jsonEncode([
            {
              'id': second ? 2 : 1,
              'libraryId': 1,
              'format': 3,
              'name': second ? 'Second book' : 'First book',
            },
          ]),
          200,
          headers: {
            'pagination': jsonEncode({
              'currentPage': second ? 2 : 1,
              'itemsPerPage': 30,
              'totalPages': 2,
            }),
          },
        );
      });
      addTearDown(transport.close);
      final publications = MemoryMansouPublications();
      addTearDown(publications.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            librarySourcesProvider.overrideWith((ref) async => [source]),
            searchScopeRepositoryProvider.overrideWithValue(
              MemorySearchScope(),
            ),
            searchHistoryRepositoryProvider.overrideWithValue(
              MemorySearchHistory(),
            ),
            kavitaClientProvider.overrideWithValue(
              HttpKavitaClient(transport, tokens),
            ),
            publicationRepositoryProvider.overrideWithValue(publications),
          ],
          child: MaterialApp(
            theme: sourcePreviewTheme(
              width == 390 ? ThemeData.dark() : ThemeData.light(),
            ),
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: RepaintBoundary(
              key: const Key('preview'),
              child: KavitaSourcePage(source: source),
            ),
          ),
        ),
      );
      await tester.runAsync(() async {});
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Authentication failed. Check the Auth Key and library permissions, then retry.',
        ),
        findsOneWidget,
      );
      fail = false;
      await tester.runAsync(() async {
        await tester.tap(
          find.text(
            'Authentication failed. Check the Auth Key and library permissions, then retry.',
          ),
        );
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pumpAndSettle();
      expect(find.text('First book'), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.text('Load more'));
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pumpAndSettle();
      expect(find.text('Second book'), findsOneWidget);
      await captureSourcePreview(
        tester,
        const Key('preview'),
        '/private/tmp/fbooks-kavita-contract-20261211/browse-$width.png',
      );
      await tester.runAsync(() async {
        await tester.tap(find.text('First book'));
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pumpAndSettle();
      expect(find.text('Original summary'), findsOneWidget);
      expect(find.text('Volume 1 · Chapter 1'), findsOneWidget);
      expect(find.text('Download to device'), findsNothing);
      expect(find.text('Add to library'), findsNothing);
      expect(find.text('Read online'), findsNothing);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Search books'));
      await tester.pumpAndSettle();
      expect(find.text('Search publication titles'), findsNWidgets(2));
      await tester.enterText(find.byType(TextField), 'First');
      await tester.runAsync(() async {
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pumpAndSettle();
      expect(find.text('First book'), findsOneWidget);
      expect(find.text('Search complete'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text('Empty Books').last);
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pumpAndSettle();
      expect(find.text('No matching publications'), findsOneWidget);
      expect(find.text('First book'), findsNothing);
      expect(find.text('Second book'), findsNothing);
      expect(find.text('Load more'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('来源管理正式新增、编辑保留身份、删除并清除密钥', (tester) async {
    final sources = FakeLibrarySourceRepository();
    final tokens = MemoryMansouTokens();
    final publications = MemoryMansouPublications();
    addTearDown(publications.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          librarySourceRepositoryProvider.overrideWithValue(sources),
          publicationRepositoryProvider.overrideWithValue(publications),
          kavitaTokenRepositoryProvider.overrideWithValue(tokens),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: SourcesPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add source'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kavita'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).at(1),
      'https://example.com/reader/',
    );
    await tester.enterText(find.byType(TextField).at(2), 'test-auth-key');
    await tester.enterText(find.byType(TextField).at(3), 'My Kavita');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final saved = (await sources.listSources()).single;
    expect(saved.kind, LibrarySourceKind.kavita);
    expect(
      resolveKavitaToken(saved, await tokens.load(saved.id)),
      'test-auth-key',
    );
    await tester.tap(find.text('My Kavita'));
    await tester.pumpAndSettle();
    expect(find.text('test-auth-key'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(3), 'Edited Kavita');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect((await sources.listSources()).single.id, saved.id);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() async {
      await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pumpAndSettle();
    expect(await sources.listSources(), isEmpty);
    expect(await tokens.load(saved.id), isNull);
  });
}
