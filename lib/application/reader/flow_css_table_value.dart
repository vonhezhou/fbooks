import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_css_length.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:fbooks/domain/reading/flow_document.dart';

String? parseFlowCssTableBorderModel(String value) {
  final keyword = parseFlowCssIdentifier(value)?.toLowerCase();
  return const {
        'separate',
        'collapse',
        'initial',
        'inherit',
        'unset',
      }.contains(keyword)
      ? keyword
      : null;
}

String? parseFlowCssEmptyCells(String value) {
  final keyword = parseFlowCssIdentifier(value)?.toLowerCase();
  return const {'show', 'hide', 'initial', 'inherit', 'unset'}.contains(keyword)
      ? keyword
      : null;
}

FlowTableSpacing? parseFlowCssTableSpacing(String source, {double scale = 1}) {
  final parts = source
      .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), ' ')
      .trim()
      .split(RegExp(r'\s+'));
  if (parts.isEmpty || parts.length > 2) return null;
  final values = [
    for (final part in parts) parseFlowCssLength(part, scale: scale),
  ];
  if (values.any(
    (value) => value == null || value.unit == FlowLengthUnit.percent,
  )) {
    return null;
  }
  return FlowTableSpacing(horizontal: values.first!, vertical: values.last!);
}
