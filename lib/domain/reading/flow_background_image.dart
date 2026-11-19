import 'dart:typed_data';

enum FlowBackgroundFit { natural, cover, contain }

enum FlowBackgroundRepeat { both, horizontal, vertical, none }

/// 格式适配器解析后的单层栅格背景，不携带 CSS 或资源地址。
class FlowBackgroundImage {
  const FlowBackgroundImage({
    required this.bytes,
    this.fit = FlowBackgroundFit.natural,
    this.repeat = FlowBackgroundRepeat.both,
    this.x = 0,
    this.y = 0,
  });
  final Uint8List bytes;
  final FlowBackgroundFit fit;
  final FlowBackgroundRepeat repeat;
  final double x;
  final double y;
}
