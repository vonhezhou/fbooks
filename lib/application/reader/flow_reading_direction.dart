import 'package:fbooks/domain/reading/flow_reading_direction.dart';

FlowReadingDirection resolveFlowReadingDirection({
  required FlowReadingDirection global,
  FlowReadingDirection book = FlowReadingDirection.automatic,
  FlowReadingDirection declared = FlowReadingDirection.automatic,
}) {
  for (final direction in [book, declared, global]) {
    if (direction != FlowReadingDirection.automatic) return direction;
  }
  return FlowReadingDirection.leftToRight;
}
