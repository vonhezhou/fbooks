import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/data/plugins/http_plugin_catalog.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/features/plugins/presentation/plugin_source_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/source_catalog_fakes.dart';
import '../../../support/source_plugin_fixture.dart';
import '../../../support/source_visual_capture.dart';

void main() {
  setUpAll(loadSourcePreviewFonts);
  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets('插件目录认证恢复、分页与搜索 $width', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final source = pluginSource();
      var fail = true;
      final catalog = FakeSourceCatalog()
        ..onSearch = (request, token) async* {
          if (fail) throw const PluginRequestException(401);
          yield CatalogSearchGroup(
            id: source.id,
            source: source,
            label: source.name,
            next: request.next == null ? '2' : null,
            books: [
              CatalogBook(
                source: source,
                key: request.next ?? '1',
                title: request.keyword.isEmpty
                    ? 'Book ${request.next ?? '1'}'
                    : request.keyword,
                format: PublicationFormat.text,
              ),
            ],
          );
        };
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sourceCatalogProvider.overrideWithValue(catalog)],
          child: MaterialApp(
            theme: sourcePreviewTheme(
              width == 390 ? ThemeData.dark() : ThemeData.light(),
            ),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: RepaintBoundary(
              key: const Key('preview'),
              child: PluginSourcePage(source: source),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Authentication failed. Edit the connection credentials and retry.',
        ),
        findsOneWidget,
      );
      fail = false;
      await tester.tap(find.byType(TextButton).first);
      await tester.pumpAndSettle();
      expect(find.text('Book 1'), findsOneWidget);
      await tester.tap(find.text('Load more'));
      await tester.pumpAndSettle();
      expect(find.text('Book 2'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'query');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(catalog.requests.last.keyword, 'query');
      expect(catalog.requests.last.next, isNull);
      expect(tester.takeException(), isNull);
      await captureSourcePreview(
        tester,
        const Key('preview'),
        '/private/tmp/fbooks-plugin-page-${width.toInt()}.png',
      );
    });
  }
}
