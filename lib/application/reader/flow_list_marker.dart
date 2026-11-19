import 'package:fbooks/application/reader/flow_complex_counter.dart';
import 'package:fbooks/application/reader/flow_counter_style.dart';

/// 当前受控语义配置的预定义计数样式；自定义样式仍由迁移关卡跟踪。
final flowListStyleTypes = Set<String>.unmodifiable({
  'decimal',
  'decimal-leading-zero',
  'lower-alpha',
  'upper-alpha',
  'lower-latin',
  'upper-latin',
  'lower-roman',
  'upper-roman',
  'disc',
  'circle',
  'square',
  'none',
  'disclosure-open',
  'disclosure-closed',
  ..._numericSymbols.keys,
  ..._alphabeticSymbols.keys,
  ..._fixedSymbols.keys,
  'armenian',
  'upper-armenian',
  'lower-armenian',
  'georgian',
  'hebrew',
  ...flowComplexCounterStyles,
});

// CSS Counter Styles §6.1–6.2 的预定义序列，均为 BMP 单码点字符。
// https://www.w3.org/TR/css-counter-styles-3/#simple-numeric
const _numericSymbols = {
  'arabic-indic': '٠١٢٣٤٥٦٧٨٩',
  'bengali': '০১২৩৪৫৬৭৮৯',
  'cambodian': '០១២៣៤៥៦៧៨៩',
  'khmer': '០១២៣៤៥៦៧៨៩',
  'cjk-decimal': '〇一二三四五六七八九',
  'devanagari': '०१२३४५६७८९',
  'gujarati': '૦૧૨૩૪૫૬૭૮૯',
  'gurmukhi': '੦੧੨੩੪੫੬੭੮੯',
  'kannada': '೦೧೨೩೪೫೬೭೮೯',
  'lao': '໐໑໒໓໔໕໖໗໘໙',
  'malayalam': '൦൧൨൩൪൫൬൭൮൯',
  'mongolian': '᠐᠑᠒᠓᠔᠕᠖᠗᠘᠙',
  'myanmar': '၀၁၂၃၄၅၆၇၈၉',
  'oriya': '୦୧୨୩୪୫୬୭୮୯',
  'persian': '۰۱۲۳۴۵۶۷۸۹',
  'tamil': '௦௧௨௩௪௫௬௭௮௯',
  'telugu': '౦౧౨౩౪౫౬౭౮౯',
  'thai': '๐๑๒๓๔๕๖๗๘๙',
  'tibetan': '༠༡༢༣༤༥༦༧༨༩',
};

const _alphabeticSymbols = {
  'lower-greek': 'αβγδεζηθικλμνξοπρστυφχψω',
  'hiragana': 'あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわゐゑをん',
  'hiragana-iroha': 'いろはにほへとちりぬるをわかよたれそつねならむうゐのおくやまけふこえてあさきゆめみしゑひもせす',
  'katakana': 'アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワヰヱヲン',
  'katakana-iroha': 'イロハニホヘトチリヌルヲワカヨタレソツネナラムウヰノオクヤマケフコエテアサキユメミシヱヒモセス',
};

const _fixedSymbols = {
  'cjk-earthly-branch': '子丑寅卯辰巳午未申酉戌亥',
  'cjk-heavenly-stem': '甲乙丙丁戊己庚辛壬癸',
};

// 每组九个字符分别表示该位的 1..9；格鲁吉亚文最后一位仅表示一万。
const _armenianPlaces = ['ԱԲԳԴԵԶԷԸԹ', 'ԺԻԼԽԾԿՀՁՂ', 'ՃՄՅՆՇՈՉՊՋ', 'ՌՍՎՏՐՑՒՓՔ'];
const _georgianPlaces = [
  'აბგდევზჱთ',
  'იკლმნჲოპჟ',
  'რსტჳფქღყშ',
  'ჩცძწჭხჴჯჰ',
  'ჵ',
];

const _hebrewAdditive = [
  (10000, 'י׳'),
  (9000, 'ט׳'),
  (8000, 'ח׳'),
  (7000, 'ז׳'),
  (6000, 'ו׳'),
  (5000, 'ה׳'),
  (4000, 'ד׳'),
  (3000, 'ג׳'),
  (2000, 'ב׳'),
  (1000, 'א׳'),
  (400, 'ת'),
  (300, 'ש'),
  (200, 'ר'),
  (100, 'ק'),
  (90, 'צ'),
  (80, 'פ'),
  (70, 'ע'),
  (60, 'ס'),
  (50, 'נ'),
  (40, 'מ'),
  (30, 'ל'),
  (20, 'כ'),
  (19, 'יט'),
  (18, 'יח'),
  (17, 'יז'),
  (16, 'טז'),
  (15, 'טו'),
  (10, 'י'),
  (9, 'ט'),
  (8, 'ח'),
  (7, 'ז'),
  (6, 'ו'),
  (5, 'ה'),
  (4, 'ד'),
  (3, 'ג'),
  (2, 'ב'),
  (1, 'א'),
];

const _romanSymbols = [
  (1000, 'm'),
  (900, 'cm'),
  (500, 'd'),
  (400, 'cd'),
  (100, 'c'),
  (90, 'xc'),
  (50, 'l'),
  (40, 'xl'),
  (10, 'x'),
  (9, 'ix'),
  (5, 'v'),
  (4, 'iv'),
  (1, 'i'),
];

/// 与旧标记格式化器共用符号数据，供自定义 extends 继承规范描述。
FlowCounterStyle? predefinedFlowCounterStyle(String name) {
  final complex = predefinedFlowComplexCounterStyle(name);
  if (complex != null) return complex;
  final numeric =
      _numericSymbols[name] ??
      (name == 'decimal' || name == 'decimal-leading-zero'
          ? '0123456789'
          : null);
  if (numeric != null) {
    return FlowCounterStyle(
      system: FlowCounterSystem.numeric,
      symbols: numeric.split(''),
      suffix: name == 'cjk-decimal' ? '、' : '. ',
      ranges: name == 'cjk-decimal' ? const [(0, null)] : const [],
      padWidth: name == 'decimal-leading-zero' ? 2 : 0,
      padSymbol: '0',
    );
  }
  final alphabet =
      _alphabeticSymbols[name] ??
      switch (name) {
        'lower-alpha' || 'lower-latin' => 'abcdefghijklmnopqrstuvwxyz',
        'upper-alpha' || 'upper-latin' => 'ABCDEFGHIJKLMNOPQRSTUVWXYZ',
        _ => null,
      };
  if (alphabet != null) {
    return FlowCounterStyle(
      system: FlowCounterSystem.alphabetic,
      symbols: alphabet.split(''),
      suffix: name.startsWith('hiragana') || name.startsWith('katakana')
          ? '、'
          : '. ',
    );
  }
  final fixed = _fixedSymbols[name];
  if (fixed != null) {
    return FlowCounterStyle(
      system: FlowCounterSystem.fixed,
      symbols: fixed.split(''),
      suffix: '、',
    );
  }
  final bullet = switch (name) {
    'disc' => '•',
    'circle' => '◦',
    'square' => '▪',
    'disclosure-open' => '▾',
    'disclosure-closed' => '▸',
    _ => null,
  };
  if (bullet != null) {
    return FlowCounterStyle(
      system: FlowCounterSystem.cyclic,
      symbols: [bullet],
      suffix: ' ',
    );
  }
  if (name == 'lower-roman' || name == 'upper-roman') {
    return FlowCounterStyle(
      system: FlowCounterSystem.additive,
      additiveSymbols: [
        for (final (weight, symbol) in _romanSymbols)
          (weight, name == 'upper-roman' ? symbol.toUpperCase() : symbol),
      ],
      ranges: const [(1, 3999)],
    );
  }
  if (name == 'hebrew') {
    return const FlowCounterStyle(
      system: FlowCounterSystem.additive,
      additiveSymbols: _hebrewAdditive,
      ranges: [(1, 10999)],
    );
  }
  final places = switch (name) {
    'armenian' || 'upper-armenian' => _armenianPlaces,
    'lower-armenian' =>
      _armenianPlaces.map((place) => place.toLowerCase()).toList(),
    'georgian' => _georgianPlaces,
    _ => null,
  };
  if (places == null) return null;
  final pairs = <(int, String)>[];
  var power = 1;
  for (final place in places) {
    for (var i = 0; i < place.length; i++) {
      pairs.add((power * (i + 1), place[i]));
    }
    power *= 10;
  }
  pairs.sort((a, b) => b.$1.compareTo(a.$1));
  return FlowCounterStyle(
    system: FlowCounterSystem.additive,
    additiveSymbols: pairs,
    ranges: [(1, name == 'georgian' ? 19999 : 9999)],
  );
}

/// 只产生装饰文字，不改变正文、锚点或版本 1 阅读范围。
String formatFlowListMarker(int value, String style) {
  final normalized = style.toLowerCase();
  final complex = formatFlowComplexCounter(value, normalized);
  if (complex != null) return complex;
  final numeric = _numericSymbols[normalized];
  final suffix =
      normalized == 'cjk-decimal' ||
          normalized.startsWith('hiragana') ||
          normalized.startsWith('katakana')
      ? '、'
      : '.';
  if (numeric != null) {
    // 直接替换十进制字符串，保留负号并避开最小有符号整数 abs 溢出。
    if (normalized == 'cjk-decimal' && value < 0) return '$value$suffix';
    return '${value.toString().split('').map((c) => c == '-' ? c : numeric[int.parse(c)]).join()}$suffix';
  }
  final alphabetic = _alphabeticSymbols[normalized];
  if (alphabetic != null) {
    return '${_alphabetic(value, alphabetic)}$suffix';
  }
  final fixed = _fixedSymbols[normalized];
  if (fixed != null) {
    return '${value >= 1 && value <= fixed.length ? fixed[value - 1] : value}、';
  }
  switch (normalized) {
    case 'armenian':
    case 'upper-armenian':
    case 'lower-armenian':
      if (value < 1 || value > 9999) return '$value.';
      final result = _placeAdditive(value, _armenianPlaces);
      return '${normalized == 'lower-armenian' ? result.toLowerCase() : result}.';
    case 'georgian':
      if (value < 1 || value > 19999) return '$value.';
      return '${_placeAdditive(value, _georgianPlaces)}.';
    case 'hebrew':
      if (value < 1 || value > 10999) return '$value.';
      return '${_additive(value, _hebrewAdditive)}.';
    case 'none':
      return '';
    case 'disc':
      return '•';
    case 'circle':
      return '◦';
    case 'square':
      return '▪';
    case 'disclosure-open':
      return '▾';
    case 'disclosure-closed':
      return '▸';
    case 'decimal-leading-zero':
      return '${value.toString().padLeft(2, '0')}.';
    case 'lower-alpha':
    case 'lower-latin':
    case 'upper-alpha':
    case 'upper-latin':
      if (value <= 0) return '$value.';
      final result = _alphabetic(value, 'abcdefghijklmnopqrstuvwxyz');
      return '${normalized.startsWith('upper-') ? result.toUpperCase() : result}.';
    case 'lower-roman':
    case 'upper-roman':
      if (value < 1 || value > 3999) return '$value.';
      final result = _additive(value, _romanSymbols);
      return '${normalized.startsWith('upper-') ? result.toUpperCase() : result}.';
    default:
      return '$value.';
  }
}

String _placeAdditive(int value, List<String> places) {
  var remaining = value;
  var result = '';
  for (final symbols in places) {
    final digit = remaining % 10;
    if (digit != 0) result = '${symbols[digit - 1]}$result';
    remaining ~/= 10;
  }
  return result;
}

String _additive(int value, List<(int, String)> symbols) {
  var remaining = value;
  final result = StringBuffer();
  for (final (weight, symbol) in symbols) {
    while (remaining >= weight) {
      result.write(symbol);
      remaining -= weight;
    }
  }
  return result.toString();
}

String _alphabetic(int value, String symbols) {
  if (value <= 0) return '$value';
  var remaining = value;
  var result = '';
  while (remaining > 0) {
    remaining--;
    result = '${symbols[remaining % symbols.length]}$result';
    remaining ~/= symbols.length;
  }
  return result;
}
