import 'package:fbooks/application/reader/flow_reading_direction.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('book explicit choice precedes declaration and global, with LTR legacy default', () {
    for (final global in FlowReadingDirection.values) {
      for (final book in FlowReadingDirection.values) {
        for (final declared in FlowReadingDirection.values) {
          final expected = book != FlowReadingDirection.automatic
              ? book
              : declared != FlowReadingDirection.automatic
              ? declared
              : global != FlowReadingDirection.automatic
              ? global
              : FlowReadingDirection.leftToRight;
          expect(
            resolveFlowReadingDirection(
              global: global,
              book: book,
              declared: declared,
            ),
            expected,
          );
        }
      }
    }
  });
}
