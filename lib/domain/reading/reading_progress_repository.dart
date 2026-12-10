import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';

abstract interface class ReadingProgressRepository {
  Future<ReadingProgress?> load(PublicationId publicationId);

  Future<void> save(ReadingProgress progress);
}

abstract interface class VersionScopedReadingProgressRepository
    implements ReadingProgressRepository {
  ReadingProgressRepository forSource(
    PublicationId publicationId,
    Future<AnnotationSourceIdentity?> Function() source,
  );
}

ReadingProgressRepository scopeReadingProgress(
  ReadingProgressRepository repository,
  PublicationId publicationId,
  Future<AnnotationSourceIdentity?> Function() source,
) => repository is VersionScopedReadingProgressRepository
    ? repository.forSource(publicationId, source)
    : repository;
