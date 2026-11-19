import 'package:fbooks/application/reader/flow_css_background_geometry.dart';
import 'package:fbooks/application/reader/flow_css_color.dart';
import 'package:fbooks/application/reader/flow_css_image_value.dart';
import 'package:fbooks/application/reader/flow_css_length.dart';

class FlowCssBackgroundShorthandValue {
  const FlowCssBackgroundShorthandValue({
    required this.imageValues,
    required this.colorValues,
    required this.supported,
  });
  final Map<String, String> imageValues;
  final Map<String, String> colorValues;
  final bool supported;
}

// 保留既有的分量降级：几何超出范围仍可使用颜色；未知颜色语法不覆盖旧色。
Map<String, String> _colorValues(List<String> components) {
  String? color;
  for (final token in components) {
    if (parseFlowCssColor(token) != null) {
      if (color != null) return const {};
      color = token;
    } else if (!const {
          'none',
          '/',
          'repeat',
          'repeat-x',
          'repeat-y',
          'no-repeat',
          'auto',
          'cover',
          'contain',
          'scroll',
          'fixed',
          'local',
          'left',
          'right',
          'top',
          'bottom',
          'center',
          'border-box',
          'padding-box',
          'content-box',
        }.contains(token.toLowerCase()) &&
        !token.toLowerCase().startsWith('url(') &&
        parseFlowCssBackgroundPosition(token) == null &&
        parseFlowCssLength(token, allowNegative: true) == null) {
      return const {};
    }
  }
  return {'background-color': color ?? 'transparent'};
}

FlowCssBackgroundShorthandValue parseFlowCssBackgroundShorthand(String source) {
  final keyword = source.trim().toLowerCase();
  if (flowCssBackgroundGlobalKeywords.contains(keyword)) {
    return FlowCssBackgroundShorthandValue(
      imageValues: keyword == 'inherit'
          ? {
              for (final property in flowCssBackgroundInitialValues.keys)
                property: 'inherit',
            }
          : flowCssBackgroundInitialValues,
      colorValues: {'background-color': keyword},
      supported: true,
    );
  }
  final components = splitFlowCssComponents(source);
  final colors = components == null || components.isEmpty
      ? const <String, String>{}
      : _colorValues(components);
  FlowCssBackgroundShorthandValue unsupported() =>
      FlowCssBackgroundShorthandValue(
        imageValues: flowCssBackgroundInitialValues,
        colorValues: colors,
        supported: false,
      );
  if (components == null || components.isEmpty) return unsupported();
  final values = {...flowCssBackgroundInitialValues};
  var image = false,
      repeat = false,
      attachment = false,
      position = false,
      color = false;
  final boxes = <String>[];
  for (var index = 0; index < components.length; index++) {
    final part = components[index];
    final token = part.toLowerCase();
    if (parseFlowCssColor(part) != null) {
      if (color) return unsupported();
      color = true;
    } else if (token == 'none' || parseFlowCssImageReference(part) != null) {
      if (image) return unsupported();
      image = true;
      values['background-image'] = token == 'none' ? 'none' : part;
    } else if (const {
      'repeat',
      'repeat-x',
      'repeat-y',
      'no-repeat',
    }.contains(token)) {
      if (repeat) return unsupported();
      repeat = true;
      var repeatValue = token;
      if (const {'repeat', 'no-repeat'}.contains(token) &&
          index + 1 < components.length &&
          const {
            'repeat',
            'no-repeat',
          }.contains(components[index + 1].toLowerCase())) {
        repeatValue = '$token ${components[++index].toLowerCase()}';
      }
      values['background-repeat'] = parseFlowCssBackgroundRepeat(repeatValue)!;
    } else if (const {'scroll', 'fixed', 'local'}.contains(token)) {
      if (attachment) return unsupported();
      attachment = true;
      values['background-attachment'] = token;
    } else if (const {
      'border-box',
      'padding-box',
      'content-box',
    }.contains(token)) {
      if (boxes.length == 2) return unsupported();
      boxes.add(token);
    } else if (parseFlowCssBackgroundPosition(token) != null) {
      if (position) return unsupported();
      position = true;
      final parts = [token];
      if (index + 1 < components.length &&
          parseFlowCssBackgroundPosition(components[index + 1]) != null) {
        parts.add(components[++index].toLowerCase());
      }
      if (parseFlowCssBackgroundPosition(parts.join(' ')) == null) {
        return unsupported();
      }
      values['background-position'] = parts.join(' ');
      if (index + 1 < components.length && components[index + 1] == '/') {
        index += 2;
        if (index >= components.length) return unsupported();
        final size = components[index].toLowerCase();
        if (!const {'auto', 'cover', 'contain'}.contains(size)) {
          return unsupported();
        }
        values['background-size'] = size;
        if (size == 'auto' &&
            index + 1 < components.length &&
            components[index + 1].toLowerCase() == 'auto') {
          index++;
          values['background-size'] = 'auto auto';
        }
      }
    } else {
      return unsupported();
    }
  }
  if (boxes.isNotEmpty) {
    values['background-origin'] = boxes.first;
    values['background-clip'] = boxes.last;
  }
  if (flowCssBackgroundGeometryProperties.any(
    (property) =>
        !flowCssBackgroundGeometrySupport(property, values[property]!),
  )) {
    return unsupported();
  }
  return FlowCssBackgroundShorthandValue(
    imageValues: values,
    colorValues: colors,
    supported: true,
  );
}
