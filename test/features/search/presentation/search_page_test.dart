import '../../../support/source_visual_capture.dart';

import 'dart:async';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/application/opds/opds_catalog.dart';
import 'package:fbooks/application/opds/opds_catalog_request.dart';
import 'package:fbooks/features/opds/presentation/opds_catalog_page.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/features/search/presentation/search_page.dart';
import 'package:fbooks/features/sources/presentation/catalog_book_details_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/mansou_fakes.dart';
import '../../../support/source_catalog_fakes.dart';

void main() {
  setUpAll(loadSourcePreviewFonts);
  final source = LibrarySource(
    id: 'server',
    kind: LibrarySourceKind.mansou,
    name: '家中书库',
    endpoint: Uri.parse('https://server.test/'),
  );
  late MemoryMansouPublications publications;
  late FakeSourceCatalog catalog;
  late MemorySearchScope scope;
  late MemorySearchHistory history;
  final openedCatalogs = <OpdsCatalogRequest>[];
  setUp(() {
    openedCatalogs.clear();
    publications = MemoryMansouPublications();
    catalog = FakeSourceCatalog();
    scope = MemorySearchScope();
    history = MemorySearchHistory();
  });
  tearDown(() => publications.close());

  Future<void> pump(
    WidgetTester tester, {
    double width = 390,
    Brightness brightness = Brightness.light,
    LibrarySource? onlySource,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          librarySourcesProvider.overrideWith(
            (ref) async => [onlySource ?? source],
          ),
          publicationRepositoryProvider.overrideWithValue(publications),
          sourceCatalogProvider.overrideWithValue(catalog),
          opdsCatalogProvider.overrideWith((ref, request) async {
            openedCatalogs.add(request);
            return const OpdsCatalog(
              title: 'Matched directory',
              publications: [],
              navigation: [],
            );
          }),
          searchScopeRepositoryProvider.overrideWithValue(scope),
          searchHistoryRepositoryProvider.overrideWithValue(history),
        ],
        child: RepaintBoundary(
          key: const Key('search-dialog-preview'),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: sourcePreviewTheme(buildFbooksTheme(brightness)),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: RepaintBoundary(
              key: const Key('search-preview'),
              child: Scaffold(body: SearchPage(source: onlySource)),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> submit(WidgetTester tester, String keyword) async {
    await tester.enterText(find.byType(TextField), keyword);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
  }

  final opds = LibrarySource(
    id: 'protected-opds',
    kind: LibrarySourceKind.opds,
    name: 'Protected catalog',
    endpoint: Uri.parse(
      'https://catalog.test/api/opds/__fbooks_opds_secret_0__',
    ),
  );
  final firstNavigation = OpdsNavigationLink(
    title: 'Complex reading',
    href: Uri.parse('${opds.endpoint}/series/1'),
  );
  for (final width in [390.0, 834.0, 1280.0]) {
    testWidgets(
      'OPDS directory results open their credential-owning catalog at $width',
      (tester) async {
        catalog.onSearch = (request, _) => Stream.value(
          CatalogSearchGroup(
            id: opds.id,
            source: opds,
            label: opds.name,
            navigation: [firstNavigation],
          ),
        );
        await pump(tester, width: width, onlySource: opds);
        await submit(tester, 'Complex');
        await tester.pumpAndSettle();
        expect(find.text('Complex reading'), findsOneWidget);
        expect(find.text('没有找到相关作品'), findsNothing);
        await tester.tap(find.text('Complex reading'));
        await tester.pumpAndSettle();
        expect(find.byType(OpdsCatalogPage), findsOneWidget);
        expect(openedCatalogs.single.sourceId, opds.id);
        expect(openedCatalogs.single.endpoint, firstNavigation.href);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'OPDS directory pagination preserves results on failure and deduplicates retry',
    (tester) async {
      var fail = true;
      catalog.onSearch = (request, _) async* {
        if (request.next != null && fail) {
          fail = false;
          throw StateError('temporary remote failure');
        }
        yield CatalogSearchGroup(
          id: opds.id,
          source: opds,
          label: opds.name,
          navigation: [
            firstNavigation,
            if (request.next != null)
              OpdsNavigationLink(
                title: 'Second directory',
                href: Uri.parse('${opds.endpoint}/series/2'),
              ),
          ],
          next: request.next == null ? 'page-two' : null,
        );
      };
      await pump(tester, onlySource: opds);
      await submit(tester, 'Complex');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, '加载更多'));
      await tester.pumpAndSettle();
      expect(find.text('Complex reading'), findsOneWidget);
      expect(find.text('此书源请求失败，可以重试'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, '重试'));
      await tester.pumpAndSettle();
      expect(catalog.requests.last.next, 'page-two');
      expect(find.text('Complex reading'), findsOneWidget);
      expect(find.text('Second directory'), findsOneWidget);
      expect(find.text('没有找到相关作品'), findsNothing);
    },
  );

  testWidgets(
    'an unavailable single-source choice does not silently search all sources',
    (tester) async {
      catalog.remoteSources = [
        const CatalogRemoteSource(
          key: 'active',
          name: 'Active comic',
          comic: true,
        ),
      ];
      await pump(tester, onlySource: source);
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Active comic').last);
      await tester.pumpAndSettle();
      catalog.remoteSources = [];
      ProviderScope.containerOf(tester.element(find.byType(SearchPage)))
          .invalidate(catalogRemoteSourcesProvider(source));
      await tester.pumpAndSettle();
      expect(find.text('部分已选服务器内部源已不可用，请重新检查搜索范围。'), findsWidgets);
      await submit(tester, 'query');
      await tester.pumpAndSettle();
      expect(catalog.requests, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'disabled selected server sources warn and are removed only when scope is saved',
    (tester) async {
      final stale = Uri(
        scheme: 'fbooks-search',
        host: 'comic',
        pathSegments: [source.id, 'removed'],
      ).toString();
      scope.scope = {stale};
      catalog.remoteSources = [
        const CatalogRemoteSource(key: 'active', name: 'Active', comic: true),
      ];
      await pump(tester);
      final warning = find.text('部分已选服务器内部源已不可用，请重新检查搜索范围。');
      expect(warning, findsOneWidget);
      expect(scope.scope, {stale});
      await tester.tap(find.text('搜索范围 (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(scope.scope, isEmpty);
      expect(warning, findsNothing);
      expect(catalog.requests, isEmpty);
    },
  );

  testWidgets(
    'history restores, repeats searches and clears persisted keywords',
    (tester) async {
      history.queries = ['旧关键词'];
      await pump(tester);
      await tester.tap(find.widgetWithText(ActionChip, '旧关键词'));
      await tester.pumpAndSettle();
      expect(catalog.requests.last.keyword, '旧关键词');
      await submit(tester, ' 新关键词 ');
      await tester.pumpAndSettle();
      expect(history.queries, ['新关键词', '旧关键词']);
      await tester.tap(find.byTooltip('搜索历史'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ActionChip, '新关键词'), findsOneWidget);
      await tester.tap(find.text('清除搜索历史'));
      await tester.pumpAndSettle();
      expect(history.queries, isEmpty);
      expect(find.widgetWithText(ActionChip, '新关键词'), findsNothing);
    },
  );

  testWidgets('clearing history can fail and retry without losing entries', (
    tester,
  ) async {
    history.queries = ['保留的关键词'];
    history.failWrite = true;
    await pump(tester);
    await tester.tap(find.text('清除搜索历史'));
    await tester.pumpAndSettle();
    expect(find.text('无法更新搜索历史，请重试。'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, '保留的关键词'), findsOneWidget);
    history.failWrite = false;
    await tester.tap(find.text('清除搜索历史'));
    await tester.pumpAndSettle();
    expect(history.queries, isEmpty);
  });

  testWidgets('history survives remount and filters keep the submitted query', (
    tester,
  ) async {
    await pump(tester);
    await submit(tester, '已提交');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '还未提交');
    await tester.tap(find.widgetWithText(ChoiceChip, '书籍'));
    await tester.pumpAndSettle();
    expect(catalog.requests.last.keyword, '已提交');
    expect(history.queries, ['已提交']);
    await tester.pumpWidget(const SizedBox());
    await pump(tester);
    expect(find.widgetWithText(ActionChip, '已提交'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, '还未提交'), findsNothing);
  });

  testWidgets('history load and save failures leave searching available', (
    tester,
  ) async {
    history.failLoad = true;
    await pump(tester);
    expect(find.text('无法加载搜索历史，请重试。'), findsOneWidget);
    history.failLoad = false;
    history.queries = ['恢复的关键词'];
    await tester.tap(find.text('无法加载搜索历史，请重试。'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ActionChip, '恢复的关键词'), findsOneWidget);
    history.failWrite = true;
    await submit(tester, '仍可搜索');
    await tester.pumpAndSettle();
    expect(catalog.requests.last.keyword, '仍可搜索');
    expect(find.text('无法更新搜索历史，请重试。'), findsOneWidget);
  });

  for (final width in [390.0, 800.0, 1280.0]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'scope alignment, scrolling and cancel at $width $brightness',
        (tester) async {
          catalog.remoteSources = [
            for (var index = 0; index < 273; index++)
              CatalogRemoteSource(
                key: 'source-$index',
                name: '漫画书源 $index',
                comic: true,
              ),
          ];
          await pump(tester, width: width, brightness: brightness);
          await tester.tap(find.text('书库与全部书源'));
          await tester.pumpAndSettle();
          final libraryCheck = find.descendant(
            of: find.widgetWithText(CheckboxListTile, '书库'),
            matching: find.byType(Checkbox),
          );
          final serverCheck = find.descendant(
            of: find.byType(ExpansionTile),
            matching: find.byType(Checkbox),
          );
          expect(
            tester.getCenter(libraryCheck).dx,
            closeTo(tester.getCenter(serverCheck).dx, 1),
          );
          await captureSourcePreview(
            tester,
            const Key('search-dialog-preview'),
            '/tmp/fbooks-scope-${width.toInt()}-${brightness.name}.png',
          );
          await tester.tap(find.text('家中书库'));
          await tester.pumpAndSettle();
          final savePosition = tester.getCenter(find.text('保存'));
          await captureSourcePreview(
            tester,
            const Key('search-dialog-preview'),
            '/tmp/fbooks-scope-expanded-${width.toInt()}-${brightness.name}.png',
          );
          await tester.drag(
            find.widgetWithText(CheckboxListTile, '漫画书源 0'),
            const Offset(0, -260),
          );
          await tester.pumpAndSettle();
          expect(tester.getCenter(find.text('保存')), savePosition);
          await tester.tap(find.text('取消'));
          await tester.pumpAndSettle();
          expect(scope.scope, isNull);
          expect(find.byType(AlertDialog), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'scope expands a server and persists an individual internal source',
    (tester) async {
      catalog.remoteSources = [
        const CatalogRemoteSource(key: 'comic', name: '漫画源', comic: true),
        const CatalogRemoteSource(key: 'novel', name: '小说源', comic: false),
      ];
      await pump(tester);
      await tester.tap(find.text('书库与全部书源'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(CheckboxListTile, '书库'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('家中书库'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(CheckboxListTile, '漫画源'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      await submit(tester, 'book');
      await tester.pumpAndSettle();
      expect(catalog.requests.single.selectedSources, {'novel:novel'});
      expect(scope.scope, {
        Uri(
          scheme: 'fbooks-search',
          host: 'novel',
          pathSegments: ['server', 'novel'],
        ).toString(),
      });
    },
  );

  testWidgets(
    'old requests cannot overwrite a new query and stop retains returned results',
    (tester) async {
      final first = StreamController<CatalogSearchGroup>();
      final second = StreamController<CatalogSearchGroup>();
      addTearDown(() {
        unawaited(first.close());
        unawaited(second.close());
      });
      final cancellations = <MansouImportCancellation>[];
      catalog.onSearch = (request, cancellation) {
        cancellations.add(cancellation);
        return request.keyword == 'old' ? first.stream : second.stream;
      };
      await pump(tester);
      await submit(tester, 'old');
      await submit(tester, 'new');
      expect(cancellations.first.isCancelled, true);
      first.add(
        CatalogSearchGroup(
          id: 'old',
          source: source,
          label: '旧源',
          books: [
            CatalogBook(
              source: source,
              key: 'old',
              title: '旧结果',
              format: PublicationFormat.text,
            ),
          ],
        ),
      );
      second.add(
        CatalogSearchGroup(
          id: 'new',
          source: source,
          label: '新源',
          books: [
            CatalogBook(
              source: source,
              key: 'new',
              title: '新结果',
              format: PublicationFormat.text,
            ),
          ],
        ),
      );
      await tester.pump();
      expect(find.text('旧结果'), findsNothing);
      expect(find.text('新结果'), findsOneWidget);
      final stop = find.widgetWithText(TextButton, '停止');
      await tester.ensureVisible(stop);
      await tester.tap(stop);
      await tester.pumpAndSettle();
      expect(cancellations.last.isCancelled, true);
      expect(find.text('新结果'), findsOneWidget);
      expect(find.text('搜索已停止，已返回结果仍可查看'), findsOneWidget);
      unawaited(first.close());
      unawaited(second.close());
      await tester.pump();
    },
  );

  testWidgets(
    'partial failures do not hide results and pagination deduplicates books',
    (tester) async {
      catalog.onSearch = (request, _) => Stream.fromIterable([
        CatalogSearchGroup(
          id: '${source.id}:comic:one',
          source: source,
          label: '漫画源',
          next: request.next == null ? '2' : null,
          books: [
            CatalogBook(
              source: source,
              sourceKey: 'one',
              key: '1',
              title: '测试漫画',
              format: PublicationFormat.comicArchive,
            ),
            if (request.next != null)
              CatalogBook(
                source: source,
                sourceKey: 'one',
                key: '2',
                title: '第二本',
                format: PublicationFormat.comicArchive,
              ),
          ],
        ),
        if (request.next == null)
          CatalogSearchGroup(
            id: '${source.id}:comic:failed',
            source: source,
            label: '失败源',
            error: StateError('upstream'),
          ),
      ]);
      await pump(tester);
      await submit(tester, '测试');
      await tester.pumpAndSettle();
      expect(find.text('测试漫画'), findsOneWidget);
      expect(find.text('此书源请求失败，可以重试'), findsOneWidget);
      final more = find.widgetWithText(TextButton, '加载更多');
      await tester.ensureVisible(more);
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(catalog.requests.last.sourceKey, 'one');
      expect(catalog.requests.last.next, '2');
      expect(find.text('测试漫画'), findsOneWidget);
      expect(find.text('第二本'), findsOneWidget);
    },
  );

  testWidgets(
    'saved scope limits remote IO and local title/author results remain searchable',
    (tester) async {
      scope.scope = {'library'};
      publications.items.add(
        const Publication(
          id: 'local',
          source: LibrarySource(
            id: 'local-library',
            kind: LibrarySourceKind.local,
            name: 'Local',
          ),
          title: 'A novel',
          authors: ['Ada'],
          format: PublicationFormat.text,
        ),
      );
      await pump(tester);
      await submit(tester, 'Ada');
      await tester.pumpAndSettle();
      expect(find.text('A novel'), findsOneWidget);
      expect(catalog.requests, isEmpty);
    },
  );

  for (final width in [390.0, 800.0, 1280.0]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'renders search and preserves results returning from details at $width $brightness',
        (tester) async {
          catalog.onSearch = (_, _) => Stream.value(
            CatalogSearchGroup(
              id: source.id,
              source: source,
              label: '小说源',
              books: [
                CatalogBook(
                  source: source,
                  sourceKey: 'novel',
                  key: 'book',
                  title: '测试作品',
                  authors: ['作者'],
                  format: PublicationFormat.text,
                  description: '一本用于验证统一书源界面的作品。',
                  chapters: [
                    const CatalogChapter(key: 'chapter', title: '第一章'),
                  ],
                ),
              ],
            ),
          );
          await pump(tester, width: width, brightness: brightness);
          await submit(tester, '测试');
          await tester.pumpAndSettle();
          await captureSourcePreview(
            tester,
            const Key('search-preview'),
            '/tmp/fbooks-search-${width.toInt()}-${brightness.name}.png',
          );
          await tester.tap(find.text('测试作品'));
          await tester.pumpAndSettle();
          expect(find.byType(CatalogBookDetailsPage), findsOneWidget);
          await tester.tap(find.byType(BackButton));
          await tester.pumpAndSettle();
          expect(
            tester.widget<TextField>(find.byType(TextField)).controller!.text,
            '测试',
          );
          expect(find.text('测试作品'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
