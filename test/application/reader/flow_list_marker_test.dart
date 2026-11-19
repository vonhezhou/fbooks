import 'package:fbooks/application/reader/flow_list_marker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (style, value, expected) in [
    ('lower-alpha', 1, 'a.'),
    ('upper-alpha', 26, 'Z.'),
    ('lower-latin', 27, 'aa.'),
    ('upper-latin', 703, 'AAA.'),
    ('upper-alpha', 0, '0.'),
    ('lower-alpha', -4, '-4.'),
    ('lower-roman', 4, 'iv.'),
    ('upper-roman', 49, 'XLIX.'),
    ('upper-roman', 3999, 'MMMCMXCIX.'),
    ('lower-roman', 4000, '4000.'),
    ('upper-roman', -1, '-1.'),
    ('upper-roman', 0, '0.'),
    ('decimal-leading-zero', 0, '00.'),
    ('decimal-leading-zero', 9, '09.'),
    ('decimal-leading-zero', 12, '12.'),
    ('decimal-leading-zero', -1, '-1.'),
    ('disc', -3, '•'),
    ('circle', 0, '◦'),
    ('square', 9, '▪'),
    ('disclosure-open', 1, '▾'),
    ('disclosure-closed', 1, '▸'),
    ('none', 1, ''),
    ('unknown', 3, '3.'),
    ('UPPER-ROMAN', 4, 'IV.'),
  ]) {
    test('$style $value uses a bounded decorative representation', () {
      expect(formatFlowListMarker(value, style), expected);
    });
  }
  test('large alphabetic input remains logarithmic and finite', () {
    final marker = formatFlowListMarker(9223372036854775807, 'lower-alpha');
    expect(marker, matches(RegExp(r'^[a-z]+\.$')));
    expect(marker.length, lessThan(20));
  });
}
