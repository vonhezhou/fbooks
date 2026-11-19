import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/features/mansou/presentation/mansou_source_administration_page.dart';
import 'package:fbooks/application/credentials/credential_storage_exception.dart';

import '../../../support/source_visual_capture.dart';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/theme.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/sources/presentation/sources_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/mansou_fakes.dart';
import '../../../support/opds_fakes.dart';

class _UnavailableTokens extends MemoryMansouTokens {
  bool unavailable = true;
  @override
  Future<void> save(String sourceId, String? token) async {
    if (unavailable) throw const CredentialStorageException('-34018');
    await super.save(sourceId, token);
  }
}

class _EmptyAdministration implements MansouSourceAdministrationClient {
  @override
  Future<List<MansouManagedSource>> list(
    LibrarySource source,
    MansouImportCancellation cancellation,
  ) async => [];
  @override
  Future<void> setEnabled(
    LibrarySource source,
    List<MansouManagedSourceKey> keys,
    bool enabled,
    MansouImportCancellation cancellation,
  ) async => throw StateError('Unexpected write');
  @override
  Future<void> setFavorite(
    LibrarySource source,
    MansouManagedSourceKey key,
    bool favorite,
    MansouImportCancellation cancellation,
  ) async => throw StateError('Unexpected write');
}

void main() {
  setUpAll(loadSourcePreviewFonts);
  late FakeLibrarySourceRepository sources;
  late MemoryMansouPublications publications;
  late MemoryMansouTokens tokens;
  setUp(() {
    sources = FakeLibrarySourceRepository();
    publications = MemoryMansouPublications();
    tokens = MemoryMansouTokens();
  });
  tearDown(() => publications.close());

  Future<void> pump(
    WidgetTester tester,
    double width,
    Brightness brightness, {
    MansouSourceAdministrationClient? administration,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          if (administration != null)
            mansouSourceAdministrationClientProvider.overrideWithValue(
              administration,
            ),
          librarySourceRepositoryProvider.overrideWithValue(sources),
          publicationRepositoryProvider.overrideWithValue(publications),
          mansouTokenRepositoryProvider.overrideWithValue(tokens),
          opdsCredentialsRepositoryProvider.overrideWithValue(
            FakeOpdsCredentialsRepository(),
          ),
        ],
        child: MaterialApp(
          theme: sourcePreviewTheme(buildFbooksTheme(brightness)),
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: RepaintBoundary(
            key: const Key('sources-preview'),
            child: Scaffold(body: const SourcesPage()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'server configuration exposes independent source administration',
    (tester) async {
      sources.items.add(
        LibrarySource(
          id: 'server',
          name: 'Isolated server',
          kind: LibrarySourceKind.mansou,
          endpoint: Uri.parse('https://server.test/'),
        ),
      );
      await pump(
        tester,
        390,
        Brightness.light,
        administration: _EmptyAdministration(),
      );
      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      expect(find.text('管理服务器内部源'), findsOneWidget);
      await tester.tap(find.text('管理服务器内部源'));
      await tester.pumpAndSettle();
      expect(find.byType(MansouSourceAdministrationPage), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('source cards open configuration instead of content', (
    tester,
  ) async {
    sources.items.add(
      LibrarySource(
        id: 'catalog',
        name: 'Home catalog',
        kind: LibrarySourceKind.opds,
        endpoint: Uri.parse('https://books.test/opds'),
      ),
    );
    await pump(tester, 390, Brightness.light);
    await tester.tap(find.text('Home catalog'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('https://books.test/opds'), findsOneWidget);
    expect(find.byIcon(Icons.refresh), findsNothing);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(sources.items.single.name, 'Home catalog');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'save reports credential storage failure and retries the blank-token NUC configuration',
    (tester) async {
      final unavailableTokens = _UnavailableTokens();
      tokens = unavailableTokens;
      await pump(tester, 390, Brightness.light);
      await tester.tap(find.widgetWithText(FilledButton, '添加书源'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mansou'));
      await tester.pumpAndSettle();
      final fields = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.first, 'http://192.168.30.147:3210');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.text('系统凭据存储访问失败，请重试。'), findsOneWidget);
      expect(find.text('无法更新目录，请重试。'), findsNothing);
      expect(sources.items, isEmpty);
      unavailableTokens.unavailable = false;
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(
        sources.items.single.endpoint,
        Uri.parse('http://192.168.30.147:3210/'),
      );
      expect(tokens.values, isEmpty);
      expect(find.byType(AlertDialog), findsNothing);
    },
  );

  for (final width in [390.0, 800.0, 1280.0]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'source configuration renders and filters at $width $brightness',
        (tester) async {
          sources.items.addAll([
            LibrarySource(
              id: 'opds',
              name: '家中电子书',
              kind: LibrarySourceKind.opds,
              endpoint: Uri.parse('https://books.test/opds'),
            ),
            LibrarySource(
              id: 'mansou',
              name: '我的漫画与小说',
              kind: LibrarySourceKind.mansou,
              endpoint: Uri.parse('https://mansou.test/'),
            ),
          ]);
          await pump(tester, width, brightness);
          expect(find.text('家中电子书'), findsOneWidget);
          expect(find.text('我的漫画与小说'), findsOneWidget);
          await captureSourcePreview(
            tester,
            const Key('sources-preview'),
            '/tmp/fbooks-sources-${width.toInt()}-${brightness.name}.png',
          );
          expect(find.text('本机文件'), findsNothing);
          expect(find.byTooltip('添加书籍'), findsNothing);
          await tester.enterText(find.byType(TextField), '家中');
          await tester.pumpAndSettle();
          expect(find.text('家中电子书'), findsOneWidget);
          expect(find.text('我的漫画与小说'), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'add source offers all types and preserves custom Mansou name and token',
    (tester) async {
      await pump(tester, 390, Brightness.light);
      await tester.tap(find.widgetWithText(FilledButton, '添加书源'));
      await tester.pumpAndSettle();
      expect(find.text('OPDS'), findsOneWidget);
      expect(find.text('Mansou'), findsOneWidget);
      await tester.tap(find.text('Mansou'));
      await tester.pumpAndSettle();
      final fields = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.at(0), 'https://server.test');
      await tester.enterText(fields.at(1), 'private-token');
      await tester.enterText(fields.at(2), '我的服务器');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(sources.items.single.name, '我的服务器');
      expect(tokens.values[sources.items.single.id], 'private-token');
      expect(find.text('我的服务器'), findsOneWidget);
    },
  );
}
