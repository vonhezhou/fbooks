import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_list_marker.dart';

const flowCounterStyleGlobalKeywords = {
  'initial',
  'inherit',
  'unset',
  'revert',
  'revert-layer',
  'default',
};

String canonicalFlowCounterStyleName(String name) =>
    flowListStyleTypes.contains(name.toLowerCase()) ? name.toLowerCase() : name;

String? parseFlowCounterStyleName(String source) {
  final value = parseFlowCssIdentifier(source);
  return value == null ||
          flowCounterStyleGlobalKeywords.contains(value.toLowerCase()) ||
          value.toLowerCase() == 'none'
      ? null
      : canonicalFlowCounterStyleName(value);
}
