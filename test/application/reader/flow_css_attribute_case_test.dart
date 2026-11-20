import 'package:fbooks/application/reader/flow_css_attribute_case.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'escaped case flags use the full identifier and retain the raw offset',
    () {
      final source = r'[data-x=Word \69]';
      final token = parseFlowCssAttributeCase(source, 0)!;
      expect(token.mode, FlowCssAttributeCase.insensitive);
      expect(source.substring(token.flagOffset, token.end - 1), r'\69');
    },
  );

  test('attribute field bound includes both brackets', () {
    final source = '[x="${'a' * 65528}" i]';
    expect(source.length, 65536);
    expect(parseFlowCssAttributeCase(source, 0)!.end, source.length);
    expect(parseFlowCssAttributeCase('[x="${'a' * 65529}" i]', 0), isNull);
  });

  for (final (source, mode) in <(String, FlowCssAttributeCase)>[
    ('[data-x="Word" i]', FlowCssAttributeCase.insensitive),
    ('[data-x="Word"I]', FlowCssAttributeCase.insensitive),
    ("[data-x='Word's]", FlowCssAttributeCase.sensitive),
    ('[data-x=Word s]', FlowCssAttributeCase.sensitive),
    ('[data-x="Word"/**/i]', FlowCssAttributeCase.insensitive),
    ('[data-x|=Word I]', FlowCssAttributeCase.insensitive),
    ('[data-x~=Word\tS]', FlowCssAttributeCase.sensitive),
    ('[data-x^="" i]', FlowCssAttributeCase.insensitive),
    ('[data-x\$="x[y]" s]', FlowCssAttributeCase.sensitive),
    ('[data-x*="i] s" i]', FlowCssAttributeCase.insensitive),
    ('[data-x="İKß😀" i]', FlowCssAttributeCase.insensitive),
    (r'[data-x="W\6f rd" i]', FlowCssAttributeCase.insensitive),
    ('[data-x="a/*b" i]', FlowCssAttributeCase.insensitive),
  ]) {
    test('attribute case token preserves complete boundaries: $source', () {
      final full = 'p > $source:first-child';
      final token = parseFlowCssAttributeCase(full, 4)!;
      expect(token.mode, mode);
      expect(
        full[token.flagOffset].toLowerCase(),
        mode == FlowCssAttributeCase.insensitive ? 'i' : 's',
      );
      expect(full.substring(4, token.end), source);
      expect(full.substring(token.end), ':first-child');
    });
  }

  test(
    'missing values, extra flags and deferred syntax never produce a flag',
    () {
      for (final source in [
        '[data-x]',
        '[data-x i]',
        '[data-x=Word]',
        '[data-x=Wordi]',
        '[data-x="Word" x]',
        '[data-x="Word" is]',
        '[data-x="Word" i s]',
        '[data-x="Word" i',
        '[data-x="Word\n" i]',
        '[x|data-x="Word" i]',
        '[data-x=2 i]',
        '[data-x="Word"\u00a0i]',
      ]) {
        expect(parseFlowCssAttributeCase(source, 0), isNull, reason: source);
      }
      expect(parseFlowCssAttributeCase('', 0), isNull);
      expect(parseFlowCssAttributeCase('[x=a i]', -1), isNull);
    },
  );

  for (final (source, expected) in [
    ('ABC xyz 123', 'abc xyz 123'),
    ('İIıi', 'İiıi'),
    ('KKk', 'Kkk'),
    ('ÄΣß😀Z', 'ÄΣß😀z'),
    ('already lower', 'already lower'),
  ]) {
    test('ASCII case folding retains non-ASCII text: $source', () {
      expect(flowCssAsciiLowercase(source), expected);
      expect(flowCssAsciiLowercase(expected), expected);
    });
  }
}
