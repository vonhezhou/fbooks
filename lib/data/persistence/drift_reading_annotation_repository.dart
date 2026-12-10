import 'package:drift/drift.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/data/persistence/annotation_anchor_proof_codec.dart';
import 'package:fbooks/domain/publication/publication_version.dart';

class DriftReadingAnnotationRepository implements ReadingAnnotationRepository {
  DriftReadingAnnotationRepository(this._database);
  final LocalDatabase _database;

  @override
  Future<List<ReadingAnnotation>> list(PublicationId publicationId) async {
    final rows =
        await (_database.select(_database.storedReadingAnnotations)
              ..where((row) => row.publicationId.equals(publicationId))
              ..orderBy([
                (row) => OrderingTerm.desc(row.createdAt),
                (row) => OrderingTerm.asc(row.id),
              ]))
            .get();
    return [
      for (final row in rows)
        ReadingAnnotation(
          id: row.id,
          publicationId: row.publicationId,
          locator: ReadingLocatorCodec.decode(
            type: row.locatorType,
            value: row.locatorValue,
          ),
          quote: row.quote,
          color: AnnotationColor.values.byName(row.color),
          note: row.note,
          createdAt: row.createdAt,
          updatedAt: row.updatedAt,
          anchorProof: row.anchorProof,
        ),
    ];
  }

  @override
  Future<void> save(ReadingAnnotation annotation) => _database.transaction(
    () async {
      final locator = ReadingLocatorCodec.encode(annotation.locator);
      final existing = await (_database.select(
        _database.storedReadingAnnotations,
      )..where((row) => row.id.equals(annotation.id))).getSingleOrNull();
      if (existing == null && annotation.anchorProof != null) {
        final proof = const JsonAnnotationAnchorProofCodec().decode(
          annotation.anchorProof!,
        );
        final head =
            await (_database.select(_database.storedPublicationVersionHeads)
                  ..where(
                    (h) => h.publicationId.equals(annotation.publicationId),
                  ))
                .getSingleOrNull();
        if (head != null && proof != null) {
          final version = await (_database.select(
            _database.storedPublicationVersions,
          )..where((v) => v.id.equals(head.versionId))).getSingle();
          if (proof.publicationId != annotation.publicationId ||
              proof.source.scope != 'original-file' ||
              proof.source.sha256 != version.sourceSha256) {
            throw const PublicationVersionConflict();
          }
        }
      }
      final existingLocator = existing == null
          ? null
          : ReadingLocatorCodec.encode(
              ReadingLocatorCodec.decode(
                type: existing.locatorType,
                value: existing.locatorValue,
              ),
            );
      if (existing != null &&
          (existing.publicationId != annotation.publicationId ||
              existingLocator!.type != locator.type ||
              existingLocator.value != locator.value ||
              existing.quote != annotation.quote ||
              existing.anchorProof != annotation.anchorProof)) {
        throw ArgumentError(
          'An annotation update must preserve its publication and source range',
        );
      }
      await _database
          .into(_database.storedReadingAnnotations)
          .insertOnConflictUpdate(
            StoredReadingAnnotationsCompanion.insert(
              id: annotation.id,
              publicationId: annotation.publicationId,
              locatorType: existing?.locatorType ?? locator.type,
              locatorValue: existing?.locatorValue ?? locator.value,
              quote: annotation.quote,
              anchorProof: Value(annotation.anchorProof),
              color: annotation.color.name,
              note: annotation.note,
              createdAt: existing?.createdAt ?? annotation.createdAt,
              updatedAt: annotation.updatedAt,
            ),
          );
    },
  );

  @override
  Future<void> delete(PublicationId publicationId, String id) async {
    await (_database.delete(_database.storedReadingAnnotations)..where(
          (row) => row.id.equals(id) & row.publicationId.equals(publicationId),
        ))
        .go();
  }
}
