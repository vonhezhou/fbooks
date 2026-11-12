import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

enum AnnotationColor { yellow, green, blue, pink }

class ReadingAnnotation {
  ReadingAnnotation({
    required this.id,
    required this.publicationId,
    required this.locator,
    required this.quote,
    required this.color,
    required this.note,
    required this.createdAt,
    required this.updatedAt,
  }) {
    final range = locator.textRange;
    if (range == null || range.start == range.end || quote.isEmpty) {
      throw ArgumentError('Annotations require a nonempty stable text range');
    }
  }

  final String id;
  final PublicationId publicationId;
  final TextOffsetLocator locator;
  final String quote;
  final AnnotationColor color;
  final String note;
  final DateTime createdAt;
  final DateTime updatedAt;

  ReadingAnnotation edit({
    required AnnotationColor color,
    required String note,
    required DateTime updatedAt,
  }) => ReadingAnnotation(
    id: id,
    publicationId: publicationId,
    locator: locator,
    quote: quote,
    color: color,
    note: note,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}

abstract interface class ReadingAnnotationRepository {
  Future<List<ReadingAnnotation>> list(PublicationId publicationId);
  Future<void> save(ReadingAnnotation annotation);
  Future<void> delete(PublicationId publicationId, String id);
}
