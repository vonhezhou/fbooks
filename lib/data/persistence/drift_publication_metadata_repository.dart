import 'package:drift/drift.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/publication_metadata_codec.dart';
import 'package:fbooks/domain/publication/publication_metadata.dart';
import 'package:fbooks/domain/publication/publication_metadata_repository.dart';

class DriftPublicationMetadataRepository
    implements PublicationMetadataRepository {
  DriftPublicationMetadataRepository(this.database);
  final LocalDatabase database;

  @override
  Future<void> save({
    required String publicationId,
    required PublicationMetadataOverrides expected,
    required PublicationMetadataOverrides updated,
  }) => database.transaction(() async {
    final row = await (database.select(
      database.storedPublications,
    )..where((row) => row.id.equals(publicationId))).getSingleOrNull();
    if (row == null) throw StateError('Publication no longer exists');
    final current = PublicationMetadataCodec.encode(
      PublicationMetadataCodec.decode(row.userMetadataJson),
    );
    if (current == PublicationMetadataCodec.encode(updated)) return;
    if (current != PublicationMetadataCodec.encode(expected)) {
      throw const PublicationMetadataConflict();
    }
    await (database.update(
      database.storedPublications,
    )..where((row) => row.id.equals(publicationId))).write(
      StoredPublicationsCompanion(
        userMetadataJson: Value(PublicationMetadataCodec.encode(updated)),
        updatedAt: Value(DateTime.now()),
      ),
    );
  });
}
