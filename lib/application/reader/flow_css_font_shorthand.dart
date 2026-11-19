import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_font_weight_value.dart';
import 'package:fbooks/application/reader/flow_css_identifier.dart';

const _global = {'initial', 'inherit', 'unset'};
const _sizes = {
  'xx-small',
  'x-small',
  'small',
  'medium',
  'large',
  'x-large',
  'xx-large',
  'smaller',
  'larger',
};
const _lengths = {
  'px',
  'pt',
  'pc',
  'in',
  'cm',
  'mm',
  'em',
  'ex',
  'ch',
  'rem',
  'vw',
  'vh',
  'vmin',
  'vmax',
};
const _stretches = {
  'ultra-condensed',
  'extra-condensed',
  'condensed',
  'semi-condensed',
  'semi-expanded',
  'expanded',
  'extra-expanded',
  'ultra-expanded',
};

String? _keyword(css.Expression term) => term.runtimeType == css.LiteralTerm
    ? parseFlowCssIdentifier((term as css.LiteralTerm).text)?.toLowerCase()
    : null;

bool _length(css.Expression term, {bool unitless = false}) {
  if (term is! css.LiteralTerm || term.value is! num) return false;
  final number = term.value as num;
  if (!number.isFinite || number < 0) return false;
  if (term is css.PercentageTerm || term is css.EmTerm || term is css.ExTerm) {
    return true;
  }
  if (term is css.UnitTerm) return _lengths.contains(term.unitToString());
  return term is css.NumberTerm && (unitless || number == 0);
}

/// 只投影 font 简写的字重与形态；字号／行高继续由阅读偏好控制。
/// CSS Fonts 3 的尺寸、行高和字体族必须齐全有效，才提交省略项重置。
/// 系统字体、函数尺寸和连续字重不在此受控范围内。
Map<String, String> expandFlowCssFontShorthand(String value) {
  final global = parseFlowCssIdentifier(value)?.toLowerCase();
  if (_global.contains(global)) {
    return {'font-weight': global!, 'font-style': global};
  }
  final sheet = parseFlowCssStyleSheet('fbooks{font:$value}');
  if (sheet.topLevels.length != 1) return const {};
  final rule = sheet.topLevels.single;
  if (rule is! css.RuleSet || rule.declarationGroup.declarations.length != 1) {
    return const {};
  }
  final declaration = rule.declarationGroup.declarations.single;
  if (declaration is! css.Declaration || declaration.property != 'font') {
    return const {};
  }
  final expression = declaration.expression;
  if (expression is! css.Expressions) return const {};
  final terms = expression.expressions;
  String? weight;
  String? style;
  var variant = false;
  var stretch = false;
  var prefixes = 0;
  var position = 0;
  for (; position < terms.length; position++) {
    final term = terms[position];
    final keyword = _keyword(term);
    if (_length(term) || _sizes.contains(keyword)) break;
    if (++prefixes > 4) return const {};
    if (keyword == 'normal') continue;
    if (keyword == 'italic' || keyword == 'oblique') {
      if (style != null) return const {};
      style = keyword;
    } else if (keyword == 'small-caps') {
      if (variant) return const {};
      variant = true;
    } else if (_stretches.contains(keyword)) {
      if (stretch) return const {};
      stretch = true;
    } else {
      final parsed = term is css.NumberTerm
          ? parseFlowCssFontWeight(term.text)
          : keyword == null
          ? null
          : parseFlowCssFontWeight(keyword);
      if (weight != null || parsed == null || _global.contains(parsed)) {
        return const {};
      }
      weight = parsed;
    }
  }
  // font-size 和 font-family 都必需；不能仅看到 bold 就重置其他属性。
  if (position >= terms.length) return const {};
  position++;
  if (position < terms.length && terms[position] is css.OperatorSlash) {
    position++;
    if (position >= terms.length ||
        !(_length(terms[position], unitless: true) ||
            _keyword(terms[position]) == 'normal')) {
      return const {};
    }
    position++;
  }
  var groupLength = 0;
  var quoted = false;
  for (; position < terms.length; position++) {
    final term = terms[position];
    if (term is css.OperatorComma) {
      if (groupLength == 0) return const {};
      groupLength = 0;
      quoted = false;
      continue;
    }
    if (term.runtimeType != css.LiteralTerm) return const {};
    final text = (term as css.LiteralTerm).text;
    final isQuoted =
        text.length >= 2 &&
        (text.startsWith('"') && text.endsWith('"') ||
            text.startsWith("'") && text.endsWith("'"));
    final keyword = _keyword(term);
    if (quoted ||
        isQuoted && groupLength > 0 ||
        !isQuoted &&
            (keyword == null ||
                {
                  ..._global,
                  'revert',
                  'revert-layer',
                  'default',
                }.contains(keyword))) {
      return const {};
    }
    quoted = isQuoted;
    groupLength++;
  }
  return groupLength == 0
      ? const {}
      : {'font-weight': weight ?? 'normal', 'font-style': style ?? 'normal'};
}
