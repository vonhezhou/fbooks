import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

/// 按已知范围长度拆出待证明的逐章规范引文，不通过文字搜索猜测来源。
List<({TextOffsetLocator locator, String quote})>? flowAnnotationParts(
  ReadingAnnotation annotation, {Map<String, int>? chapterPositions}
) {
  final segments = annotation.locator.textSegments.toList();
  if (segments.isEmpty || segments.any((part) => part.textRange == null)) {
    return null;
  }
  if (segments.length > 1 && chapterPositions != null) {
    var previous = -1;
    for (final segment in segments) {
      final current = chapterPositions[segment.textRange!.chapterKey];
      if (current == null || current <= previous) return null;
      previous = current;
    }
  }
  final quote = FlowTextIndex.normalize(annotation.quote);
  final length = segments.fold<int>(
    0,
    (sum, part) => sum + part.textRange!.end - part.textRange!.start,
  );
  if (length != quote.length) return null;
  var offset = 0;
  final result = <({TextOffsetLocator locator, String quote})>[];
  for (final part in segments) {
    final end = offset + part.textRange!.end - part.textRange!.start;
    result.add((locator: part, quote: quote.substring(offset, end)));
    offset = end;
  }
  return List.unmodifiable(result);
}
