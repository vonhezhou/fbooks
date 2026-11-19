import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/app/theme.dart';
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
  setUpAll(loadSourcePreviewFonts);
  const source = '''<p>Before list</p><ol><li>Alpha one.
    <ul><li>Beta two.<ol><li>Deep three.</li></ol></li></ul></li>
    <li>Gamma four.</li></ol>
    <ol dir="rtl" type="a"><li>مرحبا بالعالم<ul><li>Nested RTL</li></ul></li></ol>
    <ol style="margin-block:8px;padding-inline-start:0;list-style-position:inside">
    <li>Author inside</li></ol><p>After list</p>''';
  for (final width in [390.0, 800.0, 1280.0]) {
    for (final dark in [false, true]) {
      testWidgets(
        'nested list boxes keep canonical cross-level selection width=$width dark=$dark',
        (tester) async {
          tester.view.physicalSize = Size(width, 820);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final parsed = parseFlowHtml(
            source,
            preserveBlockStyles: true,
            listMarkerMode: FlowListMarkerMode.decoration,
          );
          final chapter = FlowChapter(
            index: 0,
            title: 'List boxes',
            text: parsed.text,
            blocks: parsed.blocks,
          );
          final index = FlowTextIndex(chapter);
          final previous = parseFlowHtml(
            source,
            listMarkerMode: FlowListMarkerMode.decoration,
          );
          expect(
            index.revision,
            FlowTextIndex(
              FlowChapter(
                index: 0,
                title: chapter.title,
                text: previous.text,
                blocks: previous.blocks,
              ),
            ).revision,
          );
          TextOffsetLocator? selected;
          String? quote;
          await tester.pumpWidget(
            MaterialApp(
              theme: sourcePreviewTheme(
                buildFbooksTheme(dark ? Brightness.dark : Brightness.light),
              ),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: RepaintBoundary(
                key: const Key('list-box-preview'),
                child: Scaffold(
                  body: FlowChapterRenderer(
                    chapter: chapter,
                    initialPosition: const TextOffsetLocator(
                      chapterIndex: 0,
                      offset: 0,
                    ),
                    preferences: TextReadingPreferences(
                      appearance: dark
                          ? TextReadingAppearance.dark
                          : TextReadingAppearance.light,
                      direction: dark
                          ? FlowReadingDirection.rightToLeft
                          : FlowReadingDirection.leftToRight,
                    ),
                    onPositionChanged: (_) {},
                    onChapterSelected: (_) {},
                    onAnnotate: (locator, text, _) async {
                      selected = locator;
                      quote = text;
                    },
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          RenderParagraph paragraph(String text) => tester
              .renderObjectList<RenderParagraph>(find.byType(RichText))
              .singleWhere((p) => p.text.toPlainText().contains(text));
          Offset point(String word, bool end) {
            final p = paragraph(word);
            final start = p.text.toPlainText().indexOf(word);
            final selectionBox = p
                .getBoxesForSelection(
                  TextSelection(
                    baseOffset: start,
                    extentOffset: start + word.length,
                  ),
                )
                .first;
            final box = selectionBox.toRect();
            final right = end == (selectionBox.direction == TextDirection.ltr);
            return p.localToGlobal(
              Offset(right ? box.right - .1 : box.left + .1, box.center.dy),
            );
          }

          expect(point('After list', true).dy, lessThan(812));
          expect(tester.takeException(), isNull);
          await captureSourcePreview(
            tester,
            const Key('list-box-preview'),
            '/tmp/fbooks-list-box-${width.toInt()}-$dark.png',
          );
          for (final (from, to, expected) in [
            ('Alpha', 'Gamma', 'Alphaone.Betatwo.Deepthree.Gamma'),
            ('مرحبا', 'Nested', 'مرحبابالعالمNested'),
          ]) {
            for (final reverse in [false, true]) {
              selected = null;
              quote = null;
              await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
              final gesture = await tester.startGesture(
                point(reverse ? to : from, reverse),
                kind: PointerDeviceKind.mouse,
              );
              await gesture.moveTo(point(reverse ? from : to, !reverse));
              await gesture.up();
              await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
              await tester.pumpAndSettle();
              final area = find.byType(SelectionArea);
              final state = tester.state<SelectionAreaState>(area);
              final menu =
                  tester.widget<SelectionArea>(area).contextMenuBuilder!(
                    tester.element(area),
                    state.selectableRegion,
                  ) as AdaptiveTextSelectionToolbar;
              menu.buttonItems!
                  .firstWhere((item) => item.label == 'Highlight')
                  .onPressed!();
              await tester.pumpAndSettle();
              expect(
                selected,
                isNotNull,
                reason: '$from->$to reverse=$reverse',
              );
              expect(
                index.validate(selected!.textRange!),
                TextRangeStatus.resolved,
              );
              expect(
                selected!.textRange!.start,
                index.text.indexOf(FlowTextIndex.normalize(from)),
              );
              expect(FlowTextIndex.normalize(quote!), expected);
              expect(tester.takeException(), isNull);
            }
          }
        },
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      );
    }
  }
}
