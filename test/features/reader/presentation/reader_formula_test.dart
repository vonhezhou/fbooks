import 'package:fbooks/data/reader/mathml_formula.dart';
import 'package:fbooks/features/reader/presentation/reader_formula.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

import '../../../support/mathml_fixture.dart';

void main() {
  testWidgets(
    'fractions, roots, matrices, accents and over/under layouts render with bounded width',
    (tester) async {
      for (final source in [
        mathMlFixture,
        '<math><menclose notation="radical"><mi>x</mi></menclose><menclose notation="top"><mi>y</mi></menclose><menclose notation="bottom"><mi>z</mi></menclose></math>',
        '<math><mfenced><mtable><mtr><mtd><mi>a</mi></mtd><mtd><mi>b</mi></mtd></mtr><mtr><mtd><mi>c</mi></mtd><mtd><mi>d</mi></mtd></mtr></mtable></mfenced></math>',
        '<math><mover><mi>x</mi><mo>→</mo></mover><munderover><mo>∑</mo><mi>i</mi><mi>n</mi></munderover><mroot><mi>x</mi><mn>3</mn></mroot></math>',
        '<math><mfrac linethickness="0"><mn>1</mn><mn>2</mn></mfrac><mphantom><mi>x</mi></mphantom><menclose notation="box"><mi>y</mi></menclose></math>',
        '<math><mrow>${'<mi>long</mi><mo>+</mo>' * 40}<mi>x</mi></mrow></math>',
      ]) {
        final formula = parseMathMlFormula(
          html.parse(source).querySelector('math')!,
        );
        expect(formula.tex, isNotNull);
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Center(
                child: ReaderFormula(
                  formula: formula,
                  style: const TextStyle(fontSize: 24),
                  maxWidth: 180,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(Math), findsOneWidget);
        expect(
          find.text('Formula unavailable'),
          findsNothing,
          reason: formula.tex,
        );
        expect(
          tester.getSize(find.byType(ReaderFormula)).width,
          lessThanOrEqualTo(180),
        );
        expect(tester.takeException(), isNull);
      }
    },
  );
}
