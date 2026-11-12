import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

class ReadingBookmark {
  const ReadingBookmark({
    required this.id,
    required this.publicationId,
    required this.name,
    required this.locator,
    required this.createdAt,
  });

  final String id;
  final PublicationId publicationId;
  final String name;
  final ReadingLocator locator;
  final DateTime createdAt;
}

abstract interface class ReadingBookmarkRepository {
  Future<List<ReadingBookmark>> list(PublicationId publicationId);
  Future<void> add(ReadingBookmark bookmark);
  Future<void> rename(PublicationId publicationId, String id, String name);
  Future<void> delete(PublicationId publicationId, String id);
}
