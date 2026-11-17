import 'dart:convert';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/data/audiobookshelf/http_audiobookshelf_client.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/features/audiobookshelf/presentation/audiobookshelf_source_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../../support/audiobookshelf_test_server.dart';
import '../../../support/mansou_fakes.dart';

void main() {
  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets('library browsing retries and loads next page at $width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      var fail = true;
      final transport = MockClient((request) async {
        if (fail) return http.Response('', 401);
        if (request.url.path.endsWith('/libraries')) {
          return http.Response(
            jsonEncode({
              'libraries': [
                {
                  'id': 'library-1',
                  'name': 'Audio library',
                  'mediaType': 'book',
                },
              ],
            }),
            200,
          );
        }
        final second = request.url.queryParameters['page'] == '1';
        final item = AudiobookshelfTestServer().item();
        if (second) {
          item['id'] = 'item-2';
          item['media']['metadata']['title'] = 'Second audiobook';
        }
        return http.Response(
          jsonEncode({
            'results': [item],
            'total': 31,
          }),
          200,
        );
      });
      addTearDown(transport.close);
      final source = LibrarySource(
        id: 'abs',
        kind: LibrarySourceKind.audiobookshelf,
        name: 'ABS',
        endpoint: Uri.parse('http://localhost/abs/'),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            audiobookshelfClientProvider.overrideWithValue(
              HttpAudiobookshelfClient(transport, MemoryMansouTokens()),
            ),
          ],
          child: MaterialApp(
            theme: width == 390 ? ThemeData.dark() : ThemeData.light(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('en'),
            home: AudiobookshelfSourcePage(source: source),
          ),
        ),
      );
      await tester.runAsync(() async {});
      await tester.pumpAndSettle();
      expect(
        find.text('This source could not be loaded. Retry to continue.'),
        findsOneWidget,
      );
      fail = false;
      await tester.runAsync(() async {
        await tester.tap(
          find.text('This source could not be loaded. Retry to continue.'),
        );
        await Future<void>.delayed(Duration.zero);
      });
      await tester.runAsync(() async {});
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ListTile, 'Local audiobook'), findsOneWidget);
      expect(find.text('Audio library'), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.text('Load more'));
        await Future<void>.delayed(Duration.zero);
      });
      await tester.runAsync(() async {});
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ListTile, 'Second audiobook'), findsOneWidget);
      expect(find.text('Load more'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
