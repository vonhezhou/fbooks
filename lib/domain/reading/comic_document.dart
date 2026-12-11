import 'package:fbooks/domain/publication/publication_id.dart';

class ComicDocument {
  const ComicDocument({
    required this.publicationId,
    required this.pages,
    this.chapters = const [],
    this.chapterId,
    this.revision,
    this.initialPageIndex = 0,
  });

  final PublicationId publicationId;
  final List<ComicPageDescriptor> pages;
  final String? revision;
  final int initialPageIndex;
  final List<ComicChapterDescriptor> chapters;
  final String? chapterId;
}

class ComicChapterDescriptor {
  const ComicChapterDescriptor({required this.id, required this.title});
  final String id;
  final String title;
}

class ComicPageDescriptor {
  const ComicPageDescriptor({
    required this.index,
    required this.name,
    this.chapterId,
    this.chapterPageIndex,
    this.fingerprint,
  });

  final int index;
  final String name;
  final String? chapterId;
  final int? chapterPageIndex;
  final String? fingerprint;
}
