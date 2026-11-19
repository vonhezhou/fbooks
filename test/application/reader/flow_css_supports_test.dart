import 'package:csslib/parser.dart' as css;
import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css_supports.dart';
import 'package:flutter_test/flutter_test.dart';

bool supported(String property, String value) =>
    property == 'font-weight' &&
        {'normal', 'bold', '700'}.contains(value.toLowerCase()) ||
    property == 'font-style' &&
        {'normal', 'italic'}.contains(value.toLowerCase());

bool applies(String source) =>
    flowCssSupportsApplies(source, supportsDeclaration: supported);

css.SupportsCondition condition(String source) =>
    (css.parse('@supports $source {}').topLevels.single
            as css.SupportsDirective)
        .condition!;

void main() {
  for (final (source, expected) in <(String, bool)>[
    ('(font-weight:bold)', true),
    ('(FONT-WEIGHT:BOLD)', true),
    ('(font-weight:potato)', false),
    ('(display:grid)', false),
    ('not (display:grid)', true),
    ('not (font-weight:bold)', false),
    ('(font-weight:bold) and (font-style:italic)', true),
    ('(font-weight:bold) and (display:grid)', false),
    ('(display:grid) or (font-style:italic)', true),
    ('(display:grid) or (font-weight:potato)', false),
    ('not ((font-weight:bold) and (display:grid))', true),
    ('((font-weight:bold) or (display:grid)) and (font-style:italic)', true),
    ('(font-weight:bold !important)', true),
    ('/**/ not /**/ (display:grid) /**/', true),
  ]) {
    test('boolean condition $source', () => expect(applies(source), expected));
  }
  test('values keep RGBA alpha, strings, property case and deferred capability decisions', () {
    final declarations = <(String, String)>[];
    expect(
      flowCssSupportsApplies(
        '(color:#1234) and (--Token:"Case")',
        supportsDeclaration: (p, v) {
          declarations.add((p, v));
          return true;
        },
      ),
      isTrue,
    );
    expect(declarations, [('color', '#1234'), ('--Token', '"Case"')]);
  });
  for (final source in [
    '',
    'font-weight:bold',
    'not',
    'not not (font-weight:bold)',
    'not(font-weight:potato)',
    '(font-weight:bold)or(font-style:italic)',
    '(font-weight:bold)and(font-style:italic)',
    '(font-weight:bold) and',
    '(font-weight:bold) or',
    '(font-weight:bold) and (font-style:italic) or (display:grid)',
    '(font-weight:bold) junk',
    '(font-weight:bold;)',
    'not (font-weight:bold',
    '(font-weight:bold))',
    '(font-weight:bold) {} p{color:red}',
  ]) {
    test('malformed condition never becomes true: $source', () {
      expect(
        flowCssSupportsApplies(source, supportsDeclaration: (_, _) => true),
        isFalse,
      );
    });
  }
  test(
    'missing and malformed branches cannot become true through not or or',
    () {
      final leaf =
          condition('(font-weight:bold)') as css.SupportsConditionInParens;
      final invalid = css.SupportsConditionInParens(null, null);
      for (final tree in <css.SupportsCondition?>[
        null,
        css.SupportsNegation(invalid, null),
        css.SupportsConjunction([], null),
        css.SupportsDisjunction([], null),
        css.SupportsDisjunction([leaf, invalid], null),
        css.SupportsConditionInParens.nested(css.StyleSheet([], null), null),
      ]) {
        expect(
          flowCssSupportsConditionApplies(tree, supportsDeclaration: supported),
          isFalse,
        );
      }
    },
  );
  test('AST depth, node count and source length are bounded', () {
    final leaf =
        condition('(font-weight:bold)') as css.SupportsConditionInParens;
    css.SupportsConditionInParens nested = leaf;
    for (var i = 0; i < 65; i++) {
      nested = css.SupportsConditionInParens.nested(nested, null);
    }
    expect(
      flowCssSupportsConditionApplies(nested, supportsDeclaration: supported),
      isFalse,
    );
    expect(
      flowCssSupportsConditionApplies(
        css.SupportsConjunction(List.filled(4097, leaf), null),
        supportsDeclaration: supported,
      ),
      isFalse,
    );
    expect(applies(' ' * 65537), isFalse);
    final cycle = <css.SupportsConditionInParens>[];
    final tree = css.SupportsConjunction(cycle, null);
    cycle.add(css.SupportsConditionInParens.nested(tree, null));
    expect(
      flowCssSupportsConditionApplies(tree, supportsDeclaration: supported),
      isFalse,
    );
  });
}
