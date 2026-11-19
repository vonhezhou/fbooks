import 'dart:convert';

import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/reader/presentation/flow_text_selection.dart';
import 'package:fbooks/features/reader/presentation/reader_html_list_image.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:flutter_test/flutter_test.dart';

const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAIAAAADCAYAAAC56t6BAAAAEUlEQVR4nGNwTOn5D8IMGAwAqiUNIaGw7yQAAAAASUVORK5CYII=';

void main() {
  for (final position in ['inside', 'outside']) {
    for (final direction in ['ltr', 'rtl']) {
      testWidgets('local $position list image respects $direction and wrapping', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 240,
                child: Html(
                  data:
                      '<ol style="list-style-image:url(data:image/png;base64,$_png);list-style-position:$position;direction:$direction"><li>Long first item wraps across several lines in this narrow list</li><li>Second item<ol><li>Nested item</li></ol></li></ol>',
                  extensions: const [ReaderHtmlListImageExtension()],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final image = find.byType(Image).first;
        expect(tester.widget<Image>(image).image, isA<MemoryImage>());
        final text = find
            .byWidgetPredicate(
              (w) =>
                  w is RichText && w.text.toPlainText().contains('Long first'),
            )
            .last;
        final paragraph = tester.renderObject<RenderParagraph>(text);
        final raw = paragraph.text.toPlainText();
        final offset = raw.indexOf('Long first');
        final glyph = paragraph
            .getBoxesForSelection(
              TextSelection(baseOffset: offset, extentOffset: offset + 1),
            )
            .first;
        final origin = paragraph.localToGlobal(Offset.zero);
        final marker = tester.getRect(image);
        expect(marker.left, greaterThanOrEqualTo(0));
        expect(marker.right, lessThanOrEqualTo(240));
        if (direction == 'ltr') {
          expect(marker.right, lessThanOrEqualTo(origin.dx + glyph.left));
        } else {
          expect(marker.left, greaterThanOrEqualTo(origin.dx + glyph.right));
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final uri in [
    'https://invalid.example/list.png',
    'file:///tmp/list.png',
    'data:image/svg+xml;base64,PHN2Zy8+',
    'data:image/png;base64,!!!',
  ]) {
    testWidgets('invalid list resource falls back without network $uri', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Html(
              data:
                  '<ol style="list-style-image:url($uri)"><li>Readable</li></ol>',
              extensions: const [ReaderHtmlListImageExtension()],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsNothing);
      expect(find.textContaining('1.', findRichText: true), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final damaged in [false, true]) {
    for (final inside in [false, true]) {
      testWidgets('list decoration preserves selection, paging and resize '
          'inside=$inside damaged=$damaged', (tester) async {
        tester.view.physicalSize = const Size(1200, 820);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final paragraphs = List.generate(
          70,
          (i) =>
              'List passage $i. 中文正文和可选范围保持稳定。 '
              'Long list items wrap without moving the source text.',
        );
        final chapter = FlowChapter(
          index: 0,
          title: 'List images',
          text: paragraphs.join(),
          transitionalHtml:
              '<ol start="7" style="list-style-image:url(data:image/png;base64,${damaged ? base64Encode([1, 2, 3]) : _png});list-style-position:${inside ? 'inside' : 'outside'}">${paragraphs.map((p) => '<li>$p</li>').join()}</ol>',
        );
        FlowPagination? pagination;
        TextOffsetLocator? saved;
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: FlowChapterRenderer(
                chapter: chapter,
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
        expect(pagination!.pageCount, greaterThan(3));
        final selection = tester.widget<FlowTextSelection>(
          find.byType(FlowTextSelection),
        );
        final firstRange = selection.resolveRange(0, 12, 'List passage');
        expect(firstRange, isNotNull);
        final viewport = tester.widget<FlowContentViewport>(
          find.byType(FlowContentViewport),
        );
        expect(viewport.textIndex!.textFor(firstRange!), 'List passage');
        pagination!.onPageSelected(2);
        await tester.pumpAndSettle();
        final anchor = saved!;
        expect(anchor.textRange!.start, greaterThan(0));
        for (final size in [const Size(800, 1000), const Size(390, 844)]) {
          tester.view.physicalSize = size;
          await tester.pumpAndSettle();
          expect(saved!.textRange, anchor.textRange);
          expect(saved!.paragraphIndex, anchor.paragraphIndex);
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
