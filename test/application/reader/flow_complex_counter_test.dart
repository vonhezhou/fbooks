import 'package:fbooks/application/reader/flow_list_marker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // CSS Counter Styles §7 的对照表；同一数值在各语言中有不同省略／补零规则。
  for (final (style, expected) in [
    (
      'japanese-informal',
      ['〇', '一', '二', '三', '十', '十一', '九十九', '百', '百一', '六千一'],
    ),
    (
      'japanese-formal',
      ['零', '壱', '弐', '参', '壱拾', '壱拾壱', '九拾九', '壱百', '壱百壱', '六阡壱'],
    ),
    (
      'korean-hangul-formal',
      ['영', '일', '이', '삼', '일십', '일십일', '구십구', '일백', '일백일', '육천일'],
    ),
    (
      'korean-hanja-informal',
      ['零', '一', '二', '三', '十', '十一', '九十九', '百', '百一', '六千一'],
    ),
    (
      'korean-hanja-formal',
      ['零', '壹', '貳', '參', '壹拾', '壹拾壹', '九拾九', '壹百', '壹百壹', '六仟壹'],
    ),
    (
      'simp-chinese-informal',
      ['零', '一', '二', '三', '十', '十一', '九十九', '一百', '一百零一', '六千零一'],
    ),
    (
      'simp-chinese-formal',
      ['零', '壹', '贰', '叁', '壹拾', '壹拾壹', '玖拾玖', '壹佰', '壹佰零壹', '陆仟零壹'],
    ),
    (
      'trad-chinese-informal',
      ['零', '一', '二', '三', '十', '十一', '九十九', '一百', '一百零一', '六千零一'],
    ),
    (
      'trad-chinese-formal',
      ['零', '壹', '貳', '參', '壹拾', '壹拾壹', '玖拾玖', '壹佰', '壹佰零壹', '陸仟零壹'],
    ),
  ]) {
    test('$style matches normative comparison and sign/fallback rules', () {
      const values = [0, 1, 2, 3, 10, 11, 99, 100, 101, 6001];
      final korean = style.startsWith('korean');
      final suffix = korean ? ',' : '、';
      final negative = korean
          ? '마이너스 '
          : style.startsWith('japanese')
          ? 'マイナス'
          : style.startsWith('trad-')
          ? '負'
          : '负';
      expect(flowListStyleTypes, contains(style));
      for (var i = 0; i < values.length; i++) {
        expect(formatFlowListMarker(values[i], style), '${expected[i]}$suffix');
        if (values[i] > 0) {
          expect(
            formatFlowListMarker(-values[i], style),
            '$negative${expected[i]}$suffix',
          );
        }
      }
      expect(formatFlowListMarker(10000, style), '一〇〇〇〇$suffix');
      expect(formatFlowListMarker(-10000, style), '-10000$suffix');
      expect(
        formatFlowListMarker(-9223372036854775808, style),
        '-9223372036854775808$suffix',
      );
    });
  }
  for (final (value, expected) in [
    (19, '十九、'),
    (20, '二十、'),
    (110, '一百一十、'),
    (1010, '一千零一十、'),
    (1019, '一千零一十九、'),
    (1100, '一千一百、'),
    (9999, '九千九百九十九、'),
  ]) {
    test('Chinese internal and trailing zero handling $value', () {
      expect(formatFlowListMarker(value, 'simp-chinese-informal'), expected);
      expect(formatFlowListMarker(value, 'cjk-ideographic'), expected);
    });
  }
  for (final (value, expected) in [
    (-1, '-1/'),
    (0, '0/'),
    (1, '፩/'),
    (9, '፱/'),
    (10, '፲/'),
    (99, '፺፱/'),
    (100, '፻/'),
    (101, '፻፩/'),
    (9999, '፺፱፻፺፱/'),
    (10000, '፼/'),
    (10001, '፼፩/'),
    (100000000, '፼፼/'),
    (78010092, '፸፰፻፩፼፺፪/'),
    (780100000092, '፸፰፻፩፼፼፺፪/'),
  ]) {
    test('Ethiopic paired group algorithm $value', () {
      expect(formatFlowListMarker(value, 'ethiopic-numeric'), expected);
    });
  }
  test('maximum positive Ethiopic counter remains bounded', () {
    final result = formatFlowListMarker(
      9223372036854775807,
      'ethiopic-numeric',
    );
    expect(result, matches(RegExp(r'^[፩-፼]+/$')));
    expect(result.length, lessThan(40));
  });
}
