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
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final kind in ['EPUB', 'semantic', 'TXT']) {
    testWidgets(
      '$kind RTL text preserves real selection and explicit LTR runs',
      (tester) async {
        const arabic = 'القراءة العربية تحفظ موضع النص بدقة';
        const english = 'English LTR sentence.';
        const source = '<p dir="rtl">$arabic</p><p dir="ltr">$english</p>';
        final parsed = parseFlowHtml(source);
        TextOffsetLocator? selected;
        String? quote;
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: FlowChapterRenderer(
                chapter: FlowChapter(
                  index: 0,
                  title: 'RTL',
                  text: kind == 'TXT' ? arabic : parsed.text,
                  blocks: kind == 'semantic' ? parsed.blocks : const [],
                  transitionalHtml: kind == 'EPUB' ? source : null,
                ),
                initialPosition: const TextOffsetLocator(
                  chapterIndex: 0,
                  offset: 0,
                ),
                preferences: TextReadingPreferences(
                  direction: kind == 'TXT'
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
        );
        await tester.pumpAndSettle();
        final paragraphs = tester.renderObjectList<RenderParagraph>(
          find.byType(RichText),
        );
        final paragraph = paragraphs.firstWhere(
          (p) => p.text.toPlainText().contains(arabic),
        );
        expect(paragraph.textDirection, TextDirection.rtl);
        if (kind != 'TXT') {
          expect(
            paragraphs
                .firstWhere((p) => p.text.toPlainText().contains(english))
                .textDirection,
            TextDirection.ltr,
          );
        }
        const word = 'القراءة';
        final start = paragraph.text.toPlainText().indexOf(word);
        final box = paragraph
            .getBoxesForSelection(
              TextSelection(
                baseOffset: start,
                extentOffset: start + word.length,
              ),
            )
            .first;
        final rect = box.toRect();
        final from = paragraph.localToGlobal(
          Offset(rect.right - .1, rect.center.dy),
        );
        final to = paragraph.localToGlobal(
          Offset(rect.left + .1, rect.center.dy),
        );
        final gesture = await tester.startGesture(
          from,
          kind: PointerDeviceKind.mouse,
        );
        await gesture.moveTo(to);
        await gesture.up();
        await tester.pumpAndSettle();
        await tester.tapAt(
          paragraph.localToGlobal(rect.center),
          kind: PointerDeviceKind.mouse,
          buttons: kSecondaryMouseButton,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Highlight'));
        await tester.pumpAndSettle();
        expect(selected!.textRange!.start, 0);
        expect(quote, word);
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );
  }
}
