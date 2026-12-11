import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:fbooks/application/kavita/kavita_progress_sync.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';

class DriftKavitaSyncStore implements KavitaSyncStore {
  const DriftKavitaSyncStore(this.database, {this.hasReaders});
  final LocalDatabase database;
  final bool Function(String)? hasReaders;

  Map<String, Object?>? _progress(ReadingProgress? progress) {
    if (progress == null) return null;
    final locator = ReadingLocatorCodec.encode(progress.locator);
    return {
      'id': progress.publicationId,
      'type': locator.type,
      'value': locator.value,
      'updated': progress.updatedAt.toIso8601String(),
      'progression': progress.progression,
    };
  }

  ReadingProgress? _decodeProgress(dynamic row) => row == null
      ? null
      : ReadingProgress(
          publicationId: row['id'] as String,
          locator: ReadingLocatorCodec.decode(
            type: row['type'] as String,
            value: row['value'] as String,
          ),
          updatedAt: DateTime.parse(row['updated'] as String),
          progression: (row['progression'] as num?)?.toDouble(),
        );

  @override
  Future<KavitaSyncLocal> load(String id) => database.transaction(() async {
    if (hasReaders?.call(id) == true) throw const KavitaSyncChanged();
    final publication = await DriftPublicationRepository(database).findById(id);
    if (publication == null ||
        publication.source.kind != LibrarySourceKind.kavita) {
      throw const KavitaSyncChanged();
    }
    final progress = await DriftReadingProgressRepository(database).load(id);
    final head = await (database.select(
      database.storedPublicationVersionHeads,
    )..where((r) => r.publicationId.equals(id))).getSingleOrNull();
    final stored = await (database.select(
      database.storedKavitaSyncs,
    )..where((r) => r.publicationId.equals(id))).getSingleOrNull();
    final assets = [...publication.assets]
      ..sort((a, b) => a.id.compareTo(b.id));
    final stamp = jsonEncode([
      publication.source.id,
      publication.source.kind.name,
      publication.source.endpoint.toString(),
      publication.format.name,
      [
        for (final a in assets) [a.id, a.kind.name, a.location.toString()],
      ],
      head?.versionId,
      head?.generation,
      _progress(progress),
      stored?.recordJson,
    ]);
    KavitaSyncRecord? record;
    if (stored != null) {
      final row = jsonDecode(stored.recordJson) as Map<String, dynamic>;
      record = KavitaSyncRecord(
        identity: row['identity'] as String?,
        localPage: row['localPage'] as int?,
        remote: row['remote'] == null
            ? null
            : KavitaRemoteProgress.fromJson(
                row['remote'] as Map<String, dynamic>,
              ),
        operation: row['operation'] as String?,
        targetPage: row['targetPage'] as int?,
        beforeLocal: _decodeProgress(row['beforeLocal']),
        beforeRemote: row['beforeRemote'] == null
            ? null
            : KavitaRemoteProgress.fromJson(
                row['beforeRemote'] as Map<String, dynamic>,
              ),
      );
    }
    return KavitaSyncLocal(publication, progress, stamp, record);
  });

  @override
  Future<KavitaSyncLocal> commit(
    KavitaSyncLocal expected,
    KavitaSyncRecord record, {
    ReadingProgress? progress,
  }) => database.transaction(() async {
    final current = await load(expected.publication.id);
    if (current.stamp != expected.stamp) throw const KavitaSyncChanged();
    if (progress != null) {
      if (progress.publicationId != current.publication.id) {
        throw const KavitaSyncChanged();
      }
      final locator = ReadingLocatorCodec.encode(progress.locator);
      await database
          .into(database.storedReadingProgresses)
          .insertOnConflictUpdate(
            StoredReadingProgressesCompanion.insert(
              publicationId: progress.publicationId,
              locatorType: locator.type,
              locatorValue: locator.value,
              updatedAt: progress.updatedAt,
              progression: Value(progress.progression),
            ),
          );
    }
    await database
        .into(database.storedKavitaSyncs)
        .insertOnConflictUpdate(
          StoredKavitaSyncsCompanion.insert(
            publicationId: current.publication.id,
            recordJson: jsonEncode({
              'identity': record.identity,
              'localPage': record.localPage,
              'remote': record.remote?.toJson(),
              'operation': record.operation,
              'targetPage': record.targetPage,
              'beforeLocal': _progress(record.beforeLocal),
              'beforeRemote': record.beforeRemote?.toJson(),
            }),
          ),
        );
    return load(current.publication.id);
  });
}
