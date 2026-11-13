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

void main() {
  setUpAll(loadSourcePreviewFonts);
  late FakeLibrarySourceRepository sources;
  late MemoryMansouPublications publications;
  late MemoryMansouTokens tokens;
  int imports = 0;
  int folderImports = 0;
  int localViews = 0;
  setUp(() {
    sources = FakeLibrarySourceRepository();
    publications = MemoryMansouPublications();
    tokens = MemoryMansouTokens();
    imports = 0;
    folderImports = 0;
    localViews = 0;
  });
  tearDown(() => publications.close());

  Future<void> pump(
    WidgetTester tester,
    double width,
    Brightness brightness,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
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
            child: Scaffold(
              body: SourcesPage(
                onImport: () => imports++,
                onImportFolder: () => folderImports++,
                onLocalLibrary: () => localViews++,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'document folder action stays usable in phone tablet and desktop layouts',
    (tester) async {
      for (final width in [390.0, 800.0, 1280.0]) {
        await pump(tester, width, Brightness.light);
        await tester.tap(find.byTooltip('导入文档文件夹'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(folderImports, 3);
      expect(imports, 0);
      expect(localViews, 0);
    },
  );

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
        'unified sources render and local actions work at $width $brightness',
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
          await tester.tap(find.byTooltip('添加书籍'));
          await tester.pumpAndSettle();
          expect(imports, 1);
          await tester.tap(find.text('本机文件'));
          await tester.pumpAndSettle();
          expect(localViews, 1);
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
