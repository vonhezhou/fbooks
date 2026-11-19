import 'dart:ui' as ui;
import 'dart:convert';

import '../../../support/source_visual_capture.dart';

import 'package:image/image.dart' as raster;

import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(loadSourcePreviewFonts);
  for (final width in [390.0, 800.0, 1280.0]) {
    for (final dark in [false, true]) {
      for (final damaged in [false, true]) {
        testWidgets(
          'semantic border, padding and background paint distinct boxes width=$width dark=$dark damaged=$damaged',
          (tester) async {
            tester.view.physicalSize = Size(width, 820);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final boundary = GlobalKey();
            final bytes = raster.encodePng(
              raster.Image(width: 4, height: 4)
                ..clear(raster.ColorRgb8(0, 255, 0)),
            );
            final imageData = damaged ? 'AQID' : base64Encode(bytes);
            final parsed = parseFlowHtml(
              '<div style="padding:12px;border:4px solid #ff0000;background-color:#0000ff;background-image:url(data:image/png;base64,$imageData)"><p>Alpha one.</p><p>Beta two.</p></div>',
              preserveBlockStyles: true,
            );
            await tester.pumpWidget(
              MaterialApp(
                theme: sourcePreviewTheme(
                  ThemeData(
                    brightness: dark ? Brightness.dark : Brightness.light,
                  ),
                ),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: Scaffold(
                  body: RepaintBoundary(
                    key: boundary,
                    child: FlowChapterRenderer(
                      chapter: FlowChapter(
                        index: 0,
                        title: 'Boxes',
                        text: parsed.text,
                        blocks: parsed.blocks,
                      ),
                      initialPosition: const TextOffsetLocator(
                        chapterIndex: 0,
                        offset: 0,
                      ),
                      preferences: TextReadingPreferences(
                        appearance: dark
                            ? TextReadingAppearance.dark
                            : TextReadingAppearance.light,
                      ),
                      onPositionChanged: (_) {},
                      onChapterSelected: (_) {},
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            final box = find.byWidgetPredicate(
              (w) =>
                  w is Container &&
                  w.decoration is BoxDecoration &&
                  (w.decoration! as BoxDecoration).color ==
                      const Color(0xff0000ff),
            );
            await tester.runAsync(
              () => precacheImage(
                MemoryImage(parsed.blocks.single.background!.bytes),
                tester.element(box),
                onError: (_, _) {},
              ),
            );
            await tester.pumpAndSettle();
            final rect = tester.getRect(box);
            final paragraph = tester
                .renderObjectList<RenderParagraph>(find.byType(RichText))
                .firstWhere((p) => p.text.toPlainText().contains('Alpha one.'));
            expect(
              paragraph.localToGlobal(Offset.zero) - rect.topLeft,
              const Offset(16, 16),
            );
            final image = await tester.runAsync(
              () =>
                  (boundary.currentContext!.findRenderObject()!
                          as RenderRepaintBoundary)
                      .toImage(pixelRatio: 1),
            );
            final pixels = (await tester.runAsync(
              () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
            ))!;
            Color pixel(double x, double y) {
              final offset = (y.floor() * image!.width + x.floor()) * 4;
              return Color.fromARGB(
                pixels.getUint8(offset + 3),
                pixels.getUint8(offset),
                pixels.getUint8(offset + 1),
                pixels.getUint8(offset + 2),
              );
            }

            expect(pixel(rect.left + 1, rect.top + 1), const Color(0xffff0000));
            expect(
              pixel(rect.left + 5, rect.top + 5),
              damaged
                  ? const Color(0xff0000ff)
                  : dark
                  ? const Color(0xff005000)
                  : const Color(0xff00ff00),
            );
            await captureSourcePreview(
              tester,
              boundary,
              '/tmp/fbooks-semantic-box-${width.toInt()}-$dark-$damaged.png',
            );
            image!.dispose();
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }

  testWidgets('computed zero border never becomes a Flutter hairline', (
    tester,
  ) async {
    final parsed = parseFlowHtml(
      '<div style="border:12px none red"><p style="padding:8px;border:inherit;border-style:solid">Text</p></div>',
      preserveBlockStyles: true,
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: FlowChapterRenderer(
            chapter: FlowChapter(
              index: 0,
              title: 'Zero',
              text: parsed.text,
              blocks: parsed.blocks,
            ),
            initialPosition: const TextOffsetLocator(
              chapterIndex: 0,
              offset: 0,
            ),
            preferences: TextReadingPreferences.defaults,
            onPositionChanged: (_) {},
            onChapterSelected: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final borders = tester
        .widgetList<Container>(find.byType(Container))
        .map((w) => w.decoration)
        .whereType<BoxDecoration>()
        .map((d) => d.border)
        .whereType<Border>();
    expect(borders, isNotEmpty);
    expect(
      borders.every(
        (border) =>
            border.top.style == BorderStyle.none && border.top.width == 0,
      ),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });
}
