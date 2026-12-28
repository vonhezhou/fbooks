import 'dart:math' as math;
import 'dart:ui';

/// 页面坐标到阅读视口的基础比例，不包含用户随后进行的局部放大。
double pageFitScale(Size page, Size viewport, {required bool fitWidth}) {
  final width = viewport.width / page.width;
  return fitWidth ? width : math.min(width, viewport.height / page.height);
}

/// 两端都按排版字号估算双击倍率。没有可靠文字时仍可查看插图细节。
const fixedReadingSize = 16;
const fixedDoubleTapMin = 2;
const fixedMagnificationMax = 4;

double fixedDoubleTapScale(double? size) => size == null
    ? fixedDoubleTapMin.toDouble()
    : (fixedReadingSize / size).clamp(
        fixedDoubleTapMin.toDouble(),
        fixedMagnificationMax.toDouble(),
      );
