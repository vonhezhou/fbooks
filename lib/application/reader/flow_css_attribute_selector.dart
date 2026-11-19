import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css_attribute_case.dart';
import 'package:fbooks/application/reader/flow_css_selector_source.dart';

String? flowCssAttributeSelectorText(
  css.Selector selector,
  css.AttributeSelector atom,
) {
  final span = selector.span;
  final source = flowCssSelectorSource(selector);
  final part = atom.span;
  if (span == null || source == null || part == null) return null;
  final start = part.start.offset - span.start.offset;
  final end = part.end.offset - span.start.offset;
  if (start < 0 || end <= start || end > source.length) return null;
  final text = source.substring(start, end);
  return text.startsWith('[') && text.endsWith(']') ? text : null;
}

FlowCssAttributeCase? flowCssAttributeSelectorCase(
  css.Selector selector,
  css.SimpleSelector atom,
) {
  if (atom is! css.AttributeSelector) return null;
  final text = flowCssAttributeSelectorText(selector, atom);
  if (text == null) return null;
  final token = parseFlowCssAttributeCase(text, 0);
  return token?.end == text.length ? token?.mode : null;
}
