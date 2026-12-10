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
    this.anchorProof,
  }) {
    final validRange = switch (locator) {
      TextMultiChapterLocator() => true,
      TextOffsetLocator(textRange: final TextRange range) =>
        range.start < range.end,
      PdfPageLocator(:final pageNumber, :final textRanges) =>
        textRanges.isNotEmpty &&
            textRanges.first.pageNumber == pageNumber &&
            textRanges.indexed.every(
              (entry) =>
                  entry.$1 == 0 ||
                  textRanges[entry.$1 - 1].pageNumber < entry.$2.pageNumber,
            ),
      _ => false,
    };
    if (!validRange || quote.isEmpty) {
      throw ArgumentError('Annotations require a nonempty stable text range');
    }
  }

  final String id;
  final PublicationId publicationId;
  final ReadingLocator locator;
  final String quote;
  final AnnotationColor color;
  final String note;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// 可空、版本化的原始证明；未知协议仍须随编辑和备份完整保留。
  final String? anchorProof;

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
    anchorProof: anchorProof,
  );
}

abstract interface class ReadingAnnotationRepository {
  Future<List<ReadingAnnotation>> list(PublicationId publicationId);
  Future<void> save(ReadingAnnotation annotation);
  Future<void> delete(PublicationId publicationId, String id);
}
