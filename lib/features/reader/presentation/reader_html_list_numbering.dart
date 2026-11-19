import 'package:flutter_html/flutter_html.dart';

/// 将 HTML 的显式列表序号映射到渲染器计数，不改写正文或标记样式。
class ReaderHtmlListNumberingExtension extends HtmlExtension {
  const ReaderHtmlListNumberingExtension();

  @override
  Set<String> get supportedTags => const {};

  @override
  bool matches(ExtensionContext context) =>
      context.currentStep == CurrentStep.preProcessing &&
      context.elementName == 'ol';

  @override
  void beforeProcessing(ExtensionContext context) {
    final list = context.styledElement!;
    final items = list.children.where((child) => child.name == 'li');
    if (!context.attributes.containsKey('start') &&
        !context.attributes.containsKey('reversed') &&
        items.every((item) => !item.attributes.containsKey('value'))) {
      return;
    }
    final step = context.attributes.containsKey('reversed') ? -1 : 1;
    final start =
        _integer(context.attributes['start']) ??
        (step == -1 ? items.length : 1);
    var previous = start - step;
    list.style.counterReset = {
      ...?list.style.counterReset,
      'list-item': previous,
    };
    for (final item in items) {
      final value = _integer(item.attributes['value']) ?? previous + step;
      item.style.counterIncrement = {
        ...?item.style.counterIncrement,
        'list-item': value - previous,
      };
      previous = value;
    }
  }
}

int? _integer(String? value) {
  if (value == null) return null;
  final trimmed = value.trim();
  if (!RegExp(r'^[+-]?[0-9]+$').hasMatch(trimmed)) return null;
  return int.tryParse(trimmed);
}
