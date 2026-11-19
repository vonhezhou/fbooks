import 'package:fbooks/application/reader/flow_css.dart';
import 'package:html/dom.dart' as dom;

/// 横排配置的方向级联，根方向在章节加载后仍可由阅读偏好选择。
class FlowCssDirection {
  FlowCssDirection(dom.Document document)
    : _styles = resolveFlowCss(
        document,
        properties: const {'direction'},
        expandDeclaration: (property, value) =>
            property == 'direction' &&
                !const {
                  'ltr',
                  'rtl',
                  'inherit',
                  'unset',
                  'initial',
                }.contains(value.toLowerCase())
            ? const {}
            : {property: value},
      );
  final Map<dom.Element, Map<String, String>> _styles;
  final _cache = <(dom.Element, bool), bool>{};

  bool rightToLeft(dom.Element element, {required bool rootRightToLeft}) =>
      _cache.putIfAbsent((element, rootRightToLeft), () {
        final value = _styles[element]?['direction']?.toLowerCase();
        if (value == 'rtl') return true;
        if (value == 'ltr' || value == 'initial') return false;
        if (value != 'inherit' && value != 'unset') {
          final attribute = element.attributes['dir']?.toLowerCase();
          if (attribute == 'rtl') return true;
          if (attribute == 'ltr') return false;
        }
        return element.parent == null
            ? rootRightToLeft
            : rightToLeft(element.parent!, rootRightToLeft: rootRightToLeft);
      });

  String physicalProperty(
    dom.Element element,
    String property, {
    required bool rootRightToLeft,
  }) {
    final match = RegExp(
      r'^(padding|border|margin)-(inline|block)-(start|end)(.*)$',
    ).firstMatch(property);
    if (match == null) return property;
    final start = match[3] == 'start';
    final edge = match[2] == 'block'
        ? (start ? 'top' : 'bottom')
        : (rightToLeft(element, rootRightToLeft: rootRightToLeft) == start
              ? 'right'
              : 'left');
    return '${match[1]}-$edge${match[4]}';
  }
}
