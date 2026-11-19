/// 当前受控语义配置的常用计数样式；其他样式仍由迁移关卡跟踪。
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

/// 只产生装饰文字，不改变正文、锚点或版本 1 阅读范围。
String formatFlowListMarker(int value, String style) {
  final normalized = style.toLowerCase();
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
  switch (normalized) {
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
      var remaining = value;
      final result = StringBuffer();
      for (final (weight, symbol) in const [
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
      ]) {
        while (remaining >= weight) {
          result.write(symbol);
          remaining -= weight;
        }
      }
      return '${normalized.startsWith('upper-') ? result.toString().toUpperCase() : result}.';
    default:
      return '$value.';
  }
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
