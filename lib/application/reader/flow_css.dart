import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_media.dart';

import 'package:csslib/visitor.dart' as css;
import 'package:html/dom.dart' as dom;

/// 保留原始十六进制色值的 CSS 打印器，供清理与受控级联共用。
class FlowCssPrinter extends css.CssPrinter {
  @override
  void visitRuleSet(css.RuleSet node) {
    if (node is FlowCssCounterStyleRule) {
      emit('@counter-style ${serializeFlowCssIdentifier(node.name)} {');
      node.declarationGroup.visit(this);
      emit('}');
    } else {
      super.visitRuleSet(node);
    }
  }

  @override
  void visitHexColorTerm(css.HexColorTerm node) {
    final original = node.span?.text;
    // csslib 的旧式压缩会把四位 CSS RGBA 当作两通道十六进制，保留原词法。
    if (original != null && RegExp(r'^#[0-9a-fA-F]+$').hasMatch(original)) {
      emit(original);
    } else {
      super.visitHexColorTerm(node);
    }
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
    for (var i = 0; i < weight.length; i++) {
      if (weight[i] != previous.weight[i]) {
        return weight[i] > previous.weight[i];
      }
    }
    return order >= previous.order;
  }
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

  void apply(dom.Element element, css.RuleSet rule, List<int> weight) {
    for (final declaration
        in rule.declarationGroup.declarations.whereType<css.Declaration>()) {
      final expanded = declarations.putIfAbsent(declaration, () {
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
    for (final rule in flowCssScreenRules(
      parseFlowCssStyleSheet(style.text).topLevels,
    ).whereType<css.RuleSet>()) {
      if (rule is FlowCssCounterStyleRule) continue;
      for (final selector
          in rule.selectorGroup?.selectors ?? <css.Selector>[]) {
        final text = selector.span?.text;
        if (text == null || text.contains(RegExp(r'[:\\]'))) continue;
        final attributes = RegExp(r'\[[^\]]*\]');
        final plain = text.replaceAll(attributes, '');
        final weight = [
          0,
          RegExp(r'#[^\s.#>+~\[]+').allMatches(plain).length,
          RegExp(r'\.[^\s.#>+~\[]+').allMatches(plain).length +
              attributes.allMatches(text).length,
          RegExp(r'(^|[\s>+~])([^\s.#>+~\[]+)')
              .allMatches(plain)
              .where((match) => match.group(2) != '*')
              .length,
        ];
        try {
          for (final element in document.querySelectorAll(text)) {
            apply(element, rule, weight);
          }
        } on FormatException {
          // 超出受控选择器范围的声明由其余可用样式和语义继承补足。
        }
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
