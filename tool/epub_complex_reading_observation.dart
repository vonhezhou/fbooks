import 'package:fbooks/features/reader/presentation/flow_table_layout.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'epub_paint_visibility.dart';

/// 只记录实际裁剪内且可命中的表格和已解码图像，不把树内存在当作可见。
Map<String, int> observeEpubComplexContent(Element viewportElement) {
  final root = viewportElement.findRenderObject();
  var tables = 0;
  var images = 0;
  var visiblePixels = 0;
  var decodedInstances = 0;
  var pixelInstances = 0;
  Map<String, int> result() => {
    'tables': tables,
    'decodedImages': images,
    'visibleDecodedPixels': visiblePixels,
    // 实例像素和不等于独立内存分配；共享图像可能被多个节点引用。
    'decodedImageInstances': decodedInstances,
    'decodedPixelInstances': pixelInstances,
  };
  if (root is! RenderBox || !root.hasSize) {
    return result();
  }
  void visit(RenderObject object) {
    if (object is RenderImage && object.image != null) {
      decodedInstances++;
      pixelInstances += object.image!.width * object.image!.height;
    }
    if (object is RenderBox &&
        object.hasSize &&
        (object is RenderFlowTableLayout ||
            object is RenderImage && object.image != null)) {
      final bounds = visibleEpubPaintBounds(
        object,
        MatrixUtils.transformRect(
          object.getTransformTo(null),
          object.paintBounds,
        ),
        root,
      );
      if (!bounds.isEmpty) {
        var hit =
            [
              bounds.center,
              Offset(
                bounds.left + bounds.width / 4,
                bounds.top + bounds.height / 4,
              ),
              Offset(
                bounds.right - bounds.width / 4,
                bounds.bottom - bounds.height / 4,
              ),
            ].any((point) {
              final result = HitTestResult();
              RendererBinding.instance.hitTestInView(
                result,
                point,
                View.of(viewportElement).viewId,
              );
              return result.path.any(
                (entry) => identical(entry.target, object),
              );
            });
        if (!hit && object is RenderFlowTableLayout) {
          // 等高行的中心／四分位可能都落在行间内边距，改用真实单元格内容。
          void content(RenderObject child) {
            if (hit) return;
            if (child is RenderParagraph && child.hasSize) {
              final text = child.text.toPlainText();
              for (final box in child.getBoxesForSelection(
                TextSelection(baseOffset: 0, extentOffset: text.length),
              )) {
                final visible = visibleEpubPaintBounds(
                  child,
                  MatrixUtils.transformRect(
                    child.getTransformTo(null),
                    box.toRect(),
                  ),
                  root,
                );
                if (visible.isEmpty) continue;
                final hits = HitTestResult();
                RendererBinding.instance.hitTestInView(
                  hits,
                  visible.center,
                  View.of(viewportElement).viewId,
                );
                if (hits.path.any((entry) => identical(entry.target, object))) {
                  hit = true;
                  return;
                }
              }
            }
            child.visitChildren(content);
          }

          object.visitChildren(content);
        }
        if (hit) {
          if (object is RenderFlowTableLayout) tables++;
          if (object is RenderImage) {
            images++;
            visiblePixels += object.image!.width * object.image!.height;
          }
        }
      }
    }
    object.visitChildren(visit);
  }

  visit(root);
  return result();
}
