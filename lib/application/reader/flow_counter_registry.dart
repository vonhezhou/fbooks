import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_counter_style.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_list_marker.dart';

class FlowCounterRegistry {
  FlowCounterRegistry(Iterable<String> stylesheets) {
    for (final source in stylesheets) {
      for (final rule in parseFlowCssStyleSheet(
        source,
      ).topLevels.whereType<FlowCssCounterStyleRule>()) {
        final name = _canonical(rule.name);
        if (_reserved.contains(name.toLowerCase()) ||
            _global.contains(name.toLowerCase())) {
          continue;
        }
        final definition = _parse(rule);
        if (definition.isValid) _definitions[name] = definition;
      }
    }
    for (final name in _definitions.keys) {
      _resolve(name, []);
    }
  }

  final _definitions = <String, _CounterDefinition>{};
  final _styles = <String, FlowCounterStyle>{};
  final _cycles = <String>{};

  FlowCounterStyle _resolve(String name, List<String> path) {
    if (_styles[name] case final cached?) return cached;
    final definition = _definitions[name];
    final decimal = predefinedFlowCounterStyle('decimal')!;
    if (definition == null) return predefinedFlowCounterStyle(name) ?? decimal;
    final cycle = path.indexOf(name);
    if (cycle >= 0) {
      _cycles.addAll(path.skip(cycle));
      return decimal;
    }
    if (path.length >= 64) return decimal;
    final parent = definition.parent;
    final base = parent == null
        ? null
        : _resolve(_canonical(parent), [...path, name]);
    final resolved = base == null
        ? definition.style
        : _inherit(_cycles.contains(name) ? decimal : base, definition);
    _styles[name] = resolved;
    return resolved;
  }

  bool contains(String name) => _styles.containsKey(_canonical(name));

  /// 自定义样式包含其完整前后缀，布局不再额外插入空格。
  String marker(int value, String name) {
    final style = _styles[_canonical(name)];
    if (style == null) return '${formatFlowListMarker(value, name)} ';
    return '${style.prefix}${_representation(value, _canonical(name), {})}${style.suffix}';
  }

  String _representation(int value, String name, Set<String> seen) {
    if (!seen.add(name) || seen.length > 64) return '$value';
    final style = _styles[name];
    if (style != null) {
      return style.representation(value) ??
          _representation(value, _canonical(style.fallback), seen);
    }
    final result = formatFlowListMarker(value, name);
    if (result.isNotEmpty &&
        const {'.', '、', ',', '/'}.contains(result[result.length - 1])) {
      return result.substring(0, result.length - 1);
    }
    return result;
  }
}

const _reserved = {
  'decimal',
  'disc',
  'circle',
  'square',
  'none',
  'disclosure-open',
  'disclosure-closed',
};
const _global = {
  'initial',
  'inherit',
  'unset',
  'revert',
  'revert-layer',
  'default',
};

/// 合法引用不要求已有定义；未声明名称按规范回退 decimal。
String? parseFlowCounterStyleName(String source) {
  final value = parseFlowCssIdentifier(source);
  return value == null ||
          _global.contains(value.toLowerCase()) ||
          value.toLowerCase() == 'none'
      ? null
      : _canonical(value);
}

String _canonical(String name) =>
    flowListStyleTypes.contains(name.toLowerCase()) ? name.toLowerCase() : name;

class _Ident {
  const _Ident(this.value);
  final String value;
}

enum _Separator { comma }

class _CounterDefinition {
  const _CounterDefinition(this.style, this.parent, this.fields);
  final FlowCounterStyle style;
  final String? parent;
  final Set<String> fields;
  bool get isValid => parent == null
      ? style.isValid
      : !fields.contains('symbols') && !fields.contains('additive-symbols');
}

FlowCounterStyle _inherit(
  FlowCounterStyle base,
  _CounterDefinition definition,
) {
  final child = definition.style;
  final fields = definition.fields;
  return base.copyWith(
    negativePrefix: fields.contains('negative') ? child.negativePrefix : null,
    negativeSuffix: fields.contains('negative') ? child.negativeSuffix : null,
    prefix: fields.contains('prefix') ? child.prefix : null,
    suffix: fields.contains('suffix') ? child.suffix : null,
    fallback: fields.contains('fallback') ? child.fallback : null,
    ranges: fields.contains('range') ? child.ranges : null,
    padWidth: fields.contains('pad') ? child.padWidth : null,
    padSymbol: fields.contains('pad') ? child.padSymbol : null,
  );
}

List<Object>? _tokens(css.Expression? expression) {
  if (expression is! css.Expressions) return null;
  final result = <Object>[];
  for (final term in expression.expressions) {
    if (term is css.OperatorComma) {
      result.add(_Separator.comma);
    } else if (term is css.NumberTerm && term.value is int) {
      result.add(term.value);
    } else if (term.runtimeType == css.LiteralTerm) {
      final text = (term as css.LiteralTerm).text;
      if (text.length >= 2 &&
          (text.startsWith('"') && text.endsWith('"') ||
              text.startsWith("'") && text.endsWith("'"))) {
        result.add(_decode(text.substring(1, text.length - 1)));
      } else if (parseFlowCssIdentifier(text) case final name?
          when !_global.contains(name.toLowerCase())) {
        result.add(_Ident(name));
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
  return result;
}

final _escape = RegExp(
  r'\\(?:[0-9a-fA-F]{1,6}(?:\r\n|[ \t\r\n\f])?|\r\n|[\s\S])',
);
String _decode(String value) => value.replaceAllMapped(_escape, (match) {
  final escaped = match[0]!.substring(1);
  if (const {'\r', '\n', '\r\n', '\f'}.contains(escaped)) return '';
  if (RegExp(r'^[0-9a-fA-F]').hasMatch(escaped)) {
    final code = int.parse(escaped.trim(), radix: 16);
    return String.fromCharCode(
      code == 0 || code > 0x10ffff || code >= 0xd800 && code <= 0xdfff
          ? 0xfffd
          : code,
    );
  }
  return escaped;
});
String? _symbol(Object value) => value is String
    ? value
    : value is _Ident
    ? value.value
    : null;

List<List<Object>> _groups(List<Object> tokens) {
  final result = <List<Object>>[[]];
  for (final token in tokens) {
    if (token == _Separator.comma) {
      result.add([]);
    } else {
      result.last.add(token);
    }
  }
  return result;
}

_CounterDefinition _parse(FlowCssCounterStyleRule rule) {
  var system = FlowCounterSystem.symbolic;
  String? parent;
  final fields = <String>{};
  var first = 1;
  var symbols = <String>[];
  var additive = <(int, String)>[];
  var negative = ['-', ''];
  var prefix = '';
  var suffix = '. ';
  var fallback = 'decimal';
  var ranges = <(int?, int?)>[];
  var padWidth = 0;
  var padSymbol = '';
  for (final declaration
      in rule.declarationGroup.declarations.whereType<css.Declaration>()) {
    if (declaration.important) continue;
    final tokens = _tokens(declaration.expression);
    if (tokens == null || tokens.isEmpty) continue;
    final strings = tokens.map(_symbol).toList();
    switch (declaration.property.toLowerCase()) {
      case 'system':
        if (tokens.first is! _Ident) continue;
        final word = (tokens.first as _Ident).value.toLowerCase();
        if (word == 'extends' &&
            tokens.length == 2 &&
            tokens.last is _Ident &&
            (tokens.last as _Ident).value.toLowerCase() != 'none') {
          parent = (tokens.last as _Ident).value;
          continue;
        }
        final candidate = FlowCounterSystem.values
            .where((value) => value.name == word)
            .firstOrNull;
        if (candidate != null &&
            (tokens.length == 1 ||
                candidate == FlowCounterSystem.fixed &&
                    tokens.length == 2 &&
                    tokens[1] is int)) {
          system = candidate;
          parent = null;
          first = tokens.length == 2 ? tokens[1] as int : 1;
        }
      case 'symbols':
        if (strings.every((value) => value != null)) {
          symbols = strings.cast<String>();
          fields.add('symbols');
        }
      case 'additive-symbols':
        final pairs = <(int, String)>[];
        var valid = true;
        for (final group in _groups(tokens)) {
          if (group.length != 2) {
            valid = false;
            break;
          }
          final weight = group.first is int ? group.first : group.last;
          final symbol = _symbol(group.first is int ? group.last : group.first);
          if (weight is! int ||
              weight < 0 ||
              symbol == null ||
              pairs.isNotEmpty && weight >= pairs.last.$1) {
            valid = false;
            break;
          }
          pairs.add((weight, symbol));
        }
        if (valid) {
          additive = pairs;
          fields.add('additive-symbols');
        }
      case 'negative':
        if (tokens.length <= 2 && strings.every((value) => value != null)) {
          negative = [strings[0]!, tokens.length == 2 ? strings[1]! : ''];
          fields.add('negative');
        }
      case 'prefix':
        if (tokens.length == 1 && strings.single != null) {
          prefix = strings.single!;
          fields.add('prefix');
        }
      case 'suffix':
        if (tokens.length == 1 && strings.single != null) {
          suffix = strings.single!;
          fields.add('suffix');
        }
      case 'fallback':
        if (tokens.length == 1 &&
            tokens.single is _Ident &&
            (tokens.single as _Ident).value.toLowerCase() != 'none') {
          fallback = (tokens.single as _Ident).value;
          fields.add('fallback');
        }
      case 'pad':
        if (tokens.length != 2) continue;
        final width = tokens.first is int ? tokens.first : tokens.last;
        final symbol = _symbol(
          tokens.first is int ? tokens.last : tokens.first,
        );
        if (width is int && width >= 0 && symbol != null) {
          padWidth = width;
          padSymbol = symbol;
          fields.add('pad');
        }
      case 'range':
        if (tokens.length == 1 &&
            tokens.single is _Ident &&
            (tokens.single as _Ident).value.toLowerCase() == 'auto') {
          ranges = [];
          fields.add('range');
          continue;
        }
        final candidates = <(int?, int?)>[];
        var valid = true;
        for (final group in _groups(tokens)) {
          if (group.length != 2 ||
              group.any(
                (value) =>
                    value is! int &&
                    !(value is _Ident &&
                        value.value.toLowerCase() == 'infinite'),
              )) {
            valid = false;
            break;
          }
          final low = group[0] is int ? group[0] as int : null;
          final high = group[1] is int ? group[1] as int : null;
          if (low != null && high != null && low > high) {
            valid = false;
            break;
          }
          candidates.add((low, high));
        }
        if (valid) {
          ranges = candidates;
          fields.add('range');
        }
    }
  }
  return _CounterDefinition(
    FlowCounterStyle(
      system: system,
      symbols: symbols,
      additiveSymbols: additive,
      firstSymbol: first,
      negativePrefix: negative[0],
      negativeSuffix: negative[1],
      prefix: prefix,
      suffix: suffix,
      fallback: fallback,
      ranges: ranges,
      padWidth: padWidth,
      padSymbol: padSymbol,
    ),
    parent,
    fields,
  );
}
