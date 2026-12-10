import 'package:fbooks/data/reader/pdf_annotation_ranges.dart';
import 'package:fbooks/domain/reading/reading_highlight.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/reader/presentation/annotation_colors.dart';
import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';

/// 每个可见页独立加载文本层，缩放和批注更新复用同一次加载。
class PdfAnnotationsLayer extends StatefulWidget {
  const PdfAnnotationsLayer({
    super.key,
    required this.page,
    required this.annotations,
  });
  final PdfPage page;
  final List<ResolvedReadingHighlight> annotations;

  @override
  State<PdfAnnotationsLayer> createState() => _PdfAnnotationsLayerState();
}

class _PdfAnnotationsLayerState extends State<PdfAnnotationsLayer> {
  late Future<PdfPageText?> _text = widget.page.loadStructuredText();

  @override
  void didUpdateWidget(covariant PdfAnnotationsLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.page, widget.page)) {
      _text = widget.page.loadStructuredText();
    }
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: FutureBuilder(
      future: _text,
      builder: (context, snapshot) => CustomPaint(
        painter: _PdfAnnotationsPainter(
          widget.page,
          snapshot.data,
          widget.annotations,
        ),
        size: Size.infinite,
      ),
    ),
  );
}

class _PdfAnnotationsPainter extends CustomPainter {
  _PdfAnnotationsPainter(this.page, this.text, this.annotations);
  final PdfPage page;
  final PdfPageText? text;
  final List<ResolvedReadingHighlight> annotations;

  @override
  void paint(Canvas canvas, Size size) {
    final text = this.text;
    if (text == null) return;
    for (final annotation in annotations.reversed) {
      final locator = annotation.locator;
      if (locator is! PdfPageLocator) continue;
      for (final range in locator.textRanges.where(
        (range) => range.pageNumber == page.pageNumber,
      )) {
        final resolved = resolvePdfTextRange(range, text);
        if (resolved == null) continue;
        final paint = Paint()
          ..color = annotationColor(annotation.color).withValues(alpha: .35);
        for (final fragment in resolved.enumerateFragmentBoundingRects()) {
          canvas.drawRect(
            fragment.bounds.toRect(page: page, scaledPageSize: size),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PdfAnnotationsPainter oldDelegate) => true;
}
