import 'dart:ui' as ui;

import 'package:fbooks/data/preferences/shared_preferences_reader_display_preferences_repository.dart';
import 'package:fbooks/domain/reading/reader_display_preferences.dart';
import 'package:fbooks/features/reader/presentation/page_curl/page_curl_viewport.dart';
import 'package:fbooks/features/reader/presentation/page_curl/curl_shader_painter.dart';

import 'package:fbooks/features/reader/presentation/reader_chrome.dart';
import 'package:fbooks/features/reader/presentation/reader_settings_surface.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void expectCommonReaderSettings(WidgetTester tester) {
  final panelFinder = find.byType(ReaderSettingsPanel);
  final panel = tester.widget<ReaderSettingsPanel>(panelFinder);
  final l10n = AppLocalizations.of(tester.element(panelFinder));
  expect(panel.readingMode, isA<ReaderSettingsReadingMode>());
  final mode = tester.widget<ReaderSettingsMode>(
    find.descendant(
      of: find.byWidget(panel.readingMode),
      matching: find.byWidgetPredicate(
        (widget) => widget is ReaderSettingsMode,
      ),
    ),
  );
  expect(mode.options.map((option) => option.$2), [
    l10n.readerHorizontalScroll,
    l10n.readerVerticalScroll,
    l10n.readerPaperCurl,
  ]);
  expect(panel.pageLayout, isA<ReaderSettingsPageLayout>());
  expect(panel.background, isA<ReaderSettingsBackground>());
  expect(panel.timeSetting, isA<ReaderTimeSetting>());
  final fields = tester.widgetList<ReaderSettingsField>(
    find.descendant(
      of: panelFinder,
      matching: find.byType(ReaderSettingsField),
    ),
  );
  expect(
    fields.take(panel.curlRenderer == null ? 3 : 4).map((field) => field.label),
    [
      l10n.readingMode,
      if (panel.curlRenderer != null) l10n.readerCurlRenderer,
      l10n.doublePageSpread,
      l10n.readerBackground,
    ],
  );
  Rect? previous;
  for (final widget in [
    panel.readingMode,
    panel.pageLayout,
    panel.background,
    panel.timeSetting,
  ]) {
    final rect = tester.getRect(find.byWidget(widget));
    if (previous != null) {
      expect(rect.top, greaterThan(previous.bottom));
      expect(rect.left, closeTo(previous.left, .1));
      expect(rect.right, closeTo(previous.right, .1));
    }
    previous = rect;
  }
  final background = tester.widget<DropdownButton>(
    find.descendant(
      of: find.byWidget(panel.background),
      matching: find.byWidgetPredicate((widget) => widget is DropdownButton),
    ),
  );
  expect(background.items!.map((item) => (item.child as Text).data), [
    l10n.light,
    l10n.readerBackgroundGray,
    l10n.sepia,
    l10n.dark,
  ]);
}

Future<void> selectShaderRenderer(WidgetTester tester) async {
  await tester.tap(find.text('Shader'));
  await tester.runAsync(() => ui.FragmentProgram.fromAsset(curlShaderAsset));
  await tester.pumpAndSettle();
  final setting = tester.widget<ReaderSettingsMode<PageCurlRenderer>>(
    find.byKey(const Key('reader-curl-renderer-setting')),
  );
  expect(setting.value, PageCurlRenderer.shader);
  expect(
    (await SharedPreferencesReaderDisplayPreferencesRepository().load())
        .pageCurlRenderer,
    PageCurlRenderer.shader,
  );
  for (final viewport in tester.widgetList<PageCurlViewport>(
    find.byType(PageCurlViewport),
  )) {
    expect(viewport.renderer, PageCurlRenderer.shader);
  }
}

Future<void> tapReaderAction(WidgetTester tester, String label) async {
  final button = find.byTooltip(label).hitTestable();
  if (button.evaluate().isNotEmpty) {
    await tester.tap(button);
    return;
  }
  final l10n = AppLocalizations.of(
    tester.element(find.byType(ReaderToolbar).first),
  );
  await tester.tap(find.byTooltip(l10n.readingActions).hitTestable());
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).hitTestable().last);
}
