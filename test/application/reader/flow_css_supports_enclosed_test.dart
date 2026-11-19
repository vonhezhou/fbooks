import 'package:fbooks/application/reader/flow_css_declaration_support.dart';
import 'package:fbooks/application/reader/flow_css_supports.dart';
import 'package:flutter_test/flutter_test.dart';

bool applies(String source) => flowCssSupportsApplies(
  source,
  supportsDeclaration: flowCssDeclarationSupport,
);

void main() {
  for (final source in [
    '()',
    '(/**/)',
    '(future)',
    '(future words)',
    r'(f\75 ture words)',
    '(@page)',
    '(#future)',
    '(42px)',
    '("future ) or ( words")',
    '([future {value}])',
    '({ something @with [ balanced ] parens })',
    '(future !; @token)',
    '(future url(probe.png))',
    '(future url("probe).png"))',
    '(future 1URL(bad space))',
    '(future #URL(hash words))',
  ]) {
    test('non-condition-shaped extension is false: $source', () {
      expect(applies(source), isFalse);
      expect(applies('not $source'), isTrue);
      expect(applies('$source or (font-weight:bold)'), isTrue);
      expect(applies('not ($source and (font-weight:bold))'), isTrue);
    });
  }

  test(
    'recognized declaration and condition shapes retain strict validation',
    () {
      for (final source in [
        '(font-weight:bold;)',
        '(display:grid)',
        '(not)',
        '(and)',
        '(or (font-weight:bold))',
        '(not future() and (font-weight:bold))',
        '((font-weight:bold) or(font-style:italic))',
        '(future() trailing)',
        '(url("probe.png"))',
      ]) {
        expect(applies('not $source'), isFalse, reason: source);
        expect(
          applies('(font-weight:bold) or $source'),
          isFalse,
          reason: source,
        );
      }
      expect(applies('not (font-weight:450)'), isTrue);
      expect(applies('not (font-weight:)'), isTrue);
      expect(applies('not (font-weight:bold !invalid)'), isTrue);
      expect(applies('not (not (future words))'), isFalse);
      expect(applies('(not (future words)) and (font-weight:bold)'), isTrue);
    },
  );

  test('bad components cannot turn into a false extension under not', () {
    for (final source in [
      '(future [))',
      '(future {x])',
      '(future "line\nbreak")',
      '(future "unterminated)',
      '(future url(bad space.png))',
      '(future url("x" tail))',
      '(future /*unterminated)',
      '(future \\\n)',
      '(future) junk',
    ]) {
      expect(applies('not $source'), isFalse, reason: source);
    }
  });

  test('extension contents never reach declaration capability evaluation', () {
    final calls = <String>[];
    expect(
      flowCssSupportsApplies(
        '(not (future font-weight:bold;url(probe.png))) and (font-weight:bold)',
        supportsDeclaration: (property, _) {
          calls.add(property);
          return true;
        },
      ),
      isTrue,
    );
    expect(calls, ['font-weight']);
  });

  test('enclosed extensions retain source and component budgets', () {
    for (final source in [
      'not (future "${'x' * 65536}")',
      'not (future ${'[' * 80}x${']' * 80})',
      '${'(future) or ' * 4500}(font-weight:bold)',
      'not ${'(' * 25}(future "${'x' * 45000}")${')' * 25}',
    ]) {
      expect(applies(source), isFalse);
    }
  });
}
