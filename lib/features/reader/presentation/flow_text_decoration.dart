import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// 保留分页尺寸、排除正文坐标的装饰边界。
class FlowTextDecoration extends SingleChildRenderObjectWidget {
  const FlowTextDecoration({super.key, required super.child});

  @override
  RenderFlowTextDecoration createRenderObject(BuildContext context) =>
      RenderFlowTextDecoration();
}

/// 标记正文测量应跳过的装饰子树。
class RenderFlowTextDecoration extends RenderProxyBox {}
