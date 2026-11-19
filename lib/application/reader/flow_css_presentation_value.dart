import 'package:fbooks/application/reader/flow_css_identifier.dart';
import 'package:fbooks/application/reader/flow_list_marker.dart';

const flowCssListStyleProperties = {
  'list-style-image',
  'list-style-position',
  'list-style-type',
};
final _listImageUrl = RegExp(
  r'''url\(\s*(?:"([^"]*)"|'([^']*)'|([^)]*))\s*\)''',
  caseSensitive: false,
);

Map<String, String> expandFlowCssPresentationDeclarations(
  String property,
  String value, {
  String? Function(String)? counterName,
}) {
  if (property == 'direction' &&
      !const {
        'ltr',
        'rtl',
        'initial',
        'inherit',
        'unset',
      }.contains(value.toLowerCase())) {
    return const {};
  }
  if (property == 'direction') return {property: value.toLowerCase()};
  final keyword = (parseFlowCssIdentifier(value) ?? value.trim()).toLowerCase();
  if (property == 'vertical-align') {
    return const {
          'top',
          'middle',
          'bottom',
          'baseline',
          'sub',
          'super',
          'initial',
          'inherit',
          'unset',
        }.contains(keyword)
        ? {property: keyword}
        : const {};
  }
  if (property == 'text-align') {
    return const {
          'left',
          'right',
          'start',
          'end',
          'center',
          'justify',
          'initial',
          'inherit',
          'unset',
        }.contains(keyword)
        ? {property: keyword}
        : const {};
  }
  if (property == 'list-style-position') {
    return const {
          'inside',
          'outside',
          'initial',
          'inherit',
          'unset',
        }.contains(keyword)
        ? {property: keyword}
        : const {};
  }
  if (property == 'list-style-image') {
    if (const {'none', 'initial', 'inherit', 'unset'}.contains(keyword)) {
      return {property: keyword};
    }
    final reference = value.trim();
    return parseFlowCssListImageReference(reference) != null
        ? {property: reference}
        : const {};
  }
  if (property == 'list-style-type') {
    if (counterName?.call(value) case final name?) return {property: name};
    return flowListStyleTypes.contains(keyword) ||
            const {'initial', 'inherit', 'unset'}.contains(keyword)
        ? {property: keyword}
        : const {};
  }
  if (property != 'list-style') return {property: value};
  if (keyword.isEmpty) return const {};
  if (const {'inherit', 'unset'}.contains(keyword)) {
    return {
      for (final property in flowCssListStyleProperties) property: 'inherit',
    };
  }
  if (keyword == 'initial') {
    return {
      'list-style-image': 'none',
      'list-style-position': 'outside',
      'list-style-type': 'disc',
    };
  }
  final matches = _listImageUrl.allMatches(value).toList();
  if (matches.length > 1) return const {};
  final image = matches.isEmpty ? null : matches.single.group(0);
  final remainder = matches.isEmpty
      ? value
      : value.replaceRange(matches.single.start, matches.single.end, '');
  String? type;
  String? position;
  var none = 0;
  var offset = 0;
  while (offset < remainder.length) {
    offset = skipFlowCssSpace(remainder, offset);
    if (offset == remainder.length) break;
    final identifier = consumeFlowCssIdentifier(remainder, offset);
    if (identifier == null) return const {};
    final original = remainder.substring(offset, identifier.end);
    final token = identifier.value.toLowerCase();
    offset = identifier.end;
    if (token == 'none') {
      none++;
    } else if (const {'inside', 'outside'}.contains(token)) {
      if (position != null) return const {};
      position = token;
    } else if (counterName?.call(original) != null ||
        flowListStyleTypes.contains(token)) {
      if (type != null) return const {};
      type = counterName?.call(original) ?? token;
    } else {
      return const {};
    }
  }
  if (none > 2 ||
      none > 1 && (image != null || type != null) ||
      none > 0 && image != null && type != null) {
    return const {};
  }
  return {
    'list-style-image': image ?? 'none',
    'list-style-position': position ?? 'outside',
    'list-style-type': type ?? (none > 0 ? 'none' : 'disc'),
  };
}

String? parseFlowCssListImageReference(String source) {
  final value = source.trim();
  final match = _listImageUrl.firstMatch(value);
  if (match == null || match.start != 0 || match.end != value.length) {
    return null;
  }
  return (match[1] ?? match[2] ?? match[3]!).trim();
}
