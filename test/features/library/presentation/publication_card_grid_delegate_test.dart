import 'package:fbooks/features/library/presentation/publication_card_grid_delegate.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('零宽首帧与小于列间距的视口可恢复为正常书库网格', (tester) async {
    const delegate = PublicationCardGridDelegate(
      crossAxisCount: 2,
      coverAspectRatio: 2 / 3,
      footerExtent: 80,
      crossAxisSpacing: 16,
      mainAxisSpacing: 16,
    );

    for (final width in [0.0, 8.0, 400.0]) {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: width,
              height: 600,
              child: CustomScrollView(
                slivers: [
                  SliverGrid(
                    gridDelegate: delegate,
                    delegate: SliverChildBuilderDelegate(
                      (_, index) => SizedBox(key: ValueKey(index)),
                      childCount: 2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      if (width == 400) {
        expect(
          tester.getSize(find.byKey(const ValueKey(0))),
          const Size(192, 368),
        );
        expect(
          tester.getTopLeft(find.byKey(const ValueKey(1))).dx -
              tester.getTopLeft(find.byKey(const ValueKey(0))).dx,
          208,
        );
      }
    }
  });
}
