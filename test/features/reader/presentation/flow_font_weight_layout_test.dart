import 'dart:io';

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
        'inline styles keep resets, marker inheritance and canonical reflow width=$width dark=$dark',
        (tester) async {
          tester.view.physicalSize = Size(width, 820);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final source =
              '<h2 style="font-style:italic;text-decoration:overline">Heading <span style="font:101.6\\Q/3e0em SourcePreview,serif;font-weight:100.;text-decoration:none">Normal</span> <strong>Heavy</strong></h2>'
              '<p style="font:italic 5e2 1e2px/1.2e2% SourcePreview,serif;font-weight:bold\u00a0;font-weight:5e2!\\69 mportant;font-weight:600;text-decoration:underline">Alpha <span style="font-weight:100;font-style:normal;text-decoration:none">thin</span> <span style="font-weight:600;font-style:unset;text-decoration-line:line-through">semi</span> Omega.</p>'
              '<ol style="font:6e2 oblique 1e2px SourcePreview,serif;text-decoration:underline"><li><span style="font-weight:normal;font-style:normal">Normal item</span></li></ol>'
              '<table style="font-style:italic"><tr><th style="text-decoration:overline line-through">Header</th><td style="font-weight:300;font-style:initial"><u style="text-decoration:none">Cell</u></td></tr></table>'
              '${List.generate(60, (i) => '<p>Tail $i. ${'A long paragraph keeps stable positions across font changes. ' * 3}</p>').join()}';
          final parsed = parseFlowHtml(
            source,
            preserveBlockStyles: true,
            listMarkerMode: FlowListMarkerMode.decoration,
          );
          final chapter = FlowChapter(
            index: 0,
            title: 'Inline styles',
            text: parsed.text,
            blocks: parsed.blocks,
          );
          final index = FlowTextIndex(chapter);
          var position = const TextOffsetLocator(chapterIndex: 0, offset: 0);
          FlowPagination? pages;
          TextOffsetLocator? selected;
          String? quote;
          Future<void> pump(double fontSize) async {
            await tester.pumpWidget(
              MaterialApp(
                theme: sourcePreviewTheme(
                  buildFbooksTheme(dark ? Brightness.dark : Brightness.light),
                ),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: RepaintBoundary(
                  key: const Key('weight-preview'),
                  child: Scaffold(
                    body: FlowChapterRenderer(
                      chapter: chapter,
                      initialPosition: position,
                      preferences: TextReadingPreferences(
                        fontSize: fontSize,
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
          FontWeight? weight(String paragraphText, String token) {
            final p = paragraph(paragraphText);
            return p.text
                .getSpanForPosition(
                  TextPosition(offset: p.text.toPlainText().indexOf(token)),
                )!
                .style
                ?.fontWeight;
          }

          FontStyle? style(String paragraphText, String token) {
            final p = paragraph(paragraphText);
            return p.text
                .getSpanForPosition(
                  TextPosition(offset: p.text.toPlainText().indexOf(token)),
                )!
                .style
                ?.fontStyle;
          }

          TextDecoration? decoration(String paragraphText, String token) {
            final p = paragraph(paragraphText);
            return p.text
                .getSpanForPosition(
                  TextPosition(offset: p.text.toPlainText().indexOf(token)),
                )!
                .style
                ?.decoration;
          }

          Offset point(String word, bool end) {
            final p = paragraph('Alpha');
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
          expect(
            paragraph('Alpha').text
                .getSpanForPosition(
                  TextPosition(
                    offset: paragraph('Alpha').text
                        .toPlainText()
                        .indexOf('Alpha'),
                  ),
                )!
                .style!
                .fontSize,
            18,
          );
          expect(style('Heading', 'Heading'), FontStyle.italic);
          expect(style('Heading', 'Normal'), FontStyle.normal);
          expect(style('Heading', 'Heavy'), FontStyle.italic);
          expect(style('Alpha', 'Alpha'), FontStyle.italic);
          expect(style('Alpha', 'thin'), FontStyle.normal);
          expect(style('Alpha', 'semi'), FontStyle.italic);
          expect(style('Normal item', 'Normal'), FontStyle.normal);
          expect(style('Header', 'Header'), FontStyle.italic);
          expect(style('Cell', 'Cell'), FontStyle.normal);
          expect(decoration('Heading', 'Heading'), TextDecoration.overline);
          expect(decoration('Heading', 'Normal'), TextDecoration.overline);
          expect(decoration('Alpha', 'Alpha'), TextDecoration.underline);
          expect(decoration('Alpha', 'thin'), TextDecoration.underline);
          expect(
            decoration('Alpha', 'semi'),
            TextDecoration.combine([
              TextDecoration.underline,
              TextDecoration.lineThrough,
            ]),
          );
          expect(decoration('Normal item', 'Normal'), TextDecoration.underline);
          expect(
            decoration('Header', 'Header'),
            TextDecoration.combine([
              TextDecoration.overline,
              TextDecoration.lineThrough,
            ]),
          );
          expect(decoration('Cell', 'Cell'), TextDecoration.none);
          expect(weight('Heading', 'Heading'), FontWeight.w700);
          expect(weight('Heading', 'Normal'), FontWeight.w400);
          if (Platform.environment['FBOOKS_VISUAL_BOLD_FONT'] != null) {
            final p = paragraph('Heading');
            final start = p.text.toPlainText().indexOf('Normal');
            final span = p.text.getSpanForPosition(
              TextPosition(offset: start),
            )!;
            final actual = p
                .getBoxesForSelection(
                  TextSelection(baseOffset: start, extentOffset: start + 6),
                )
                .first
                .toRect();
            final bold = TextPainter(
              text: TextSpan(
                text: 'Normal',
                style: span.style!.copyWith(fontWeight: FontWeight.w700),
              ),
              textDirection: p.textDirection,
            )..layout();
            expect(actual.width, lessThan(bold.width));
            bold.dispose();
          }

          expect(weight('Heading', 'Heavy'), FontWeight.w900);
          expect(weight('Alpha', 'Alpha'), FontWeight.w500);
          expect(weight('Alpha', 'thin'), FontWeight.w100);
          expect(weight('Alpha', 'semi'), FontWeight.w600);
          expect(weight('Normal item', 'Normal'), FontWeight.w400);
          expect(weight('Header', 'Header'), FontWeight.w700);
          expect(weight('Cell', 'Cell'), FontWeight.w300);
          final marker = tester
              .renderObjectList<RenderParagraph>(find.byType(RichText))
              .singleWhere((p) => p.text.toPlainText() == '1. ');
          expect(
            marker.text
                .getSpanForPosition(const TextPosition(offset: 0))!
                .style
                ?.fontWeight,
            FontWeight.w600,
          );
          expect(
            marker.text
                .getSpanForPosition(const TextPosition(offset: 0))!
                .style
                ?.fontStyle,
            FontStyle.italic,
          );
          final markerRect = marker.localToGlobal(Offset.zero) & marker.size;
          expect(
            marker.text
                    .getSpanForPosition(const TextPosition(offset: 0))!
                    .style
                    ?.decoration ??
                TextDecoration.none,
            TextDecoration.none,
          );
          expect(markerRect.left, greaterThanOrEqualTo(24 - .01));
          expect(markerRect.right, lessThanOrEqualTo(width - 24 + .01));
          await captureSourcePreview(
            tester,
            const Key('weight-preview'),
            '/tmp/fbooks-inline-decoration-${width.toInt()}-$dark.png',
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
          expect(FlowTextIndex.normalize(quote!), 'AlphathinsemiOmega');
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
