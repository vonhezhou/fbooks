import 'package:fbooks/application/reader/flow_list_marker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('predefined extends metadata shares every supported representation', () {
    for (final name in flowListStyleTypes.where((name) => name != 'none')) {
      final style = predefinedFlowCounterStyle(name);
      expect(style, isNotNull, reason: name);
      for (final value in [
        -12,
        0,
        1,
        4,
        9,
        10,
        27,
        99,
        101,
        3999,
        9999,
        10000,
      ]) {
        final representation = style!.representation(value);
        if (representation == null) continue;
        final marker = formatFlowListMarker(value, name);
        final body =
            marker.isNotEmpty &&
                const {'.', '、', ',', '/'}.contains(marker[marker.length - 1])
            ? marker.substring(0, marker.length - 1)
            : marker;
        expect(representation, body, reason: '$name $value');
      }
    }
  });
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
    ('armenian', 1, 'Ա.'),
    ('armenian', 9999, 'ՔՋՂԹ.'),
    ('upper-armenian', 2026, 'ՍԻԶ.'),
    ('lower-armenian', 1234, 'ռմլդ.'),
    ('armenian', 10000, '10000.'),
    ('lower-armenian', 0, '0.'),
    ('georgian', 8, 'ჱ.'),
    ('georgian', 60, 'ჲ.'),
    ('georgian', 400, 'ჳ.'),
    ('georgian', 7000, 'ჴ.'),
    ('georgian', 10000, 'ჵ.'),
    ('georgian', 19999, 'ჵჰშჟთ.'),
    ('georgian', 20000, '20000.'),
    ('hebrew', 15, 'טו.'),
    ('hebrew', 16, 'טז.'),
    ('hebrew', 17, 'יז.'),
    ('hebrew', 19, 'יט.'),
    ('hebrew', 115, 'קטו.'),
    ('hebrew', 916, 'תתקטז.'),
    ('hebrew', 1000, 'א׳.'),
    ('hebrew', 10999, 'י׳תתקצט.'),
    ('hebrew', 11000, '11000.'),
    ('hebrew', -1, '-1.'),
    ('cjk-earthly-branch', 1, '子、'),
    ('cjk-earthly-branch', 12, '亥、'),
    ('cjk-earthly-branch', 13, '13、'),
    ('cjk-heavenly-stem', 6, '己、'),
    ('cjk-heavenly-stem', 10, '癸、'),
    ('cjk-heavenly-stem', 11, '11、'),
    ('cjk-heavenly-stem', 0, '0、'),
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
  test(
    'all bounded counters reject extreme inputs before expanding symbols',
    () {
      for (final style in [
        'armenian',
        'upper-armenian',
        'lower-armenian',
        'georgian',
        'hebrew',
      ]) {
        for (final value in [-9223372036854775808, 0, 9223372036854775807]) {
          expect(formatFlowListMarker(value, style), '$value.');
        }
      }
    },
  );
}
