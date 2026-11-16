import 'package:fbooks/application/reader/flow_formula_codec.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/data/reader/mathml_formula.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

import '../../../support/mathml_fixture.dart';

void main() {
  for (final epub in [false, true]) {
    testWidgets(
      'real selection near ${epub ? 'EPUB' : 'semantic'} formulas retains the canonical range',
      (tester) async {
        final source = mathMlArticle();
        final parsed = parseFlowHtml(source);
        final document = html.parse(source);
        for (final root in document.querySelectorAll('math')) {
          root.replaceWith(
            dom.Element.tag(flowFormulaTag)
              ..attributes.addAll(encodeFlowFormula(parseMathMlFormula(root))),
          );
        }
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
                  title: 'Math',
                  text: parsed.text,
                  blocks: epub ? const [] : parsed.blocks,
                  transitionalHtml: epub ? document.outerHtml : null,
                ),
                initialPosition: const TextOffsetLocator(
                  chapterIndex: 0,
                  offset: 0,
                ),
                preferences: const TextReadingPreferences(),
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
        final paragraph = tester
            .renderObjectList<RenderParagraph>(find.byType(RichText))
            .firstWhere(
              (p) => p.text.toPlainText().contains('Stable selection'),
            );
        final start = paragraph.text.toPlainText().indexOf('Stable');
        final box = paragraph
            .getBoxesForSelection(
              TextSelection(baseOffset: start, extentOffset: start + 6),
            )
            .single;
        await tester.tapAt(
          paragraph.localToGlobal(box.toRect().center),
          kind: PointerDeviceKind.mouse,
          buttons: kSecondaryMouseButton,
        );
        await tester.pumpAndSettle();
        final listeners = tester
            .widgetList<SelectionListener>(find.byType(SelectionListener))
            .where((w) => w.selectionNotifier.registered)
            .map((w) => '${w.selectionNotifier.selection.range}')
            .toList();
        await tester.tap(find.text('Highlight'));
        await tester.pumpAndSettle();
        expect(selected, isNotNull, reason: listeners.toString());
        expect(quote, 'Stable');
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );
  }
}
