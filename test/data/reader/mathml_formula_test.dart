import 'package:fbooks/application/reader/flow_formula_codec.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/data/reader/mathml_formula.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  String? tex(String source) => parseMathMlFormula(
    html.parse('<math>$source</math>').querySelector('math')!,
  ).tex;

  test('single enclosures preserve grouping and reject partial notation', () {
    for (final (notation, command) in [
      ('box', r'\boxed'),
      ('radical', r'\sqrt'),
      ('top', r'\overline'),
      ('bottom', r'\underline'),
    ]) {
      expect(
        tex('<menclose notation=" $notation "><mi>x</mi><mi>y</mi></menclose>'),
        '$command{xy}',
      );
    }
    expect(tex('<menclose notation="top bottom"><mi>x</mi></menclose>'), isNull);
    expect(tex('<menclose notation="radical"></menclose>'), isNull);
  });

  test('fractions, roots, scripts and matrices retain their structure', () {
    expect(tex('<mfrac><mi>a</mi><mi>b</mi></mfrac>'), r'\frac{a}{b}');
    expect(tex('<mroot><mi>x</mi><mn>3</mn></mroot>'), r'\sqrt[3]{x}');
    expect(
      tex('<msubsup><mi>x</mi><mi>i</mi><mn>2</mn></msubsup>'),
      r'{x}_{i}^{2}',
    );
    expect(
      tex(
        '<mfenced open="[" close="]"><mtable><mtr><mtd><mi>a</mi></mtd><mtd><mi>b</mi></mtd></mtr><mtr><mtd><mi>c</mi></mtd><mtd><mi>d</mi></mtd></mtr></mtable></mfenced>',
      ),
      r'\left[ \begin{matrix}a & b \\ c & d\end{matrix}\right]',
    );
    expect(
      tex(
        '<mrow><mo>(</mo><mfrac><mi>a</mi><mi>b</mi></mfrac><mo>)</mo></mrow>',
      ),
      r'\left( \frac{a}{b}\right)',
    );
    expect(
      tex('<mover accent="true"><mi>x</mi><mo>→</mo></mover>'),
      r'\overrightarrow{x}',
    );
    expect(
      tex('<munderover><mo>∑</mo><mi>i</mi><mi>n</mi></munderover>'),
      r'\overset{n}{\underset{i}{\sum }}',
    );
  });

  test(
    'semantics uses presentation and terminal text cannot inject commands',
    () {
      expect(
        tex(
          '<semantics><mi>x</mi><annotation encoding="application/x-tex">secret</annotation></semantics>',
        ),
        'x',
      );
      final escaped = tex(r'<mtext>\frac{a}{b} $ &amp; _ # %</mtext>')!;
      expect(escaped, contains(r'\backslash{}frac\{a\}\{b\}'));
      expect(escaped, contains(r'\$ \& \_ \# \%'));
      expect(escaped, isNot(contains(r'\frac{a}{b}')));
    },
  );

  test(
    'unknown structures, broken arity and excessive budgets fail explicitly',
    () {
      for (final source in [
        '<maction><mi>x</mi></maction>',
        '<mfrac><mi>x</mi></mfrac>',
        '<mtable><mtr><mtd><mi>x</mi></mtd></mtr><mtr></mtr></mtable>',
        '<mi>${'x' * 4097}</mi>',
        '${'<mrow>' * 34}<mi>x</mi>${'</mrow>' * 34}',
        '<mrow>${'<mi>x</mi>' * 513}</mrow>',
        '<mtext>${'x' * 32769}</mtext>',
      ]) {
        expect(
          tex(source),
          isNull,
          reason: source.substring(0, 30.clamp(0, source.length)),
        );
      }
      final formula = parseMathMlFormula(
        html
            .parse(
              '<math alttext="Original equation" display="block"><unknown/></math>',
            )
            .querySelector('math')!,
      );
      expect(formula.tex, isNull);
      expect(formula.alternativeText, 'Original equation');
      expect(formula.displayStyle, isTrue);
    },
  );

  test('prefixed roots require a bound MathML namespace', () {
    final document = html.parse(
      '<div xmlns:m="http://www.w3.org/1998/Math/MathML"><m:math><m:mi>x</m:mi></m:math></div><m:math/>',
    );
    final roots = document
        .querySelectorAll('*')
        .where((e) => e.localName == 'm:math')
        .toList();
    expect(isMathMlRoot(roots.first), isTrue);
    expect(parseMathMlFormula(roots.first).tex, 'x');
    expect(isMathMlRoot(roots.last), isFalse);
  });

  test('inline, display and table formulas leave surrounding canonical anchors intact', () {
    final parsed = parseFlowHtml(
      '<p>A<math><mi>x</mi></math><span id="after">B</span></p><math display="block"><mfrac><mn>1</mn><mn>2</mn></mfrac></math><table><tr><td>C<math><mi>y</mi></math>D</td><td>E</td></tr></table><p>F</p>',
    );
    expect(parsed.blocks.first.inlines[1].formula!.tex, 'x');
    expect(parsed.blocks[1].kind, FlowBlockKind.formula);
    expect(
      parsed.blocks[2].table!.cellInlines.single.first[1].formula!.tex,
      'y',
    );
    expect(FlowTextIndex.normalize(parsed.text), 'ABCDEF');
    expect(parsed.anchors['after'], [1]);
    expect(
      parsed.text,
      parseFlowHtml(
        '<p>A<math><mi>x</mi></math><span id="after">B</span></p><math display="block"><mfrac><mn>1</mn><mn>2</mn></mfrac></math><table><tr><td>C<math><mi>y</mi></math>D</td><td>E</td></tr></table><p>F</p>',
        includeImages: false,
      ).text,
    );
  });

  test('transitional formula codec bounds the rendered input', () {
    final formula = parseMathMlFormula(
      html.parse('<math><mi>x</mi></math>').querySelector('math')!,
    );
    expect(decodeFlowFormula(encodeFlowFormula(formula)).tex, 'x');
    expect(
      decodeFlowFormula({'data-tex': 'x' * (maxFormulaTexLength + 1)}).tex,
      isNull,
    );
    expect(
      decodeFlowFormula({'data-alt': '😀' * 600}).alternativeText.runes.length,
      512,
    );
  });
}
