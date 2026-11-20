import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/source_visual_capture.dart';

void main() {
  setUpAll(loadSourcePreviewFonts);
  for (final width in [390.0, 800.0, 1280.0]) {
    for (final dark in [false, true]) {
      testWidgets(
        'caption logical alignment author direction selection and reflow width=$width dark=$dark',
        (tester) async {
          tester.view.physicalSize = Size(width, 820);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final source =
              '<table><caption dir="rtl" style="text-align:start">Right אבג 12.</caption><col style="width:300px"><tr><th>First cell</th></tr></table>'
              '<table dir="rtl" style="text-align:right"><caption dir="ltr">Center Alpha Omega.</caption><col style="width:300px"><tr><th>Second cell</th></tr></table>'
              '<table><caption dir="rtl" style="text-align:end">Left אבג 34.</caption><tr><td>Third cell</td></tr></table>'
              '${List.generate(60, (i) => '<p>Tail $i. ${'Caption positions stay stable across layout changes. ' * 3}</p>').join()}';
          final parsed = parseFlowHtml(source, preserveBlockStyles: true);
          final chapter = FlowChapter(
            index: 0,
            title: 'Captions',
            text: parsed.text,
            blocks: parsed.blocks,
          );
          final index = FlowTextIndex(chapter);
          var position = const TextOffsetLocator(chapterIndex: 0, offset: 0);
          FlowPagination? pages;
          TextOffsetLocator? selected;
          String? quote;
          Future<void> pump(double size) async {
            await tester.pumpWidget(
              MaterialApp(
                theme: sourcePreviewTheme(
                  buildFbooksTheme(dark ? Brightness.dark : Brightness.light),
                ),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: RepaintBoundary(
                  key: const Key('caption-preview'),
                  child: Scaffold(
                    body: FlowChapterRenderer(
                      chapter: chapter,
                      initialPosition: position,
                      preferences: TextReadingPreferences(
                        fontSize: size,
                        direction: dark
                            ? FlowReadingDirection.rightToLeft
                            : FlowReadingDirection.leftToRight,
                        appearance: dark
                            ? TextReadingAppearance.dark
                            : TextReadingAppearance.light,
                      ),
                      onPositionChanged: (value) => position = value,
                      onPaginationChanged: (value) => pages = value,
                      onChapterSelected: (_) {},
                      onAnnotate: (value, text, _) async {
                        selected = value;
                        quote = text;
                      },
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
          }

          RenderParagraph paragraph(String text) => tester
              .renderObjectList<RenderParagraph>(find.byType(RichText))
              .firstWhere((p) => p.text.toPlainText().contains(text));
          Rect bounds(RenderParagraph p) => p
              .getBoxesForSelection(
                TextSelection(
                  baseOffset: 0,
                  extentOffset: p.text.toPlainText().length,
                ),
              )
              .map((b) => b.toRect())
              .reduce((a, b) => a.expandToInclude(b));
          Offset point(String word, bool end) {
            final p = paragraph('Center');
            final start = p.text.toPlainText().indexOf(word);
            final box = p
                .getBoxesForSelection(
                  TextSelection(
                    baseOffset: start,
                    extentOffset: start + word.length,
                  ),
                )
                .first
                .toRect();
            return p.localToGlobal(
              Offset(end ? box.right - .1 : box.left + .1, box.center.dy),
            );
          }

          await pump(18);
          expect(paragraph('Right').textDirection, TextDirection.rtl);
          for (final text in ['First cell', 'Second cell']) {
            expect(
              paragraph(text).size.width,
              greaterThan(bounds(paragraph(text)).width + 20),
            );
          }
          expect(
            bounds(paragraph('First cell')).center.dx,
            closeTo(paragraph('First cell').size.width / 2, .1),
          );
          expect(
            bounds(paragraph('Second cell')).right,
            closeTo(paragraph('Second cell').size.width, .1),
          );
          expect(paragraph('Center').textDirection, TextDirection.ltr);
          expect(paragraph('Left').textDirection, TextDirection.rtl);
          expect(
            bounds(paragraph('Right')).right,
            closeTo(paragraph('Right').size.width, .1),
          );
          expect(bounds(paragraph('Left')).left, closeTo(0, .1));
          expect(
            bounds(paragraph('Center')).center.dx,
            closeTo(paragraph('Center').size.width / 2, .1),
          );
          await captureSourcePreview(
            tester,
            const Key('caption-preview'),
            '/tmp/fbooks-table-alignment-wide-${width.toInt()}-$dark.png',
          );
          await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
          final gesture = await tester.startGesture(
            point('Alpha', false),
            kind: PointerDeviceKind.mouse,
          );
          await gesture.moveTo(point('Omega', true));
          await gesture.up();
          await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
          await tester.pumpAndSettle();
          final area = find.byType(SelectionArea);
          final state = tester.state<SelectionAreaState>(area);
          final menu = tester.widget<SelectionArea>(area).contextMenuBuilder!(
            tester.element(area),
            state.selectableRegion,
          ) as AdaptiveTextSelectionToolbar;
          menu.buttonItems!
              .firstWhere((item) => item.label == 'Highlight')
              .onPressed!();
          await tester.pumpAndSettle();
          expect(selected, isNotNull);
          expect(
            index.validate(selected!.textRange!),
            TextRangeStatus.resolved,
          );
          expect(FlowTextIndex.normalize(quote!), 'AlphaOmega');
          expect(selected!.textRange!.start, index.text.indexOf('Alpha'));
          expect(pages!.pageCount, greaterThan(1));
          pages!.onPageSelected(1);
          await tester.pumpAndSettle();
          final before = position.textRange!;
          await pump(24);
          expect(position.textRange!.start, before.start);
          expect(position.textRange!.revision, before.revision);
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      );
    }
  }
}
