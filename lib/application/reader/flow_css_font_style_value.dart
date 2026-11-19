import 'package:fbooks/application/reader/flow_css_identifier.dart';

String? parseFlowCssFontStyle(String value) {
  final keyword = parseFlowCssIdentifier(value)?.toLowerCase();
  return const {
        'normal',
        'italic',
        'oblique',
        'initial',
        'inherit',
        'unset',
      }.contains(keyword)
      ? keyword
      : null;
}
