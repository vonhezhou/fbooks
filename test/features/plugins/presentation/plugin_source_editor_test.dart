import 'dart:convert';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/plugins/plugin_source_manager.dart';
import 'package:fbooks/features/plugins/presentation/plugin_source_editor.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/mansou_fakes.dart';
import '../../../support/opds_fakes.dart';
import '../../../support/source_plugin_fixture.dart';
import '../../../support/source_visual_capture.dart';

void main() {
  setUpAll(loadSourcePreviewFonts);
  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets('安装插件前确认精确网络权限，取消不写入 $width', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final sources = FakeLibrarySourceRepository();
      final tokens = MemoryMansouTokens();
      final manager = PluginSourceManager(
        sources,
        tokens,
        FakePublicationRepository(),
        (action) => action(),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [pluginSourceManagerProvider.overrideWithValue(manager)],
          child: MaterialApp(
            theme: sourcePreviewTheme(ThemeData.light()),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => showPluginSourceEditor(context),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('plugin-definition')),
        jsonEncode(pluginDefinition()),
      );
      await tester.enterText(
        find.byKey(const Key('plugin-endpoint')),
        'https://books.test/',
      );
      await tester.enterText(
        find.byKey(const Key('plugin-token')),
        'fixture-token',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(find.text('Confirm plugin permissions'), findsOneWidget);
      expect(find.textContaining('https://books.test'), findsWidgets);
      expect(sources.items, isEmpty);
      expect(tokens.values, isEmpty);
      await tester.tap(find.widgetWithText(TextButton, 'Cancel').last);
      await tester.pumpAndSettle();
      expect(sources.items, isEmpty);
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save').last);
      await tester.pumpAndSettle();
      expect(sources.items, hasLength(1));
      expect(tokens.values.values.single, 'fixture-token');
      expect(find.text('Source plugin'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
