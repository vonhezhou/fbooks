/// 当前受控语义配置的常用计数样式；其他样式仍由迁移关卡跟踪。
const flowListStyleTypes = {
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
};

/// 只产生装饰文字，不改变正文、锚点或版本 1 阅读范围。
String formatFlowListMarker(int value, String style) {
  final normalized = style.toLowerCase();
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
      var remaining = value;
      var result = '';
      while (remaining > 0) {
        remaining--;
        result = '${String.fromCharCode(97 + remaining % 26)}$result';
        remaining ~/= 26;
      }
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
