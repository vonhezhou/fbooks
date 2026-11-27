import 'dart:async';
import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_media.dart';
import 'package:fbooks/application/reader/flow_css_printer.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:fbooks/application/reader/flow_css_selector_match.dart';

import 'package:csslib/visitor.dart' as css;
import 'package:html/dom.dart' as dom;

export 'package:fbooks/application/reader/flow_css_printer.dart';

final _cssMatchScope = Object();

/// 在同一份不再修改的 DOM 的同步解析内复用选择器结果。
///
/// 离开作用域立即释放，嵌套解析互相隔离；不跨章节、异步任务或 DOM 修改复用。
T withFlowCssMatchCache<T>(dom.Document document, T Function() parse) {
  final cache = _CssMatchCache(document);
  return runZoned(() {
    try {
      return parse();
    } finally {
      cache.clear();
    }
  }, zoneValues: {_cssMatchScope: cache});
}

class _CssMatchCache {
  _CssMatchCache(this.document);
  final dom.Document document;
  final _matches = <(String, int), List<dom.Element>>{};
  final _rules = <String, List<css.RuleSet>>{};
  var _references = 0;
  var _characters = 0;
  var _ruleCharacters = 0;
  var _active = true;

  List<css.RuleSet> rules(String source) {
    if (_active && _rules.containsKey(source)) return _rules[source]!;
    final result = flowCssScreenRules(parseFlowCssStyleSheet(source).topLevels)
        .whereType<css.RuleSet>()
        .toList(growable: false);
    if (_active &&
        _rules.length < 128 &&
        _ruleCharacters + source.length <= 262144) {
      _rules[source] = result;
      _ruleCharacters += source.length;
    }
    return result;
  }

  List<dom.Element> query(css.Selector selector, String source) {
    if (!_active) return flowCssQuerySelectorAll(document, selector, source);
    final key = (source, selector.simpleSelectorSequences.length);
    final cached = _matches[key];
    if (cached != null) return cached;
    final result = flowCssQuerySelectorAll(document, selector, source);
    // 限制总元素引用、键长度与空结果数量；超出后仍按原预算完整匹配。
    if (_matches.length < 2048 &&
        _references + result.length <= 65536 &&
        _characters + source.length <= 262144) {
      _matches[key] = result;
      _references += result.length;
      _characters += source.length;
    }
    return result;
  }

  void clear() {
    _active = false;
    _matches.clear();
    _rules.clear();
    _references = 0;
    _characters = 0;
    _ruleCharacters = 0;
  }
}

/// 级联获胜的声明保留展开后的属性名，供逻辑边继承等适配规则使用。
class FlowCssDeclaration {
  const FlowCssDeclaration({required this.property, required this.value});
  final String property;
  final String value;
}

class _CssValue {
  const _CssValue(
    this.declaration,
    this.important,
    this.weight,
    this.order, {
    this.userAgent = false,
  });
  final FlowCssDeclaration declaration;
  final bool important;
  final List<int> weight;
  final int order;
  final bool userAgent;
  bool overrides(_CssValue previous) {
    if (userAgent != previous.userAgent) return !userAgent;
    if (important != previous.important) return important;
    final specificity = _compareWeight(weight, previous.weight);
    return specificity > 0 || specificity == 0 && order >= previous.order;
  }
}

int _compareWeight(List<int> left, List<int> right) {
  for (var i = 0; i < left.length; i++) {
    final comparison = left[i].compareTo(right[i]);
    if (comparison != 0) {
      return comparison;
    }
  }
  return 0;
}

/// 对已展开包内样式的 DOM 执行受控级联；调用方决定允许的属性与简写展开。
Map<dom.Element, Map<String, String>> resolveFlowCss(
  dom.Document document, {
  required Set<String> properties,
  Map<String, String> Function(String property, String value)?
  expandDeclaration,
  Map<String, String> Function(dom.Element element)? userAgentDeclarations,
  Map<String, String> Function(dom.Element element)? presentationalHints,
}) {
  return resolveFlowCssDeclarations(
    document,
    properties: properties,
    expandDeclaration: expandDeclaration,
    userAgentDeclarations: userAgentDeclarations,
    presentationalHints: presentationalHints,
  ).map(
    (element, values) => MapEntry(
      element,
      values.map(
        (property, declaration) => MapEntry(property, declaration.value),
      ),
    ),
  );
}

/// [canonicalProperty] 在同一物理属性下比较逻辑／物理声明的权重和顺序。
/// [userAgentDeclarations] 仅提供普通默认声明，优先级低于所有有效作者声明。
/// [presentationalHints] 是属性提示，晚于 UA 且早于所有作者样式表声明。
Map<dom.Element, Map<String, FlowCssDeclaration>> resolveFlowCssDeclarations(
  dom.Document document, {
  required Set<String> properties,
  Map<String, String> Function(String property, String value)?
  expandDeclaration,
  String Function(dom.Element element, String property)? canonicalProperty,
  Map<String, String> Function(dom.Element element)? userAgentDeclarations,
  Map<String, String> Function(dom.Element element)? presentationalHints,
}) {
  final result = <dom.Element, Map<String, _CssValue>>{};
  final scope = Zone.current[_cssMatchScope] as _CssMatchCache?;
  final matchCache = identical(scope?.document, document) ? scope : null;
  Iterable<css.RuleSet> rules(String source) => matchCache == null
      ? flowCssScreenRules(parseFlowCssStyleSheet(source).topLevels)
            .whereType<css.RuleSet>()
      : matchCache.rules(source);
  final declarations = <css.Declaration, Map<String, String>>{};
  var order = 0;
  void applyValue(
    dom.Element element,
    String property,
    String text,
    bool important,
    List<int> weight, {
    bool userAgent = false,
  }) {
    final canonical = canonicalProperty?.call(element, property) ?? property;
    if (!properties.contains(canonical)) return;
    final values = result.putIfAbsent(element, () => {});
    final value = _CssValue(
      FlowCssDeclaration(property: property, value: text),
      important,
      weight,
      order++,
      userAgent: userAgent,
    );
    final previous = values[canonical];
    if (previous == null || value.overrides(previous)) {
      values[canonical] = value;
    }
  }

  void applyDefaults(
    Map<String, String> Function(dom.Element)? source, {
    bool userAgent = false,
  }) {
    if (source == null) return;
    for (final element in document.querySelectorAll('*')) {
      for (final entry in source(element).entries) {
        final property = entry.key.toLowerCase();
        final expanded =
            expandDeclaration?.call(property, entry.value) ??
            {property: entry.value};
        for (final declaration in expanded.entries) {
          applyValue(element, declaration.key, declaration.value, false, const [
            0,
            0,
            0,
            0,
          ], userAgent: userAgent);
        }
      }
    }
  }

  applyDefaults(userAgentDeclarations, userAgent: true);
  applyDefaults(presentationalHints);

  Map<String, String> expand(css.Declaration declaration) =>
      declarations.putIfAbsent(declaration, () {
        final property = switch (declaration.property.toLowerCase()) {
          'writing-mode' ||
          '-epub-writing-mode' ||
          '-webkit-writing-mode' ||
          '-ms-writing-mode' => 'writing-mode',
          _ => declaration.property.toLowerCase(),
        };
        final expression = declaration.expression;
        if (expression == null) return const {};
        final printer = FlowCssPrinter();
        expression.visit(printer);
        final printed = printer.toString().trim();
        return expandDeclaration?.call(property, printed) ??
            {property: printed};
      });

  void apply(dom.Element element, css.RuleSet rule, List<int> weight) {
    for (final declaration
        in rule.declarationGroup.declarations.whereType<css.Declaration>()) {
      final expanded = expand(declaration);
      for (final entry in expanded.entries) {
        applyValue(
          element,
          entry.key,
          entry.value,
          declaration.important,
          weight,
        );
      }
    }
  }

  for (final style in document.querySelectorAll('style')) {
    if (!flowCssMediaApplies(style.attributes['media'] ?? '')) {
      continue;
    }
    for (final rule in rules(style.text)) {
      if (rule is FlowCssCounterStyleRule) continue;
      // 各属性适配器共用级联；无可用声明的规则不必遍历整棵 DOM 匹配选择器。
      // 逻辑边的物理属性依赖具体元素，存在 canonicalProperty 时只判空。
      if (!rule.declarationGroup.declarations.whereType<css.Declaration>().any(
        (declaration) => expand(declaration).keys.any(
          (property) =>
              canonicalProperty != null || properties.contains(property),
        ),
      )) {
        continue;
      }
      final group = rule.selectorGroup;
      if (group == null) {
        continue;
      }
      final texts = flowCssSelectorGroupTexts(group);
      if (texts == null) {
        continue;
      }
      final selectors = group.selectors;
      final matches = <dom.Element, List<int>>{};
      final visited = <String>{};
      try {
        for (var index = 0; index < selectors.length; index++) {
          final text = texts[index];
          if (!visited.add(text)) {
            continue;
          }
          final weight = flowCssSelectorSpecificity(selectors[index]);
          final selected = matchCache == null
              ? flowCssQuerySelectorAll(document, selectors[index], text)
              : matchCache.query(selectors[index], text);
          for (final element in selected) {
            final previous = matches[element];
            if (previous == null || _compareWeight(weight, previous) > 0) {
              matches[element] = weight;
            }
          }
        }
      } on FormatException {
        // 普通列表不允许丢掉坏成员后应用其余成员。
        continue;
      }
      for (final entry in matches.entries) {
        apply(entry.key, rule, entry.value);
      }
    }
  }
  for (final element in document.querySelectorAll('[style]')) {
    for (final rule in parseFlowCssStyleSheet(
      'x{${element.attributes['style']}}',
    ).topLevels.whereType<css.RuleSet>()) {
      apply(element, rule, const [1, 0, 0, 0]);
    }
  }
  return result.map(
    (element, values) => MapEntry(
      element,
      values.map((property, value) => MapEntry(property, value.declaration)),
    ),
  );
}

/// 仅解码章节适配器提供的栅格 data URI，禁止装饰触发网络或文件读取。
Uint8List? decodeFlowCssRaster(String value) {
  try {
    final data = Uri.tryParse(value)?.data;
    if (data == null ||
        !{
          'image/png',
          'image/jpeg',
          'image/gif',
          'image/webp',
          'image/bmp',
        }.contains(data.mimeType.toLowerCase())) {
      return null;
    }
    final bytes = data.contentAsBytes();
    return bytes.isEmpty ? null : bytes;
  } on FormatException {
    return null;
  }
}

/// CSS 栅格资源仅允许内联数据或适配器提供的本地相对引用。
/// [resolveLocal] 负责格式容器内的路径边界，不接收网络或 file URI。
Uint8List? resolveFlowCssRaster(
  String reference, {
  Uint8List? Function(String reference)? resolveLocal,
}) {
  final inline = decodeFlowCssRaster(reference);
  if (inline != null) return inline;
  final uri = Uri.tryParse(reference);
  if (uri == null ||
      uri.hasScheme ||
      uri.hasAuthority ||
      !RegExp(
        r'\.(png|jpe?g|gif|webp|bmp)$',
        caseSensitive: false,
      ).hasMatch(uri.path)) {
    return null;
  }
  final bytes = resolveLocal?.call(reference);
  return bytes == null || bytes.isEmpty ? null : bytes;
}
