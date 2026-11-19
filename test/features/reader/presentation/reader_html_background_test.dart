import 'dart:convert';

import 'package:fbooks/data/reader/flow_html_content.dart';

import 'dart:ui' as ui;

import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/reader/presentation/flow_text_selection.dart';
import 'package:fbooks/features/reader/presentation/reader_html_background.dart';
import 'package:fbooks/features/reader/presentation/reader_background_image.dart';
import 'package:fbooks/features/reader/presentation/reader_html_list_image.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as raster;

void main() {
  for (final semantic in [false, true]) {
    for (final damaged in [false, true]) {
      testWidgets('background preserves text geometry, paging and canonical '
          'selection damaged=$damaged semantic=$semantic', (tester) async {
        tester.view.physicalSize = const Size(1200, 820);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final bytes = damaged
            ? [1, 2, 3]
            : raster.encodePng(
                raster.Image(width: 8, height: 8)
                  ..clear(raster.ColorRgb8(230, 240, 220)),
              );
        final paragraphs = List.generate(
          70,
          (i) =>
              'Stable passage $i. 中文正文保持定位。 '
              'The decorative background must preserve source coordinates.',
        );
        FlowPagination? pagination;
        TextOffsetLocator? saved;
        List<Rect>? baseline;
        int? pageCount;
        for (final decorated in [false, true]) {
          final content =
              '<div style="${decorated ? 'background-image:url(data:image/png;base64,${base64Encode(bytes)});background-size:cover' : ''}">${paragraphs.map((p) => '<p>$p</p>').join()}</div>';
          await tester.pumpWidget(
            MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: FlowChapterRenderer(
                  chapter: FlowChapter(
                    index: 0,
                    title: 'Backgrounds',
                    text: paragraphs.join(),
                    transitionalHtml: semantic ? null : content,
                    blocks: semantic
                        ? parseFlowHtml(
                            content,
                            preserveBlockStyles: true,
                          ).blocks
                        : const [],
                  ),
                  initialPosition: const TextOffsetLocator(
                    chapterIndex: 0,
                    offset: 0,
                  ),
                  preferences: TextReadingPreferences.defaults,
                  onPositionChanged: (value) => saved = value,
                  onChapterSelected: (_) {},
                  onPaginationChanged: (value) => pagination = value,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final rects = tester
              .renderObjectList<RenderParagraph>(find.byType(RichText))
              .where((p) => p.text.toPlainText().startsWith('Stable passage'))
              .map((p) => p.localToGlobal(Offset.zero) & p.size)
              .toList();
          expect(rects, hasLength(70));
          if (!decorated) {
            baseline = rects;
            pageCount = pagination!.pageCount;
          } else {
            expect(rects, baseline);
            expect(pagination!.pageCount, pageCount);
          }
        }
        final selection = tester.widget<FlowTextSelection>(
          find.byType(FlowTextSelection),
        );
        final range = selection.resolveRange(0, 6, 'Stable');
        expect(range, isNotNull);
        expect(range!.start, 0);
        pagination!.onPageSelected(2);
        await tester.pumpAndSettle();
        final anchor = saved!;
        expect(anchor.textRange!.start, greaterThan(0));
        for (final size in [const Size(800, 1000), const Size(390, 844)]) {
          tester.view.physicalSize = size;
          await tester.pumpAndSettle();
          expect(saved!.textRange, anchor.textRange);
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  for (final dark in [false, true]) {
    for (final (size, repeat, alignment) in [
      ('cover', 'no-repeat', 'center'),
      ('contain', 'no-repeat', 'center'),
      ('auto', 'repeat', 'left top'),
      ('auto', 'no-repeat', 'center'),
      ('auto', 'repeat-x', 'left top'),
      ('auto', 'repeat-y', 'left top'),
      ('auto', 'repeat repeat', 'left top'),
      ('auto', 'repeat no-repeat', 'left top'),
      ('auto', 'no-repeat repeat', 'left top'),
      ('auto', 'no-repeat no-repeat', 'center'),
    ]) {
      testWidgets('background paints padding box and preserves margins '
          '$size $repeat dark=$dark', (tester) async {
        final bytes = raster.encodePng(
          raster.Image(width: 8, height: 8)..clear(raster.ColorRgb8(255, 0, 0)),
        );
        final boundary = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? ThemeData.dark() : ThemeData.light(),
            home: Scaffold(
              body: RepaintBoundary(
                key: boundary,
                child: SizedBox(
                  width: 300,
                  height: 200,
                  child: Html(
                    data:
                        '<div style="width:200px;height:100px;padding:10px;margin:20px;border:4px solid green;background-color:blue;background-image:url(data:image/png;base64,${base64Encode(bytes)});background-size:$size;background-repeat:$repeat;background-position:$alignment">Body</div>',
                    extensions: [ReaderHtmlBackgroundExtension()],
                  ),
                ),
              ),
            ),
          ),
        );
        final paintedBackground = tester.widget<ReaderBackgroundImage>(
          find.byType(ReaderBackgroundImage),
        );
        await tester.runAsync(
          () => precacheImage(
            MemoryImage(paintedBackground.background.bytes),
            tester.element(find.byType(Html)),
          ),
        );
        await tester.pumpAndSettle();
        final box = find.byWidgetPredicate(
          (w) =>
              w is Container &&
              w.decoration is BoxDecoration &&
              (w.decoration! as BoxDecoration).color == const Color(0xff0000ff),
        );
        final rect = tester.getRect(box);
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

        expect(pixel(rect.left + 2, rect.top + 2), const Color(0xff008000));
        expect(pixel(rect.left - 2, rect.top + 10), Colors.transparent);
        final inner = rect.deflate(4);
        expect(
          pixel(inner.left + 1, inner.top + 1),
          size == 'cover' ||
                  repeat != 'no-repeat' && repeat != 'no-repeat no-repeat'
              ? (dark ? const Color(0xff500000) : const Color(0xffff0000))
              : const Color(0xff0000ff),
        );
        expect(
          pixel(inner.center.dx, inner.center.dy),
          const {
                'repeat-x',
                'repeat-y',
                'repeat no-repeat',
                'no-repeat repeat',
              }.contains(repeat)
              ? const Color(0xff0000ff)
              : (dark ? const Color(0xff500000) : const Color(0xffff0000)),
        );
        image!.dispose();
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('broken background keeps layout and list image remains visible', (
    tester,
  ) async {
    final bytes = raster.encodePng(
      raster.Image(width: 4, height: 4)..clear(raster.ColorRgb8(255, 0, 0)),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Html(
            data:
                '<ol style="background-image:url(data:image/png;base64,AQID);list-style-image:url(data:image/png;base64,${base64Encode(bytes)})"><li>Readable list body</li></ol>',
            extensions: [
              ReaderHtmlBackgroundExtension(),
              const ReaderHtmlListImageExtension(),
            ],
          ),
        ),
      ),
    );
    final before = tester.getSize(find.byType(Html));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(Html)), before);
    expect(find.byType(Image), findsOneWidget);
    expect(
      find.textContaining('Readable list body', findRichText: true),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
