import 'package:fbooks/application/reader/flow_css_attribute_value.dart';

export 'package:fbooks/application/reader/flow_css_identifier.dart'
    show flowCssAsciiLowercase;

enum FlowCssAttributeCase { insensitive, sensitive }

class FlowCssAttributeCaseToken {
  const FlowCssAttributeCaseToken(this.mode, this.flagOffset, this.end);
  final FlowCssAttributeCase mode;
  final int flagOffset;
  final int end;
}

/// 完整非命名空间属性中的 i／s；标识符与注释边界共用字段解析。
FlowCssAttributeCaseToken? parseFlowCssAttributeCase(String source, int start) {
  final token = parseFlowCssAttributeValue(source, start);
  if (token == null || token.flag == null) {
    return null;
  }
  return FlowCssAttributeCaseToken(
    token.flag == 'i'
        ? FlowCssAttributeCase.insensitive
        : FlowCssAttributeCase.sensitive,
    token.flagOffset!,
    token.end,
  );
}

/// HTML 规范指定的默认 ASCII 不区分大小写值；显式 s 可覆盖。
/// https://html.spec.whatwg.org/multipage/semantics-other.html#case-sensitivity-of-selectors
bool flowCssHtmlAttributeValueInsensitive(String name) => const {
  'accept',
  'accept-charset',
  'align',
  'alink',
  'axis',
  'bgcolor',
  'charset',
  'checked',
  'clear',
  'codetype',
  'color',
  'compact',
  'declare',
  'defer',
  'dir',
  'direction',
  'disabled',
  'enctype',
  'face',
  'frame',
  'hreflang',
  'http-equiv',
  'lang',
  'language',
  'link',
  'media',
  'method',
  'multiple',
  'nohref',
  'noresize',
  'noshade',
  'nowrap',
  'readonly',
  'rel',
  'rev',
  'rules',
  'scope',
  'scrolling',
  'selected',
  'shape',
  'target',
  'text',
  'type',
  'valign',
  'valuetype',
  'vlink',
}.contains(name);
