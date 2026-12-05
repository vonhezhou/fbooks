import 'package:fbooks/features/reader/presentation/pdf_reader_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('visible PDF anchors preserve the original toolbar placement', () {
    final anchors = pdfContextMenuAnchors(
      viewport: const Size(400, 600),
      primary: const Offset(40, 200),
      secondary: const Offset(80, 240),
      start: const Rect.fromLTWH(40, 210, 10, 10),
      end: const Rect.fromLTWH(80, 220, 10, 10),
    );
    expect(anchors.primaryAnchor, const Offset(40, 200));
    expect(anchors.secondaryAnchor, const Offset(80, 240));
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      'cross-viewport PDF menu remains visible and actionable on $platform',
      (tester) async {
        final width = platform == TargetPlatform.iOS ? 820.0 : 411.0;
        tester.view.physicalSize = Size(width, 600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final cases = [
          (
            primary: const Offset(40, -200),
            secondary: const Offset(80, 598),
            start: const Rect.fromLTWH(40, -180, 10, 10),
            end: const Rect.fromLTWH(80, 550, 10, 10),
          ),
          (
            primary: const Offset(40, 10),
            secondary: const Offset(80, 800),
            start: const Rect.fromLTWH(40, 40, 10, 10),
            end: const Rect.fromLTWH(80, 760, 10, 10),
          ),
          (
            primary: const Offset(40, -200),
            secondary: const Offset(80, 800),
            start: const Rect.fromLTWH(40, -180, 10, 10),
            end: const Rect.fromLTWH(80, 760, 10, 10),
          ),
        ];
        for (final selection in cases) {
          var highlights = 0;
          final anchors = pdfContextMenuAnchors(
            viewport: Size(width, 600),
            primary: selection.primary,
            secondary: selection.secondary,
            start: selection.start,
            end: selection.end,
          );
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(platform: platform),
              home: Scaffold(
                body: Stack(
                  children: [
                    Align(
                      alignment: Alignment.topLeft,
                      child: AdaptiveTextSelectionToolbar.buttonItems(
                        anchors: anchors,
                        buttonItems: [
                          ContextMenuButtonItem(
                            label: 'Copy',
                            onPressed: () {},
                          ),
                          ContextMenuButtonItem(
                            label: 'Select all',
                            onPressed: () {},
                          ),
                          ContextMenuButtonItem(
                            label: 'Highlight',
                            onPressed: () => highlights++,
                          ),
                          ContextMenuButtonItem(
                            label: 'Add note',
                            onPressed: () {},
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          for (final label in ['Copy', 'Select all', 'Highlight', 'Add note']) {
            if (find.text(label).hitTestable().evaluate().isEmpty) {
              // 默认测试字体较宽，保留平台合法的More菜单并验证实际可达。
              final more = find.byTooltip('More').hitTestable();
              expect(more, findsOneWidget);
              await tester.tap(more);
              await tester.pumpAndSettle();
            }
            final button = find.text(label).hitTestable();
            expect(button, findsOneWidget);
            final rect = tester.getRect(button);
            expect(rect.top, greaterThanOrEqualTo(0));
            expect(rect.bottom, lessThanOrEqualTo(600));
          }
          await tester.tap(find.text('Highlight'));
          expect(highlights, 1);
        }
      },
    );
  }
}
