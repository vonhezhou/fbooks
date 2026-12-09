import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

Rect _globalSemanticsRect(SemanticsNode node) {
  var rect = node.rect;
  SemanticsNode? current = node;
  while (current != null) {
    if (current.transform != null) {
      rect = MatrixUtils.transformRect(current.transform!, rect);
    }
    current = current.parent;
  }
  return rect;
}

void main() {
  for (final explicit in [false, true]) {
    testWidgets('祖先语义边界增减后按钮坐标保持 explicit=$explicit', (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      final handle = tester.ensureSemantics();
      final state = ValueNotifier(false);
      try {
        const key = ValueKey('button');
        final child = Padding(
          padding: const EdgeInsets.only(top: 8),
          child: IconButton(
            key: key,
            tooltip: 'target',
            onPressed: () {},
            icon: const Icon(Icons.close),
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: 32),
                child: ValueListenableBuilder<bool>(
                  valueListenable: state,
                  child: child,
                  builder: (context, value, child) => Semantics(
                    container: value,
                    explicitChildNodes: explicit,
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        );
        final target = find.byKey(key);
        final before = _globalSemanticsRect(tester.getSemantics(target));
        expect(before, tester.getRect(target));
        // 按钮与布局不变，只有祖先是否生成独立语义节点发生变化。
        for (final boundary in [true, false, true, false]) {
          state.value = boundary;
          await tester.pump();
          expect(tester.getRect(target), before);
          expect(_globalSemanticsRect(tester.getSemantics(target)), before);
        }
      } finally {
        handle.dispose();
        state.dispose();
      }
    });
  }
}
