import 'package:fbooks/domain/reading/reading_locator.dart';

/// 一次选区跨出正文带的读取请求，生命周期与当前拖动一致。
class FlowSelectionBoundaryRequest {
  FlowSelectionBoundaryRequest({required this.direction, required this.range}) {
    if (direction != -1 && direction != 1) {
      throw ArgumentError.value(direction, 'direction');
    }
  }

  final int direction;
  final TextRange range;
  bool _active = true;

  int _coordinateShift = 0;
  bool _coordinatesCommitted = false;

  /// 前补正文提交后，临时选区坐标所需的平移量。
  int get coordinateShift => _coordinateShift;

  /// 正文是否已提交，包括没有新增规范文字的图片／空章。
  bool get coordinatesCommitted => _coordinatesCommitted;

  /// 与正文发布同步记录坐标平移，不改写真实章节的定位。
  void commitCoordinates({int shift = 0}) {
    if (!_active || _coordinatesCommitted || shift < 0) {
      throw StateError('Selection coordinates cannot be committed');
    }
    _coordinateShift = shift;
    _coordinatesCommitted = true;
  }

  /// 所属拖动是否尚未结束。
  bool get isActive => _active;

  /// 使尚未提交的扩展失效，不回滚已经提交的正文。
  void cancel() => _active = false;
}
