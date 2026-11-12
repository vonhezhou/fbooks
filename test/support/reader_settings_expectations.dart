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
  expect(fields.take(3).map((field) => field.label), [
    l10n.readingMode,
    l10n.doublePageSpread,
    l10n.readerBackground,
  ]);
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
