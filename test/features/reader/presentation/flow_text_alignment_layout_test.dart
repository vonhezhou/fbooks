import 'package:fbooks/app/theme.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/source_visual_capture.dart';

void main() {
  setUpAll(loadSourcePreviewFonts);
  for (final width in [390.0, 800.0, 1280.0]) {
    for (final dark in [false, true]) {
      testWidgets(
        'physical left/right, logical edges and user alignment width=$width dark=$dark',
        (tester) async {
          tester.view.physicalSize = Size(width, 820);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final parsed = parseFlowHtml(
            '<div style="text-align:center">'
            '<p dir="rtl" style="text-align:left">Left</p>'
            '<p dir="rtl" style="text-align:right">Right</p>'
            '<p dir="rtl" style="text-align:start">Start</p>'
            '<p dir="rtl" style="text-align:end">End</p>'
            '<p dir="rtl" style="text-align:initial">Initial</p>'
            '<p dir="rtl" style="text-align:unset">Unset</p>'
            '<p dir="rtl" align="RIGHT">Hint</p>'
            '<p dir="rtl" style="text-align:left;text-align:bogus">Invalid</p>'
            '<p dir="ltr" style="text-align:left">LtrLeft</p>'
            '<p dir="ltr" style="text-align:right">LtrRight</p>'
            '<p style="text-align:start">Auto</p></div>',
            preserveBlockStyles: true,
          );
          final chapter = FlowChapter(
            index: 0,
            title: 'Text alignment',
            text: parsed.text,
            blocks: parsed.blocks,
          );
          Future<void> pump(bool center) async {
            await tester.pumpWidget(
              MaterialApp(
                theme: sourcePreviewTheme(
                  buildFbooksTheme(dark ? Brightness.dark : Brightness.light),
                ),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: RepaintBoundary(
                  key: const Key('alignment-preview'),
                  child: Scaffold(
                    body: FlowChapterRenderer(
                      chapter: chapter,
                      initialPosition: const TextOffsetLocator(
                        chapterIndex: 0,
                        offset: 0,
                      ),
                      preferences: TextReadingPreferences(
                        fontSize: 18,
                        alignment: center
                            ? TextReadingAlignment.center
                            : TextReadingAlignment.inherit,
                        direction: dark
                            ? FlowReadingDirection.rightToLeft
                            : FlowReadingDirection.leftToRight,
                        appearance: dark
                            ? TextReadingAppearance.dark
                            : TextReadingAppearance.light,
                      ),
                      onPositionChanged: (_) {},
                      onPaginationChanged: (_) {},
                      onChapterSelected: (_) {},
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
          }

          Rect rect(String word) {
            final p = tester
                .renderObjectList<RenderParagraph>(find.byType(RichText))
                .firstWhere((p) => p.text.toPlainText().contains(word));
            final start = p.text.toPlainText().indexOf(word);
            final box = p
                .getBoxesForSelection(
                  TextSelection(
                    baseOffset: start,
                    extentOffset: start + word.length,
                  ),
                )
                .single
                .toRect();
            return box.shift(p.localToGlobal(Offset.zero));
          }

          await pump(false);
          expect(rect('Left').left, closeTo(24, .1));
          expect(rect('Right').right, closeTo(width - 24, .1));
          expect(rect('Start').right, closeTo(width - 24, .1));
          expect(rect('End').left, closeTo(24, .1));
          expect(rect('Initial').right, closeTo(width - 24, .1));
          expect(rect('Unset').center.dx, closeTo(width / 2, .1));
          expect(rect('Hint').right, closeTo(width - 24, .1));
          expect(rect('Invalid').left, closeTo(24, .1));
          expect(rect('LtrLeft').left, closeTo(24, .1));
          expect(rect('LtrRight').right, closeTo(width - 24, .1));
          expect(
            dark ? rect('Auto').right : rect('Auto').left,
            closeTo(dark ? width - 24 : 24, .1),
          );
          await captureSourcePreview(
            tester,
            const Key('alignment-preview'),
            '/tmp/fbooks-text-alignment-${width.toInt()}-$dark.png',
          );
          await pump(true);
          for (final word in [
            'Left',
            'Right',
            'Start',
            'End',
            'Initial',
            'Unset',
            'Hint',
            'Invalid',
            'LtrLeft',
            'LtrRight',
            'Auto',
          ]) {
            expect(rect(word).center.dx, closeTo(width / 2, .1), reason: word);
          }
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      );
    }
  }
}
