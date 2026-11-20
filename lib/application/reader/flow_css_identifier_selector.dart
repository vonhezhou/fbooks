import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_selector_source.dart';

/// 选择器名字的完整原始 token 与单次解码值；不从占位 AST 读取名字。
({String source, String value})? flowCssIdentifierSelector(
  css.Selector selector,
  css.SimpleSelector atom,
) {
  final marker = atom is css.IdSelector
      ? '#'
      : atom is css.ClassSelector
      ? '.'
      : atom is css.ElementSelector && !atom.isWildcard && !atom.isThis
      ? ''
      : atom is css.PseudoClassSelector &&
            atom is! css.PseudoClassFunctionSelector
      ? ':'
      : null;
  final source = flowCssSelectorSource(selector);
  final span = selector.span, part = atom.span;
  if (marker == null || source == null || span == null || part == null) {
    return null;
  }
  final start = part.start.offset - span.start.offset;
  final end = part.end.offset - span.start.offset;
  if (start < 0 || end <= start || end > source.length) {
    return null;
  }
  final text = source.substring(start, end);
  final nameStart = marker == '.' || marker == ':'
      ? skipFlowCssComments(text, marker.length)
      : marker.length;
  final token = nameStart == null
      ? null
      : consumeFlowCssIdentifier(text, nameStart);
  if (!text.startsWith(marker) || token == null || token.end != text.length) {
    return null;
  }
  return (source: text, value: token.value);
}

bool flowCssIdentifierSelectorControlled(
  css.Selector selector,
  css.SimpleSelector atom,
) {
  final part = atom is css.NegationSelector ? atom.negationArg : atom;
  if (part is css.NamespaceSelector) {
    final source = flowCssSelectorSource(selector);
    final span = selector.span, inner = part.span;
    if (source == null || span == null || inner == null) {
      return false;
    }
    final start = inner.start.offset - span.start.offset;
    final end = inner.end.offset - span.start.offset;
    return start >= 0 &&
        end >= start &&
        end <= source.length &&
        source.substring(start, end).contains(r'\');
  }
  final source = part == null
      ? null
      : flowCssIdentifierSelector(selector, part)?.source;
  return source != null && (source.contains(r'\') || source.contains('/*'));
}
