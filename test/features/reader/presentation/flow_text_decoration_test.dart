import 'package:fbooks/features/reader/presentation/flow_text_decoration.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'outside decoration keeps natural glyphs and baseline with zero inline width',
    (tester) async {
      for (final direction in TextDirection.values) {
        for (final outside in [false, true, false]) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Align(
                  alignment: Alignment.topLeft,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(100, 40, 100, 0),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      textDirection: direction,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        FlowTextDecoration(
                          key: const Key('decoration'),
                          outside: outside,
                          direction: direction,
                          child: const Text(
                            'Long marker',
                            key: Key('marker'),
                            style: TextStyle(fontSize: 20),
                          ),
                        ),
                        const Text(
                          'Body',
                          key: Key('body'),
                          style: TextStyle(fontSize: 20),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          final box = tester.renderObject<RenderFlowTextDecoration>(
            find.byKey(const Key('decoration')),
          );
          final marker = tester.renderObject<RenderParagraph>(
            find.byKey(const Key('marker')),
          );
          final body = tester.renderObject<RenderParagraph>(
            find.byKey(const Key('body')),
          );
          expect(box.size.width, outside ? 0 : marker.size.width);
          expect(box.size.height, marker.size.height);
          expect(box.getDryLayout(const BoxConstraints()), box.size);
          expect(
            box.getDryBaseline(const BoxConstraints(), TextBaseline.alphabetic),
            marker.getDryBaseline(marker.constraints, TextBaseline.alphabetic)!,
          );
          expect(
            marker
                .localToGlobal(
                  Offset(
                    0,
                    marker.getDryBaseline(
                      marker.constraints,
                      TextBaseline.alphabetic,
                    )!,
                  ),
                )
                .dy,
            body
                .localToGlobal(
                  Offset(
                    0,
                    body.getDryBaseline(
                      body.constraints,
                      TextBaseline.alphabetic,
                    )!,
                  ),
                )
                .dy,
          );
          expect(
            box.getMinIntrinsicWidth(100),
            outside ? 0 : marker.getMinIntrinsicWidth(100),
          );
          expect(
            box.getMaxIntrinsicHeight(0),
            marker.getMaxIntrinsicHeight(outside ? double.infinity : 0),
          );
          final markerRect = marker.localToGlobal(Offset.zero) & marker.size;
          final bodyRect = body.localToGlobal(Offset.zero) & body.size;
          expect(
            direction == TextDirection.ltr ? markerRect.right : markerRect.left,
            closeTo(
              direction == TextDirection.ltr ? bodyRect.left : bodyRect.right,
              .01,
            ),
          );
          expect(box.paintBounds.width, marker.size.width);
          expect(tester.takeException(), isNull);
        }
      }
    },
  );
}
