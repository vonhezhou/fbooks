const flowCssBackgroundGeometryProperties = {
  'background-size',
  'background-repeat',
  'background-position',
  'background-attachment',
  'background-origin',
  'background-clip',
};

const flowCssBackgroundInitialValues = {
  'background-image': 'none',
  'background-size': 'auto',
  'background-repeat': 'repeat',
  'background-position': '0% 0%',
  'background-attachment': 'scroll',
  'background-origin': 'padding-box',
  'background-clip': 'border-box',
};
const flowCssBackgroundGlobalKeywords = {'inherit', 'initial', 'unset'};

bool flowCssBackgroundGeometrySupport(String property, String source) {
  final value = source.trim().toLowerCase();
  if (flowCssBackgroundGeometryProperties.contains(property) &&
      flowCssBackgroundGlobalKeywords.contains(value)) {
    return true;
  }
  return switch (property) {
    'background-size' => const {
      'auto',
      'auto auto',
      'cover',
      'contain',
    }.contains(value),
    'background-repeat' => parseFlowCssBackgroundRepeat(value) != null,
    'background-position' => parseFlowCssBackgroundPosition(value) != null,
    'background-attachment' => value == 'scroll',
    'background-origin' => value == 'padding-box',
    'background-clip' => const {'border-box', 'padding-box'}.contains(value),
    _ => false,
  };
}

/// 单层横／纵重复映射到既有四种绘制模式，不承载 space／round。
String? parseFlowCssBackgroundRepeat(String source) {
  final parts = source.trim().toLowerCase().split(RegExp(r'[ \t\r\n\f]+'));
  if (parts.length == 1) {
    return const {
          'repeat',
          'repeat-x',
          'repeat-y',
          'no-repeat',
        }.contains(parts.single)
        ? parts.single
        : null;
  }
  return switch (parts) {
    ['repeat', 'repeat'] => 'repeat',
    ['repeat', 'no-repeat'] => 'repeat-x',
    ['no-repeat', 'repeat'] => 'repeat-y',
    ['no-repeat', 'no-repeat'] => 'no-repeat',
    _ => null,
  };
}

(double, double)? parseFlowCssBackgroundPosition(String value) {
  var parts = value.toLowerCase().split(RegExp(r'\s+'));
  if (parts.length == 1) {
    parts = {'top', 'bottom'}.contains(parts.single)
        ? ['center', parts.single]
        : [parts.single, 'center'];
  }
  if (parts.length != 2) return null;
  if ({'top', 'bottom'}.contains(parts[0]) ||
      {'left', 'right'}.contains(parts[1])) {
    parts = parts.reversed.toList();
  }
  double? component(String value, String start, String end) {
    if (value == start) return 0;
    if (value == 'center') return .5;
    if (value == end) return 1;
    if (!value.endsWith('%')) return value == '0' ? 0 : null;
    final number = double.tryParse(value.substring(0, value.length - 1));
    return number != null && number.isFinite ? number / 100 : null;
  }

  final x = component(parts[0], 'left', 'right');
  final y = component(parts[1], 'top', 'bottom');
  return x == null || y == null ? null : (x, y);
}
