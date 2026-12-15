import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/features/sources/presentation/browse_page.dart';
import 'package:fbooks/features/sources/presentation/sources_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/mansou_fakes.dart';
import '../../support/opds_fakes.dart';
import '../../support/smb_fixture.dart';
import '../../support/source_visual_capture.dart';

void main() {
  setUpAll(loadSourcePreviewFonts);
  for (final dav in [false, true]) {
    final protocol = dav ? "webdav" : "smb";
    for (final width in [360, 800, 1280]) {
      testWidgets('configure, retry and navigate $protocol share at $width', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width.toDouble(), 780);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final repository = FakeLibrarySourceRepository();
        final storage = MemoryMansouTokens();
        final client = FixtureShare();
        final container = ProviderContainer(
          overrides: [
            librarySourceRepositoryProvider.overrideWithValue(repository),
            (dav ? webdavClientProvider : smbClientProvider).overrideWithValue(
              client,
            ),
            (dav ? webdavCredentialsProvider : smbCredentialsProvider)
                .overrideWithValue(storage),
          ],
        );
        addTearDown(container.dispose);
        final preview = sourcePreviewTheme(buildFbooksTheme(Brightness.light));
        final theme = preview.copyWith(
          appBarTheme: preview.appBarTheme.copyWith(
            titleTextStyle: preview.appBarTheme.titleTextStyle?.copyWith(
              fontFamily: preview.textTheme.titleLarge?.fontFamily,
            ),
          ),
        );
        const boundary = Key('smb-preview');
        Future<void> show(Widget child) async {
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: RepaintBoundary(
                key: boundary,
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: theme,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  home: Scaffold(body: child),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        Future<void> tap(String label) async {
          final target = find.text(label);
          await tester.ensureVisible(target);
          await tester.tap(target);
          await tester.pumpAndSettle();
        }

        await show(const SourcesPage());
        await tap('Add source');
        await tap(dav ? 'WebDAV' : 'SMB network share');
        await captureSourcePreview(
          tester,
          boundary,
          '/tmp/fbooks-$protocol-editor-$width.png',
        );
        final fields = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        );
        expect(tester.widget<TextField>(fields.last).obscureText, isTrue);
        for (final (i, text) in [
          'Home',
          if (dav) 'https://nas.local/Books' else ...['nas.local', 'Books'],
          'reader',
          'secret',
        ].indexed) {
          await tester.enterText(fields.at(i), text);
        }
        await tap('Save');
        expect(
          repository.items.single.endpoint,
          Uri.parse(dav ? 'https://nas.local/Books/' : 'smb://nas.local/Books'),
        );
        expect(storage.values, hasLength(1));
        client.failure = RemoteFileFailure.credentials;
        await show(const BrowsePage(active: true));
        await tap('Home');
        expect(find.textContaining('permissions'), findsOneWidget);
        client.failure = null;
        client.comic = RemoteFileEntry(['中文目录', 'Comic.cbz'], size: 120000);
        await tap('Retry');
        await tap('中文目录');
        expect(find.text('Book.txt'), findsOneWidget);
        await captureSourcePreview(
          tester,
          boundary,
          '/tmp/fbooks-$protocol-list-$width.png',
        );
        await tester.tap(find.byIcon(Icons.menu_book_outlined));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Online reading is unavailable'),
          findsOneWidget,
        );
        expect(client.reads, 0);
        expect(find.byType(SnackBarAction), findsOneWidget);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.text('中文目录'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
