import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_counter_style.dart';
import 'package:fbooks/application/reader/flow_counter_symbol_style.dart';
import 'package:fbooks/application/reader/flow_counter_symbols.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_image_value.dart';
import 'package:fbooks/application/reader/flow_css_media.dart';
import 'package:fbooks/application/reader/flow_css_string.dart';
import 'package:fbooks/application/reader/flow_list_marker.dart';
import 'package:fbooks/application/reader/flow_counter_style_name.dart';

export 'package:fbooks/application/reader/flow_counter_style_name.dart'
    show parseFlowCounterStyleName;

class FlowCounterRegistry {
  FlowCounterRegistry(Iterable<String> stylesheets) {
    for (final source in stylesheets) {
      for (final rule in flowCssScreenRules(
        parseFlowCssStyleSheet(source).topLevels,
      ).whereType<FlowCssCounterStyleRule>()) {
        final name = _canonical(rule.name);
        final definition = _definition(rule);
        if (definition != null) _definitions[name] = definition;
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
    final prefix = style is FlowCounterSymbolStyle
        ? style.prefixValue?.plainText ?? style.prefix
        : style.prefix;
    final suffix = style is FlowCounterSymbolStyle
        ? style.suffixValue?.plainText ?? style.suffix
        : style.suffix;
    return '$prefix${_representation(value, _canonical(name), {})}$suffix';
  }

  FlowCounterSymbols symbolMarker(int value, String name) {
    final style = _styles[_canonical(name)];
    if (style == null) {
      return FlowCounterSymbols.text('${formatFlowListMarker(value, name)} ');
    }
    return FlowCounterSymbols([
      ...(style is FlowCounterSymbolStyle
              ? style.prefixSymbols
              : FlowCounterSymbols.text(style.prefix))
          .symbols,
      ..._symbolRepresentation(value, _canonical(name), {}).symbols,
      ...(style is FlowCounterSymbolStyle
              ? style.suffixSymbols
              : FlowCounterSymbols.text(style.suffix))
          .symbols,
    ]);
  }

  FlowCounterSymbols _symbolRepresentation(
    int value,
    String name,
    Set<String> seen,
  ) {
    if (!seen.add(name) || seen.length > 64) {
      return FlowCounterSymbols.text('$value');
    }
    final style = _styles[name];
    if (style != null) {
      final representation = style is FlowCounterSymbolStyle
          ? style.symbolRepresentation(value)
          : switch (style.representation(value)) {
              final text? => FlowCounterSymbols.text(text),
              null => null,
            };
      return representation ??
          _symbolRepresentation(value, _canonical(style.fallback), seen);
    }
    return FlowCounterSymbols.text(_predefinedRepresentation(value, name));
  }

  String _representation(int value, String name, Set<String> seen) {
    if (!seen.add(name) || seen.length > 64) return '$value';
    final style = _styles[name];
    if (style != null) {
      return style.representation(value) ??
          _representation(value, _canonical(style.fallback), seen);
    }
    return _predefinedRepresentation(value, name);
  }
}

String _predefinedRepresentation(int value, String name) {
  final result = formatFlowListMarker(value, name);
  if (result.isNotEmpty &&
      const {'.', '、', ',', '/'}.contains(result[result.length - 1])) {
    return result.substring(0, result.length - 1);
  }
  return result;
}

/// null 表示无效／不允许的规则，空集表示没有获胜的图像符号描述符。
Set<css.Declaration>? flowCssCounterImageDeclarations(
  FlowCssCounterStyleRule rule,
) => _definition(rule)?.imageDeclarations;

_CounterDefinition? _definition(FlowCssCounterStyleRule rule) {
  final name = _canonical(rule.name).toLowerCase();
  if (_reserved.contains(name) ||
      flowCounterStyleGlobalKeywords.contains(name)) {
    return null;
  }
  final definition = _parse(rule);
  return definition.isValid ? definition : null;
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
String _canonical(String name) => canonicalFlowCounterStyleName(name);

class _Ident {
  const _Ident(this.value);
  final String value;
}

enum _Separator { comma }

class _CounterDefinition {
  const _CounterDefinition(
    this.style,
    this.parent,
    this.fields,
    this.imageDeclarations,
  );
  final FlowCounterStyle style;
  final String? parent;
  final Set<String> fields;
  final Set<css.Declaration> imageDeclarations;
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
  final typedChild = FlowCounterSymbolStyle.fromStyle(child);
  return FlowCounterSymbolStyle.fromStyle(base).copyWith(
    negativePrefix: fields.contains('negative') ? child.negativePrefix : null,
    negativeSuffix: fields.contains('negative') ? child.negativeSuffix : null,
    prefix: fields.contains('prefix') ? child.prefix : null,
    suffix: fields.contains('suffix') ? child.suffix : null,
    fallback: fields.contains('fallback') ? child.fallback : null,
    ranges: fields.contains('range') ? child.ranges : null,
    padWidth: fields.contains('pad') ? child.padWidth : null,
    padSymbol: fields.contains('pad') ? child.padSymbol : null,
    prefixValue: fields.contains('prefix') ? typedChild.prefixValue : null,
    suffixValue: fields.contains('suffix') ? typedChild.suffixValue : null,
    negativePrefixValue: fields.contains('negative')
        ? typedChild.negativePrefixValue
        : null,
    negativeSuffixValue: fields.contains('negative')
        ? typedChild.negativeSuffixValue
        : null,
    padValue: fields.contains('pad') ? typedChild.padValue : null,
  );
}

List<Object>? _tokens(css.Expression? expression) {
  if (expression is! css.Expressions) return null;
  final result = <Object>[];
  for (final term in expression.expressions) {
    if (term is css.OperatorComma) {
      result.add(_Separator.comma);
    } else if (term is css.UriTerm) {
      result.add(
        FlowCounterImageSymbol(
          term is FlowCssImageUriTerm
              ? term.text
              : decodeFlowCssImageUrlBody(term.text),
        ),
      );
    } else if (term is css.NumberTerm && term.value is int) {
      result.add(term.value);
    } else if (term.runtimeType == css.LiteralTerm) {
      final text = (term as css.LiteralTerm).text;
      if (text.length >= 2 &&
          (text.startsWith('"') && text.endsWith('"') ||
              text.startsWith("'") && text.endsWith("'"))) {
        result.add(
          decodeFlowCssStringContent(text.substring(1, text.length - 1)),
        );
      } else if (parseFlowCssIdentifier(text) case final name?
          when !flowCounterStyleGlobalKeywords.contains(name.toLowerCase())) {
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

String? _symbol(Object value) => value is String
    ? value
    : value is _Ident
    ? value.value
    : null;

FlowCounterSymbols? _symbolValue(Object value) =>
    value is FlowCounterImageSymbol
    ? FlowCounterSymbols([value])
    : switch (_symbol(value)) {
        final text? => FlowCounterSymbols.text(text),
        null => null,
      };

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
  var symbols = <FlowCounterSymbols>[];
  var additive = <(int, FlowCounterSymbols)>[];
  final imageDeclarations = <String, css.Declaration?>{};
  var negative = ['-', ''];
  var prefix = '';
  var suffix = '. ';
  var fallback = 'decimal';
  var ranges = <(int?, int?)>[];
  var padWidth = 0;
  var padSymbol = '';
  FlowCounterSymbols? prefixValue,
      suffixValue,
      negativePrefixValue,
      negativeSuffixValue,
      padValue;
  for (final declaration
      in rule.declarationGroup.declarations.whereType<css.Declaration>()) {
    if (declaration.important) continue;
    final tokens = _tokens(declaration.expression);
    if (tokens == null || tokens.isEmpty) continue;
    final symbolValues = tokens.map(_symbolValue).toList();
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
        if (symbolValues.every((value) => value != null)) {
          symbols = symbolValues.cast<FlowCounterSymbols>();
          fields.add('symbols');
          imageDeclarations['symbols'] =
              symbols.any((value) => value.plainText == null)
              ? declaration
              : null;
        }
      case 'additive-symbols':
        final pairs = <(int, FlowCounterSymbols)>[];
        var valid = true;
        for (final group in _groups(tokens)) {
          if (group.length != 2) {
            valid = false;
            break;
          }
          final weight = group.first is int ? group.first : group.last;
          final symbol = _symbolValue(
            group.first is int ? group.last : group.first,
          );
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
          imageDeclarations['additive-symbols'] =
              pairs.any((pair) => pair.$2.plainText == null)
              ? declaration
              : null;
        }
      case 'negative':
        if (tokens.length <= 2 &&
            symbolValues.every((value) => value != null)) {
          final first = symbolValues[0]!;
          final second = tokens.length == 2
              ? symbolValues[1]!
              : FlowCounterSymbols.empty;
          negative = [first.plainText ?? '-', second.plainText ?? ''];
          negativePrefixValue = first.plainText == null ? first : null;
          negativeSuffixValue = second.plainText == null ? second : null;
          fields.add('negative');
          imageDeclarations['negative'] =
              negativePrefixValue != null || negativeSuffixValue != null
              ? declaration
              : null;
        }
      case 'prefix':
        if (tokens.length == 1 && symbolValues.single != null) {
          final value = symbolValues.single!;
          prefix = value.plainText ?? '';
          prefixValue = value.plainText == null ? value : null;
          fields.add('prefix');
          imageDeclarations['prefix'] = prefixValue == null
              ? null
              : declaration;
        }
      case 'suffix':
        if (tokens.length == 1 && symbolValues.single != null) {
          final value = symbolValues.single!;
          suffix = value.plainText ?? '. ';
          suffixValue = value.plainText == null ? value : null;
          fields.add('suffix');
          imageDeclarations['suffix'] = suffixValue == null
              ? null
              : declaration;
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
        final symbol = _symbolValue(
          tokens.first is int ? tokens.last : tokens.first,
        );
        if (width is int && width >= 0 && symbol != null) {
          padWidth = width;
          padSymbol = symbol.plainText ?? '';
          padValue = symbol.plainText == null ? symbol : null;
          fields.add('pad');
          imageDeclarations['pad'] = padValue == null ? null : declaration;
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
    FlowCounterSymbolStyle(
      system: system,
      symbolValues: symbols,
      additiveSymbolValues: additive,
      prefixValue: prefixValue,
      suffixValue: suffixValue,
      negativePrefixValue: negativePrefixValue,
      negativeSuffixValue: negativeSuffixValue,
      padValue: padValue,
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
    Set.unmodifiable([
      ?imageDeclarations[system == FlowCounterSystem.additive
          ? 'additive-symbols'
          : 'symbols'],
      for (final name in ['prefix', 'suffix', 'negative', 'pad'])
        ?imageDeclarations[name],
    ]),
  );
}
