import 'package:fbooks/application/reader/flow_css_declaration_support.dart';
import 'package:fbooks/application/reader/flow_css_supports.dart';
import 'package:flutter_test/flutter_test.dart';

bool applies(String source) => flowCssSupportsApplies(
  source,
  supportsDeclaration: flowCssDeclarationSupport,
);

void main() {
  for (final (source, expected) in [
    ('future()', false),
    ('not future()', true),
    ('future(flag) or (font-weight:bold)', true),
    ('future(flag) and (font-weight:bold)', false),
    ('not (future(flag) or (font-weight:450))', true),
    ('not future({x:[other(value)]})', true),
    ('not future(") or (font-weight:bold)")', true),
    ('not future(url("probe.png"))', true),
    ('not future(url(probe.png))', true),
    ('not future(1URL(bad space))', true),
    ('not future(#URL(hash words))', true),
    ('not future(@URL(at words))', true),
    (r'not future(url(probe\).png))', true),
    ('not future("line\\\ncontinued")', true),
    ('not future("line\\\r\ncontinued")', true),
    (r'not f\75 ture(flag)', true),
    (r'n\6f t future()', true),
    ('future(/* ) */) or (font-weight:bold)', true),
    ('future(!; {x:y;}) or (font-weight:bold)', true),
    ('(not future(flag)) and (font-weight:bold)', true),
  ]) {
    test('function forward compatibility: $source', () {
      expect(applies(source), expected);
    });
  }

  test('unassessed declarations remain unknown in every boolean branch', () {
    for (final source in [
      'not (display:grid)',
      'future() or (display:grid)',
      'not (future() and (display:grid))',
      '(not future()) or (display:grid)',
      'not (future words)',
    ]) {
      expect(applies(source), isFalse, reason: source);
    }
  });

  test(
    'malformed function components and operators stay invalid under not',
    () {
      for (final source in [
        'future(',
        'future([))',
        'future("broken)',
        'future("line\nbreak")',
        'future(url(bad space.png))',
        'future(url(/*)*/x))',
        'future(url(x/*comment*/ y))',
        'future(url("x" garbage))',
        'future() junk',
        'future()or(font-weight:bold)',
        'future() and',
        'future() or (font-weight:bold;)',
        'future() {p{color:red}}',
        'future() /*unclosed',
        '(font-weight:bold) or future(url(bad space.png))',
        'not (future() or (font-weight:bold;))',
        'future(\\\n)',
        'url("probe.png")',
        'and(flag)',
      ]) {
        expect(applies(source), isFalse, reason: source);
        expect(applies('not $source'), isFalse, reason: 'not $source');
      }
      expect(applies('not future() and (font-weight:bold)'), isFalse);
      expect(applies('(font-weight:bold) /*unclosed'), isFalse);
    },
  );

  test('function bodies are never evaluated as property declarations', () {
    final calls = <String>[];
    expect(
      flowCssSupportsApplies(
        'not future(font-weight:bold;url(probe.png))',
        supportsDeclaration: (property, value) {
          calls.add(property);
          return true;
        },
      ),
      isTrue,
    );
    expect(calls, isEmpty);
  });

  test(
    'source, depth, node and scanning budgets cannot be inverted into true',
    () {
      final cases = [
        'not future("${'x' * 65536}")',
        'not ${'(' * 80}future()${')' * 80}',
        '${'future() or ' * 4500}(font-weight:bold)',
        'not ${'(' * 25}future("${'x' * 45000}")${')' * 25}',
      ];
      for (final source in cases) {
        expect(applies(source), isFalse);
      }
    },
  );
}
