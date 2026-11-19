import 'dart:typed_data';

import 'package:fbooks/features/reader/presentation/reader_list_image_marker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final direction in TextDirection.values) {
    for (final marker in ['12.', '-12345.', 'xviii.', '']) {
      testWidgets(
        'damaged marker keeps complete fallback inside fixed box $direction $marker',
        (tester) async {
          const key = Key('marker');
          final bytes = Uint8List.fromList([1, 2, 3]);
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Directionality(
                  textDirection: direction,
                  child: Center(
                    child: ReaderListImageMarker(
                      key: key,
                      bytes: bytes,
                      size: 18,
                      fallback: marker,
                      fallbackStyle: const TextStyle(fontSize: 18, height: 1.7),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.runAsync(
            () => precacheImage(
              MemoryImage(bytes),
              tester.element(find.byKey(key)),
              onError: (_, _) {},
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.getSize(find.byKey(key)), const Size(18, 18));
          final paragraph = tester.renderObject<RenderParagraph>(
            find.descendant(
              of: find.byKey(key),
              matching: find.byType(RichText),
            ),
          );
          expect(paragraph.text.toPlainText(), marker);
          expect(paragraph.didExceedMaxLines, isFalse);
          final markerBox = tester.renderObject<RenderBox>(find.byKey(key));
          final transform = paragraph.getTransformTo(markerBox);
          for (final box in paragraph.getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: marker.length),
          )) {
            final bounds = MatrixUtils.transformRect(transform, box.toRect());
            // 字形选择框与段落布局宽度有亚像素取整差异，按半个逻辑像素验界。
            expect(bounds.left, greaterThanOrEqualTo(-.5));
            expect(bounds.top, greaterThanOrEqualTo(-.5));
            expect(bounds.right, lessThanOrEqualTo(18.5));
            expect(bounds.bottom, lessThanOrEqualTo(18.5));
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
