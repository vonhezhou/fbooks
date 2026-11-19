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
    ('cjk-decimal', 0, '〇、'),
    ('cjk-decimal', 102, '一〇二、'),
    ('cjk-decimal', -2, '-2、'),
    ('lower-greek', 17, 'ρ.'),
    ('lower-greek', 18, 'σ.'),
    ('lower-greek', 24, 'ω.'),
    ('lower-greek', 25, 'αα.'),
    ('lower-greek', 0, '0.'),
    ('hiragana', 45, 'ゐ、'),
    ('hiragana', 48, 'ん、'),
    ('hiragana', 49, 'ああ、'),
    ('hiragana-iroha', 47, 'す、'),
    ('hiragana-iroha', 48, 'いい、'),
    ('katakana', 46, 'ヱ、'),
    ('katakana', 49, 'アア、'),
    ('katakana-iroha', 48, 'イイ、'),
    ('hiragana', -1, '-1、'),
  ]) {
    test('$style $value uses a bounded decorative representation', () {
      expect(formatFlowListMarker(value, style), expected);
    });
  }
  for (final (style, digits) in [
    ('arabic-indic', '٩٨٧٦٥٤٣٢١٠'),
    ('bengali', '৯৮৭৬৫৪৩২১০'),
    ('cambodian', '៩៨៧៦៥៤៣២១០'),
    ('khmer', '៩៨៧៦៥៤៣២១០'),
    ('devanagari', '९८७६५४३२१०'),
    ('gujarati', '૯૮૭૬૫૪૩૨૧૦'),
    ('gurmukhi', '੯੮੭੬੫੪੩੨੧੦'),
    ('kannada', '೯೮೭೬೫೪೩೨೧೦'),
    ('lao', '໙໘໗໖໕໔໓໒໑໐'),
    ('malayalam', '൯൮൭൬൫൪൩൨൧൦'),
    ('mongolian', '᠙᠘᠗᠖᠕᠔᠓᠒᠑᠐'),
    ('myanmar', '၉၈၇၆၅၄၃၂၁၀'),
    ('oriya', '୯୮୭୬୫୪୩୨୧୦'),
    ('persian', '۹۸۷۶۵۴۳۲۱۰'),
    ('tamil', '௯௮௭௬௫௪௩௨௧௦'),
    ('telugu', '౯౮౭౬౫౪౩౨౧౦'),
    ('thai', '๙๘๗๖๕๔๓๒๑๐'),
    ('tibetan', '༩༨༧༦༥༤༣༢༡༠'),
  ]) {
    test('$style maps every digit, zero and negative sign', () {
      expect(flowListStyleTypes, contains(style));
      expect(formatFlowListMarker(9876543210, style), '$digits.');
      expect(formatFlowListMarker(-9876543210, style), '-$digits.');
      expect(formatFlowListMarker(0, style), '${digits[9]}.');
    });
  }
  test(
    'minimum integer numeric formatting does not overflow absolute value',
    () {
      expect(
        formatFlowListMarker(-9223372036854775808, 'arabic-indic'),
        '-٩٢٢٣٣٧٢٠٣٦٨٥٤٧٧٥٨٠٨.',
      );
    },
  );
  test('large alphabetic input remains logarithmic and finite', () {
    final marker = formatFlowListMarker(9223372036854775807, 'lower-alpha');
    expect(marker, matches(RegExp(r'^[a-z]+\.$')));
    expect(marker.length, lessThan(20));
  });
}
