import 'package:drift/drift.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/domain/reading/reading_progress_repository.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/publication/publication_version.dart';
import 'package:fbooks/data/persistence/drift_publication_version_repository.dart';

class DriftReadingProgressRepository
    implements VersionScopedReadingProgressRepository {
  DriftReadingProgressRepository(this._database);

  final LocalDatabase _database;

  @override
  Future<ReadingProgress?> load(PublicationId publicationId) async {
    final row =
        await (_database.select(_database.storedReadingProgresses)..where(
              (progress) => progress.publicationId.equals(publicationId),
            ))
            .getSingleOrNull();
    if (row == null) {
      return null;
    }

    return ReadingProgress(
      publicationId: row.publicationId,
      locator: ReadingLocatorCodec.decode(
        type: row.locatorType,
        value: row.locatorValue,
      ),
      updatedAt: row.updatedAt,
      progression: row.progression,
    );
  }

  @override
  Future<void> save(ReadingProgress progress) => _save(progress, null, null);

  @override
  ReadingProgressRepository forSource(
    String publicationId,
    Future<AnnotationSourceIdentity?> Function() source,
  ) => _ScopedProgress(
    this,
    publicationId,
    DriftPublicationVersionRepository(_database).head(publicationId),
    Future<AnnotationSourceIdentity?>.sync(source)
        .catchError((Object _) => null),
  );

  Future<void> _save(
    ReadingProgress progress,
    PublicationVersionHead? scope,
    AnnotationSourceIdentity? source,
  ) => _database.transaction(() async {
    final versions = DriftPublicationVersionRepository(_database);
    final head = await versions.head(progress.publicationId);
    if (head?.generation != scope?.generation ||
        head?.versionId != scope?.versionId) {
      throw const PublicationVersionConflict();
    }
    if (head != null) {
      final version = (await versions.list(progress.publicationId))
          .singleWhere((v) => v.id == head.versionId);
      if (source?.scope != 'original-file' ||
          source?.sha256 != version.sha256) {
        throw const PublicationVersionConflict();
      }
    }
    final locator = ReadingLocatorCodec.encode(progress.locator);
    await _database
        .into(_database.storedReadingProgresses)
        .insertOnConflictUpdate(
          StoredReadingProgressesCompanion.insert(
            publicationId: progress.publicationId,
            locatorType: locator.type,
            locatorValue: locator.value,
            updatedAt: progress.updatedAt,
            progression: Value(progress.progression),
          ),
        );
  });
}

class _ScopedProgress implements ReadingProgressRepository {
  _ScopedProgress(this.repository, this.publicationId, this.scope, this.source);
  final DriftReadingProgressRepository repository;
  final String publicationId;
  final Future<PublicationVersionHead?> scope;
  final Future<AnnotationSourceIdentity?> source;
  @override
  Future<ReadingProgress?> load(String publicationId) =>
      repository.load(publicationId);
  @override
  Future<void> save(ReadingProgress progress) async {
    if (progress.publicationId != publicationId) {
      throw const PublicationVersionConflict();
    }
    await repository._save(progress, await scope, await source);
  }
}
