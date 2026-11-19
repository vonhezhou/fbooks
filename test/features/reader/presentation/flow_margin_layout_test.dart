import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/reader/flow_margin_collapse.dart';
import 'package:fbooks/features/reader/presentation/flow_margin_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/source_visual_capture.dart';

void main() {
  setUpAll(loadSourcePreviewFonts);
  FlowMarginNode<String> leaf(
    String value, {
    double before = 0,
    double after = 0,
  }) => FlowMarginNode(
    value: value,
    before: before,
    after: after,
    hasContent: true,
  );
  Widget tile(String key, double height) => SizedBox(
    key: ValueKey(key),
    height: height,
    child: const ColoredBox(color: Colors.green),
  );

  testWidgets(
    'native layout retains collapsed gaps and independent empty-box border positions',
    (tester) async {
      final plan = collapseFlowMargins(
        FlowMarginNode(
          value: 'root',
          collapseStart: false,
          collapseEnd: false,
          children: [
            leaf('a', after: 20),
            const FlowMarginNode(value: 'empty', before: 100, after: -90),
            leaf('b', before: 30),
          ],
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 300,
                child: FlowMarginLayout(
                  key: const Key('layout'),
                  children: [
                    for (var i = 0; i < plan.children.length; i++)
                      FlowMarginLayoutItem(
                        plan: plan.children[i],
                        child: tile(plan.children[i].value, i == 1 ? 0 : 10),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.getTopLeft(find.byKey(const ValueKey('a'))).dy, 0);
      expect(tester.getTopLeft(find.byKey(const ValueKey('empty'))).dy, 110);
      expect(tester.getTopLeft(find.byKey(const ValueKey('b'))).dy, 20);
      expect(
        tester.getSize(find.byKey(const Key('layout'))),
        const Size(300, 30),
      );
      final box = tester.renderObject<RenderBox>(
        find.byKey(const Key('layout')),
      );
      expect(
        box.getDryLayout(const BoxConstraints.tightFor(width: 300)),
        box.size,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'negative margins paint and receive pointer events outside a zero-height flow box',
    (tester) async {
      tester.view.physicalSize = const Size(360, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final plan = collapseFlowMargins(leaf('link', before: -20));
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(30, 60, 30, 30),
                child: FlowMarginLayout(
                  key: const Key('layout'),
                  children: [
                    FlowMarginLayoutItem(
                      plan: plan,
                      left: -20,
                      right: -10,
                      child: GestureDetector(
                        onTap: () => taps++,
                        child: tile('link', 20),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final layout = tester.getRect(find.byKey(const Key('layout')));
      final link = tester.getRect(find.byKey(const ValueKey('link')));
      expect(layout.height, 0);
      expect(link, Rect.fromLTWH(layout.left - 20, layout.top - 20, 330, 20));
      final target = Offset(link.left + 5, link.center.dy);
      expect(layout.contains(target), isFalse);
      await tester.tapAt(target);
      await tester.pump();
      expect(taps, 1);
      final box = tester.renderObject<RenderBox>(
        find.byKey(const Key('layout')),
      );
      expect(box.paintBounds.top, -20);
      expect(box.paintBounds.left, -20);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'border, padding and background have separate boxes and decorative semantics',
    (tester) async {
      final handle = tester.ensureSemantics();

      final plan = collapseFlowMargins(leaf('body', before: 12, after: 8));
      var backgroundTaps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 300,
                child: FlowMarginLayout(
                  key: const Key('layout'),
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: Colors.blue,
                    border: Border.all(color: Colors.red, width: 3),
                  ),
                  background: GestureDetector(
                    onTap: () => backgroundTaps++,
                    child: Semantics(
                      label: 'Decorative background',
                      child: const ColoredBox(
                        key: Key('background'),
                        color: Colors.yellow,
                      ),
                    ),
                  ),
                  children: [
                    FlowMarginLayoutItem(
                      plan: plan,
                      left: 4,
                      right: 6,
                      child: SizedBox(
                        key: const Key('content'),
                        height: 10,
                        child: const Text('Body'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      expect(
        tester.getSize(find.byKey(const Key('layout'))),
        const Size(300, 46),
      );
      expect(
        tester.getRect(find.byKey(const Key('background'))),
        const Rect.fromLTWH(3, 3, 294, 40),
      );
      expect(
        tester.getRect(find.byKey(const Key('content'))),
        const Rect.fromLTWH(12, 20, 274, 10),
      );
      expect(find.bySemanticsLabel('Decorative background'), findsNothing);
      expect(find.bySemanticsLabel('Body'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pump();
      expect(backgroundTaps, 0);
      expect(tester.takeException(), isNull);
      handle.dispose();
    },
  );

  testWidgets(
    'document root includes nested visual overflow without changing sibling flow',
    (tester) async {
      final plan = collapseFlowMargins(
        FlowMarginNode(
          value: 'root',
          collapseStart: false,
          collapseEnd: false,
          children: [
            FlowMarginNode(
              value: 'group',
              collapseStart: false,
              collapseEnd: false,
              children: [leaf('overflow', after: -50)],
            ),
            leaf('following', before: 10),
          ],
        ),
      );
      for (final include in [false, true, false]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 300,
                  child: FlowMarginLayout(
                    key: const Key('document'),
                    includePaintOverflow: include,
                    children: [
                      FlowMarginLayoutItem(
                        plan: plan.children.first,
                        child: FlowMarginLayout(
                          key: const Key('nested'),
                          children: [
                            FlowMarginLayoutItem(
                              plan: plan.children.first.children.single,
                              child: tile('overflow', 20),
                            ),
                          ],
                        ),
                      ),
                      FlowMarginLayoutItem(
                        plan: plan.children.last,
                        child: tile('following', 5),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        expect(tester.getSize(find.byKey(const Key('nested'))).height, 0);
        expect(
          tester.getTopLeft(find.byKey(const ValueKey('following'))).dy,
          10,
        );
        final box = tester.renderObject<RenderBox>(
          find.byKey(const Key('document')),
        );
        expect(box.size.height, include ? 20 : 15);
        expect(
          box.getDryLayout(const BoxConstraints.tightFor(width: 300)),
          box.size,
        );
        expect(box.paintBounds.bottom, 20);
        expect(tester.takeException(), isNull);
      }
    },
  );

  for (final width in [390.0, 800.0, 1280.0]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'nested margin boxes reflow and paint at $width $brightness',
        (tester) async {
          tester.view.physicalSize = Size(width, 600);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final plan = collapseFlowMargins(
            FlowMarginNode(
              value: 'root',
              collapseStart: false,
              collapseEnd: false,
              children: [
                leaf('First block', before: 8, after: 24),
                FlowMarginNode(
                  value: 'group',
                  before: 20,
                  after: -6,
                  collapseStart: false,
                  collapseEnd: false,
                  children: [
                    leaf('Nested paragraph', before: 18, after: 10),
                    const FlowMarginNode(
                      value: 'empty',
                      before: 30,
                      after: -20,
                    ),
                    leaf('Final nested paragraph', before: 12, after: 8),
                  ],
                ),
                leaf('Last block', before: 5, after: 3),
              ],
            ),
          );
          Widget build(FlowMarginPlan<String> value) => FlowMarginLayout(
            padding: value.value == 'group'
                ? const EdgeInsets.all(12)
                : EdgeInsets.zero,
            decoration: value.value == 'group'
                ? BoxDecoration(
                    color: brightness == Brightness.dark
                        ? const Color(0xff16324f)
                        : const Color(0xffdbeafe),
                    border: Border.all(color: Colors.blue, width: 2),
                  )
                : null,
            children: [
              for (final child in value.children)
                FlowMarginLayoutItem(
                  plan: child,
                  left: child.value == 'group' ? 16 : 0,
                  right: child.value == 'group' ? 8 : 0,
                  child: child.children.isNotEmpty
                      ? build(child)
                      : SizedBox(
                          height: child.through ? 0 : 40,
                          child: child.through
                              ? null
                              : Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(child.value),
                                ),
                        ),
                ),
            ],
          );
          await tester.pumpWidget(
            RepaintBoundary(
              key: const Key('preview'),
              child: MaterialApp(
                theme: sourcePreviewTheme(buildFbooksTheme(brightness)),
                home: Scaffold(
                  body: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text('Block margins'),
                        const SizedBox(height: 16),
                        build(plan),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Final nested paragraph'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await captureSourcePreview(
            tester,
            const Key('preview'),
            '/tmp/fbooks-margin-layout-${width.toInt()}-${brightness.name}.png',
          );
        },
      );
    }
  }
}
