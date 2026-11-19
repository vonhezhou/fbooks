import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/source_visual_capture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadSourcePreviewFonts);
  for (final width in [390.0, 800.0, 1280.0]) {
    for (final dark in [false, true]) {
      testWidgets(
        'assessed supports renders and preserves cross-list ranges $width dark=$dark',
        (tester) async {
          tester.view.physicalSize = Size(width, 720);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final background = dark ? '#27313b' : '#eef4ff';
          const body =
              '<p>Before</p><ol style="list-style-type:Named"><li class="entry" data-role="urn:entry]#fake.fake">Alpha</li><li class="entry" data-role="urn:entry]#fake.fake">Beta</li></ol><p>After</p>';
          final parsed = parseFlowHtml(
            '''<style>
          @counter-style Named {system:cyclic;symbols:"BASE";suffix:")";}
          @supports (font-weight:700.0) and (padding-inline-start:40px) and (list-style-type:Named) and (text-align:start) and (direction:rtl) and (text-decoration-line:underline) and (background-size:contain) and (background-position:25% 75%) and (background-image:URL(probe.png)) and (background:url(probe.png) center/contain no-repeat scroll padding-box border-box) and (not future-tech(url(probe.png))) and (not (future url(probe.png))) and selector(li/**/[data-role="urn:entry]#fake.fake"]:FIRST-CHILD) {
            @media screen {
              @counter-style Named {system:cyclic;symbols:"YES";suffix:")";}
              ol{padding-inline-start:40px;border:6px groove #557799;background:$background}
              li/**/[data-role="urn:entry]#fake.fake"]:FIRST-CHILD, li/**/[data-role="urn:entry]#fake.fake"]:LAST-CHILD{font-weight:bold;font-style:italic;text-decoration-line:underline}
            }
          }
          @supports (display:grid) {@counter-style Named {symbols:"BAD";}}
          @supports (font-weight:bold)or(font-style:italic) {@counter-style Named{symbols:"BAD";}}
          </style>$body''',
            preserveBlockStyles: true,
            listMarkerMode: FlowListMarkerMode.decoration,
          );
          final old = parseFlowHtml(
            body,
            listMarkerMode: FlowListMarkerMode.decoration,
          );
          final chapter = FlowChapter(
            index: 0,
            title: 'Supports reader',
            text: parsed.text,
            blocks: parsed.blocks,
          );
          final index = FlowTextIndex(chapter);
          final oldIndex = FlowTextIndex(
            FlowChapter(
              index: 0,
              title: chapter.title,
              text: old.text,
              blocks: old.blocks,
            ),
          );
          expect(index.text, oldIndex.text);
          expect(index.revision, oldIndex.revision);
          var position = const TextOffsetLocator(chapterIndex: 0, offset: 0);
          TextOffsetLocator? selected;
          String? quote;
          Future<void> pump(double font) async {
            await tester.pumpWidget(
              MaterialApp(
                theme: sourcePreviewTheme(
                  buildFbooksTheme(dark ? Brightness.dark : Brightness.light),
                ),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: RepaintBoundary(
                  key: const Key('supports-preview'),
                  child: Scaffold(
                    body: FlowChapterRenderer(
                      chapter: chapter,
                      initialPosition: position,
                      preferences: TextReadingPreferences(
                        fontSize: font,
                        appearance: dark
                            ? TextReadingAppearance.dark
                            : TextReadingAppearance.light,
                        direction: dark
                            ? FlowReadingDirection.rightToLeft
                            : FlowReadingDirection.leftToRight,
                      ),
                      onPositionChanged: (value) => position = value,
                      onPaginationChanged: (_) {},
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

          await pump(18);
          final paragraphs = tester.renderObjectList<RenderParagraph>(
            find.byType(RichText),
          );
          expect(
            paragraphs.where((p) => p.text.toPlainText().contains('YES)')),
            hasLength(2),
          );
          expect(
            paragraphs.any(
              (p) =>
                  p.text.toPlainText().contains('BASE)') ||
                  p.text.toPlainText().contains('BAD'),
            ),
            isFalse,
          );
          final alpha = paragraphs.singleWhere(
            (p) => p.text.toPlainText().contains('Alpha'),
          );
          expect(
            alpha.text
                .getSpanForPosition(
                  TextPosition(
                    offset: alpha.text.toPlainText().indexOf('Alpha'),
                  ),
                )
                ?.style
                ?.decoration
                ?.contains(TextDecoration.underline),
            isTrue,
          );
          await captureSourcePreview(
            tester,
            const Key('supports-preview'),
            '/tmp/fbooks-supports-reader-$width-$dark.png',
          );
          Rect word(String text) {
            final p = tester
                .renderObjectList<RenderParagraph>(find.byType(RichText))
                .singleWhere((p) => p.text.toPlainText().contains(text));
            final start = p.text.toPlainText().indexOf(text);
            return p
                .getBoxesForSelection(
                  TextSelection(
                    baseOffset: start,
                    extentOffset: start + text.length,
                  ),
                )
                .map((b) => b.toRect().shift(p.localToGlobal(Offset.zero)))
                .reduce((a, b) => a.expandToInclude(b));
          }

          for (final reverse in [false, true]) {
            selected = null;
            quote = null;
            final start = word(reverse ? 'Beta' : 'Alpha');
            final end = word(reverse ? 'Alpha' : 'Beta');
            await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
            final gesture = await tester.startGesture(
              Offset(
                reverse ? start.right - .1 : start.left + .1,
                start.center.dy,
              ),
              kind: PointerDeviceKind.mouse,
            );
            await gesture.moveTo(
              Offset(reverse ? end.left + .1 : end.right - .1, end.center.dy),
            );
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
            expect(selected, isNotNull, reason: 'reverse=$reverse');
            expect(
              index.validate(selected!.textRange!),
              TextRangeStatus.resolved,
            );
            expect(
              oldIndex.validate(selected!.textRange!),
              TextRangeStatus.resolved,
            );
            expect(FlowTextIndex.normalize(quote!), 'AlphaBeta');
            expect(selected!.textRange!.start, index.text.indexOf('Alpha'));
            expect(selected!.textRange!.end, index.text.indexOf('Alpha') + 9);
          }
          await pump(24);
          expect(index.validate(position.textRange!), TextRangeStatus.resolved);
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      );
    }
  }
}
