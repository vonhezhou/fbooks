import 'package:fbooks/features/reader/presentation/reader_image.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// 检查活动正文中已挂载的栅格图，元数据／错误占位不算解码完成。
Map<String, int> observeEpubRasterImages(Element root) {
  var total = 0;
  var decoded = 0;
  void visit(Element element) {
    if (element.widget case ReaderImage(:final mediaType)) {
      if (mediaType == 'image/svg+xml') return;
      total++;
      var ready = false;
      void image(RenderObject object) {
        if (object is RenderImage && object.image != null) ready = true;
        object.visitChildren(image);
      }

      final object = element.findRenderObject();
      if (object != null) image(object);
      if (ready) decoded++;
      return;
    }
    element.visitChildElements(visit);
  }

  visit(root);
  return {
    'rasterImages': total,
    'decodedRasterImages': decoded,
    'pendingRasterImages': total - decoded,
  };
}
