import 'package:fbooks/domain/reading/reading_annotation.dart';

class MemoryReadingAnnotations implements ReadingAnnotationRepository {
  final items = <ReadingAnnotation>[];
  bool failLoad = false;
  bool failWrite = false;

  @override
  Future<List<ReadingAnnotation>> list(String publicationId) async {
    if (failLoad) throw StateError('read');
    return items.where((item) => item.publicationId == publicationId).toList();
  }

  @override
  Future<void> save(ReadingAnnotation annotation) async {
    if (failWrite) throw StateError('write');
    items.removeWhere((item) => item.id == annotation.id);
    items.add(annotation);
  }

  @override
  Future<void> delete(String publicationId, String id) async {
    if (failWrite) throw StateError('write');
    items.removeWhere(
      (item) => item.id == id && item.publicationId == publicationId,
    );
  }
}
