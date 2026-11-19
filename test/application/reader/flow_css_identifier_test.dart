import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (source, expected) in [
    ('Plain', 'Plain'),
    (r'\4e amed', 'Named'),
    (r'\00004e amed', 'Named'),
    (r'\31 23', '123'),
    ('--章节', '--章节'),
    (r'A\ B', 'A B'),
    (r'A\7d B', 'A}B'),
    (r'A\\B', r'A\B'),
    (r'\1f600 family', '😀family'),
    (r'\0 ', '\uFFFD'),
    (r'\110000', '\uFFFD'),
    (r'\d800', '\uFFFD'),
  ]) {
    test('CSS identifier consumes $source and safely round trips', () {
      expect(parseFlowCssIdentifier(source), expected);
      expect(
        parseFlowCssIdentifier(serializeFlowCssIdentifier(expected)),
        expected,
      );
    });
  }
  test('invalid identifier starts and multiple tokens are rejected', () {
    for (final value in [
      '',
      '1abc',
      '-1abc',
      '-',
      '\\',
      'A\\\nB',
      'A B',
      'url(x)',
      'A/**/B',
    ]) {
      expect(parseFlowCssIdentifier(value), isNull, reason: value);
    }
  });
  test(
    'comments are skipped iteratively without joining separate identifiers',
    () {
      expect(
        parseFlowCssIdentifier('${'/**/' * 10000} Name /* end */'),
        'Name',
      );
      expect(parseFlowCssIdentifier('A/**/B'), isNull);
    },
  );
  test('serialized structural characters stay within one identifier', () {
    const name = 'A} ; @counter-style Inject {<\n';
    final serialized = serializeFlowCssIdentifier(name);
    expect(serialized, isNot(contains('{')));
    expect(serialized, isNot(contains('}')));
    expect(serialized, isNot(contains('<')));
    expect(parseFlowCssIdentifier(serialized), name);
  });
}
