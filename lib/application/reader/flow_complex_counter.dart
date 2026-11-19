import 'package:fbooks/application/reader/flow_counter_style.dart';

/// CSS Counter Styles §7。末尾间隔由列表布局统一提供，此处仅返回后缀字符。
/// https://www.w3.org/TR/css-counter-styles-3/#complex-predefined-counters
final flowComplexCounterStyles = Set<String>.unmodifiable({
  ..._eastAsian.keys,
  'ethiopic-numeric',
});

class _EastAsian {
  const _EastAsian(
    this.digits,
    this.units,
    this.negative, {
    this.suffix = '、',
    this.chinese = false,
    this.informal = false,
  });

  final String digits;
  final String units;
  final String negative;
  final String suffix;
  final bool chinese;
  final bool informal;
}

const _chineseInformal = _EastAsian(
  '零一二三四五六七八九',
  '十百千',
  '负',
  chinese: true,
  informal: true,
);
const _chineseTraditional = _EastAsian(
  '零一二三四五六七八九',
  '十百千',
  '負',
  chinese: true,
  informal: true,
);
const _eastAsian = {
  'simp-chinese-informal': _chineseInformal,
  'trad-chinese-informal': _chineseTraditional,
  'cjk-ideographic': _chineseTraditional,
  'simp-chinese-formal': _EastAsian('零壹贰叁肆伍陆柒捌玖', '拾佰仟', '负', chinese: true),
  'trad-chinese-formal': _EastAsian('零壹貳參肆伍陸柒捌玖', '拾佰仟', '負', chinese: true),
  'japanese-informal': _EastAsian('〇一二三四五六七八九', '十百千', 'マイナス', informal: true),
  'japanese-formal': _EastAsian('零壱弐参四伍六七八九', '拾百阡', 'マイナス'),
  'korean-hangul-formal': _EastAsian('영일이삼사오육칠팔구', '십백천', '마이너스 ', suffix: ','),
  'korean-hanja-informal': _EastAsian(
    '零一二三四五六七八九',
    '十百千',
    '마이너스 ',
    suffix: ',',
    informal: true,
  ),
  'korean-hanja-formal': _EastAsian('零壹貳參四五六七八九', '拾百仟', '마이너스 ', suffix: ','),
};

/// extends 继承规范描述，不继承旧布局统一添加的间隔。
FlowCounterStyle? predefinedFlowComplexCounterStyle(String name) {
  if (name == 'ethiopic-numeric') {
    return FlowCounterStyle(
      system: FlowCounterSystem.numeric,
      suffix: '/ ',
      ranges: const [(1, null)],
      automaticRanges: const [(1, null)],
      algorithm: (value) =>
          value <= BigInt.zero || value > BigInt.from(9223372036854775807)
          ? null
          : _ethiopic(value.toInt()),
    );
  }
  final config = _eastAsian[name];
  if (config == null) return null;
  return FlowCounterStyle(
    system: FlowCounterSystem.numeric,
    negativePrefix: config.negative,
    suffix: '${config.suffix}${name.startsWith('korean-') ? ' ' : ''}',
    fallback: 'cjk-decimal',
    ranges: const [(-9999, 9999)],
    automaticRanges: const [(-9999, 9999)],
    algorithm: (value) {
      if (value > BigInt.from(9999)) return null;
      final marker = formatFlowComplexCounter(value.toInt(), name)!;
      return marker.substring(0, marker.length - config.suffix.length);
    },
  );
}

/// 未注册的样式返回 null，交由主格式化器处理。
String? formatFlowComplexCounter(int value, String style) {
  if (style == 'ethiopic-numeric') {
    return '${value > 0 ? _ethiopic(value) : value}/';
  }
  final config = _eastAsian[style];
  if (config == null) return null;
  if (value < -9999 || value > 9999) {
    // cjk-decimal 的负数范围外回退 decimal，但后缀仍取原样式。
    final fallback = value < 0
        ? '$value'
        : value
              .toString()
              .split('')
              .map((digit) => '〇一二三四五六七八九'[int.parse(digit)])
              .join();
    return '$fallback${config.suffix}';
  }
  if (value == 0) return '${config.digits[0]}${config.suffix}';
  final number = value.abs();
  final result = StringBuffer(value < 0 ? config.negative : '');
  var started = false;
  var pendingZero = false;
  for (var place = 3; place >= 0; place--) {
    final power = const [1, 10, 100, 1000][place];
    final digit = number ~/ power % 10;
    if (digit == 0) {
      if (started && config.chinese) pendingZero = true;
      continue;
    }
    if (pendingZero) result.write(config.digits[0]);
    pendingZero = false;
    final omitOne =
        config.informal &&
        digit == 1 &&
        place > 0 &&
        (!config.chinese || number >= 10 && number <= 19);
    if (!omitOne) result.write(config.digits[digit]);
    if (place > 0) result.write(config.units[place - 1]);
    started = true;
  }
  return '$result${config.suffix}';
}

String _ethiopic(int value) {
  if (value == 1) return '፩';
  final groups = <int>[];
  for (var remaining = value; remaining > 0; remaining ~/= 100) {
    groups.add(remaining % 100);
  }
  final result = StringBuffer();
  for (var i = groups.length - 1; i >= 0; i--) {
    final group = groups[i];
    final suppress =
        group == 0 || group == 1 && (i == groups.length - 1 || i.isOdd);
    if (!suppress) {
      final tens = group ~/ 10;
      final units = group % 10;
      if (tens > 0) result.write(String.fromCharCode(0x1371 + tens));
      if (units > 0) result.write(String.fromCharCode(0x1368 + units));
    }
    if (i.isOdd && group != 0) result.write('፻');
    if (i.isEven && i != 0) result.write('፼');
  }
  return result.toString();
}
