import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

sealed class ReadingHighlight {
  const ReadingHighlight();
  ReadingLocator get locator;
  AnnotationColor get color;
  ReadingAnnotation? get annotation => null;
  ReadingHighlight project(ReadingLocator locator) =>
      _ProjectedReadingHighlight(this, locator);
}

class ResolvedReadingHighlight extends ReadingHighlight {
  ResolvedReadingHighlight(this.annotation, AnnotationResolution resolution)
    : _locator = resolution.targetLocator ?? annotation.locator {
    if (!resolution.isValid) {
      throw ArgumentError('Only resolved annotations may be highlighted');
    }
  }
  @override
  final ReadingAnnotation annotation;
  final ReadingLocator _locator;
  @override
  ReadingLocator get locator => _locator;
  @override
  AnnotationColor get color => annotation.color;
}

/// 当前播放会话的临时范围，没有持久化批注身份或历史来源证明。
class TransientReadingHighlight extends ReadingHighlight {
  const TransientReadingHighlight({required this.locator, required this.color});
  @override
  final ReadingLocator locator;
  @override
  final AnnotationColor color;
}

class _ProjectedReadingHighlight extends ReadingHighlight {
  const _ProjectedReadingHighlight(this.source, this.locator);
  final ReadingHighlight source;
  @override
  final ReadingLocator locator;
  @override
  AnnotationColor get color => source.color;
  @override
  ReadingAnnotation? get annotation => source.annotation;
}
