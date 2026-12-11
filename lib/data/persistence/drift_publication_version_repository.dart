import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:fbooks/data/persistence/annotation_anchor_proof_codec.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_version.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';

class DriftPublicationVersionRepository
    implements PublicationVersionRepository {
  DriftPublicationVersionRepository(this.database);
  final LocalDatabase database;

  @override
  Future<List<PublicationVersion>> list(String publicationId) async => [
    for (final row
        in await (database.select(database.storedPublicationVersions)
              ..where((v) => v.publicationId.equals(publicationId))
              ..orderBy([
                (v) => OrderingTerm.desc(v.sequence),
                (v) => OrderingTerm.desc(v.createdAt),
                (v) => OrderingTerm.asc(v.id),
              ]))
            .get())
      PublicationVersion(
        id: row.id,
        publicationId: row.publicationId,
        format: PublicationFormat.values.byName(row.format),
        sha256: row.sourceSha256,
        location: row.location == null ? null : Uri.parse(row.location!),
        fileName: row.fileName,
        byteLength: row.byteLength,
        sequence: row.sequence,
        sourceLocation: row.sourceLocation == null
            ? null
            : Uri.parse(row.sourceLocation!),
        structureJson: row.structureJson,
        retained: row.retained,
        createdAt: row.createdAt,
      ),
  ];

  @override
  Future<PublicationVersionHead?> head(String publicationId) async {
    final row = await (database.select(
      database.storedPublicationVersionHeads,
    )..where((h) => h.publicationId.equals(publicationId))).getSingleOrNull();
    return row == null
        ? null
        : PublicationVersionHead(row.versionId, row.generation);
  }

  Future<PublicationVersionHead?> _check(
    String publicationId,
    int? generation,
  ) async {
    final current = await head(publicationId);
    if (current?.generation != generation) {
      throw const PublicationVersionConflict();
    }
    return current;
  }

  @override
  Future<void> recordOperation(PublicationVersionOperation operation) async {
    await database
        .into(database.storedPublicationVersionOperations)
        .insert(
          StoredPublicationVersionOperationsCompanion.insert(
            id: operation.id,
            publicationId: operation.publicationId,
            kind: operation.kind,
            state: operation.state,
            payloadJson: operation.payloadJson,
            createdAt: operation.createdAt,
          ),
        );
  }

  @override
  Future<List<PublicationVersionOperation>> unfinishedOperations() async => [
    for (final row in await (database.select(
      database.storedPublicationVersionOperations,
    )..where((o) => o.state.isIn(['prepared', 'cleanup']))).get())
      PublicationVersionOperation(
        id: row.id,
        publicationId: row.publicationId,
        kind: row.kind,
        state: row.state,
        payloadJson: row.payloadJson,
        createdAt: row.createdAt,
      ),
  ];

  @override
  Future<void> finishOperation(String id, String state) async {
    if (!{'committed', 'aborted', 'cleanup', 'completed'}.contains(state)) {
      throw ArgumentError.value(state, 'state');
    }
    await (database.update(
      database.storedPublicationVersionOperations,
    )..where((o) => o.id.equals(id))).write(
      StoredPublicationVersionOperationsCompanion(state: Value(state)),
    );
  }

  @override
  Future<void> publish(
    PublicationVersion version, {
    required int? expectedGeneration,
    required String operationId,
  }) => database.transaction(() async {
    final current = await _check(version.publicationId, expectedGeneration);
    final publication = await (database.select(
      database.storedPublications,
    )..where((p) => p.id.equals(version.publicationId))).getSingle();
    if (publication.format != version.format.name ||
        !supportsPublicationVersions(version.format) ||
        version.location?.scheme != 'file' ||
        version.byteLength < 0 ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(version.sha256)) {
      throw const FormatException('Invalid publication version');
    }
    final operation = await (database.select(
      database.storedPublicationVersionOperations,
    )..where((o) => o.id.equals(operationId))).getSingle();
    final payload = jsonDecode(operation.payloadJson) as Map;
    if (operation.publicationId != version.publicationId ||
        operation.state != 'prepared' ||
        payload['versionId'] != version.id ||
        payload['location'] != version.location.toString()) {
      throw const PublicationVersionConflict();
    }
    final existing = await (database.select(
      database.storedPublicationVersions,
    )..where((v) => v.id.equals(version.id))).getSingleOrNull();
    if (existing != null) {
      if ((existing.location != null &&
              (operation.kind != 'restore' ||
                  payload['previousLocation'] != existing.location)) ||
          existing.publicationId != version.publicationId ||
          existing.sourceSha256 != version.sha256 ||
          existing.format != version.format.name ||
          existing.byteLength != version.byteLength) {
        throw const PublicationVersionConflict();
      }
      await (database.update(
        database.storedPublicationVersions,
      )..where((v) => v.id.equals(version.id))).write(
        StoredPublicationVersionsCompanion(
          location: Value(version.location.toString()),
        ),
      );
    } else {
      final sequence =
          (await list(version.publicationId)).fold<int>(
            0,
            (value, previous) =>
                previous.sequence > value ? previous.sequence : value,
          ) +
          1;
      await database
          .into(database.storedPublicationVersions)
          .insert(
            StoredPublicationVersionsCompanion.insert(
              id: version.id,
              publicationId: version.publicationId,
              format: version.format.name,
              sourceSha256: version.sha256,
              location: Value(version.location.toString()),
              fileName: version.fileName,
              byteLength: version.byteLength,
              sequence: Value(sequence),
              sourceLocation: Value(version.sourceLocation?.toString()),
              structureJson: Value(version.structureJson),
              retained: Value(version.retained),
              createdAt: version.createdAt,
            ),
          );
    }
    await _activate(version.publicationId, version.id, current);
    await finishOperation(
      operationId,
      payload['duplicateManagedLocation'] == null &&
              payload['unavailableLocation'] == null
          ? 'committed'
          : 'cleanup',
    );
  });

  Future<void> _activate(
    String publicationId,
    String versionId,
    PublicationVersionHead? previous,
  ) async {
    final target =
        await (database.select(database.storedPublicationVersions)..where(
              (v) =>
                  v.id.equals(versionId) &
                  v.publicationId.equals(publicationId),
            ))
            .getSingle();
    if (target.location == null) {
      throw StateError('Version original is unavailable');
    }
    if (previous != null) {
      final progress = await (database.select(
        database.storedReadingProgresses,
      )..where((p) => p.publicationId.equals(publicationId))).getSingleOrNull();
      if (progress != null) {
        await database
            .into(database.storedVersionProgresses)
            .insertOnConflictUpdate(
              StoredVersionProgressesCompanion.insert(
                publicationId: publicationId,
                versionId: previous.versionId,
                locatorType: progress.locatorType,
                locatorValue: progress.locatorValue,
                progression: Value(progress.progression),
                updatedAt: progress.updatedAt,
              ),
            );
      }
      await (database.delete(
        database.storedReadingProgresses,
      )..where((p) => p.publicationId.equals(publicationId))).go();
      final restored =
          await (database.select(database.storedVersionProgresses)..where(
                (p) =>
                    p.publicationId.equals(publicationId) &
                    p.versionId.equals(versionId),
              ))
              .getSingleOrNull();
      if (restored != null) {
        await database
            .into(database.storedReadingProgresses)
            .insert(
              StoredReadingProgressesCompanion.insert(
                publicationId: publicationId,
                locatorType: restored.locatorType,
                locatorValue: restored.locatorValue,
                progression: Value(restored.progression),
                updatedAt: restored.updatedAt,
              ),
            );
      }
    }
    await (database.delete(database.storedPublicationAssets)..where(
          (a) =>
              a.publicationId.equals(publicationId) &
              a.kind.isIn([
                PublicationAssetKind.localFile.name,
                PublicationAssetKind.managedFile.name,
              ]),
        ))
        .go();
    await database
        .into(database.storedPublicationAssets)
        .insert(
          StoredPublicationAssetsCompanion.insert(
            id: 'version-$versionId',
            publicationId: publicationId,
            kind: PublicationAssetKind.managedFile.name,
            location: target.location!,
            createdAt: target.createdAt,
          ),
        );
    await database
        .into(database.storedPublicationVersionHeads)
        .insertOnConflictUpdate(
          StoredPublicationVersionHeadsCompanion.insert(
            publicationId: publicationId,
            versionId: versionId,
            generation: (previous?.generation ?? 0) + 1,
          ),
        );
  }

  @override
  Future<void> select(
    String publicationId,
    String versionId, {
    required int expectedGeneration,
  }) => database.transaction(() async {
    final previous = await _check(publicationId, expectedGeneration);
    if (previous?.versionId == versionId) return;
    await _activate(publicationId, versionId, previous);
  });

  @override
  Future<void> retain(
    String publicationId,
    String versionId,
    bool retained,
  ) async {
    final changed =
        await (database.update(database.storedPublicationVersions)..where(
              (v) =>
                  v.id.equals(versionId) &
                  v.publicationId.equals(publicationId),
            ))
            .write(
              StoredPublicationVersionsCompanion(retained: Value(retained)),
            );
    if (changed != 1) throw StateError('Version was not found');
  }

  @override
  Future<void> forgetOriginal(
    String publicationId,
    String versionId, {
    required int expectedGeneration,
    required String operationId,
  }) => database.transaction(() async {
    final current = await _check(publicationId, expectedGeneration);
    if (current?.versionId == versionId) {
      throw StateError('Cannot clear the current original');
    }
    final operation = await (database.select(
      database.storedPublicationVersionOperations,
    )..where((o) => o.id.equals(operationId))).getSingle();
    if (operation.publicationId != publicationId ||
        operation.kind != 'clear' ||
        operation.state != 'prepared' ||
        (jsonDecode(operation.payloadJson) as Map)['versionId'] != versionId) {
      throw const PublicationVersionConflict();
    }
    final original =
        await (database.select(database.storedPublicationVersions)..where(
              (v) =>
                  v.id.equals(versionId) &
                  v.publicationId.equals(publicationId),
            ))
            .getSingle();
    if ((jsonDecode(operation.payloadJson) as Map)['location'] !=
        original.location) {
      throw const PublicationVersionConflict();
    }
    final changed =
        await (database.update(database.storedPublicationVersions)..where(
              (v) =>
                  v.id.equals(versionId) &
                  v.publicationId.equals(publicationId),
            ))
            .write(
              const StoredPublicationVersionsCompanion(
                location: Value(null),
                retained: Value(false),
              ),
            );
    if (changed != 1) throw StateError('Version was not found');
    await finishOperation(operationId, 'cleanup');
  });

  @override
  Future<String> annotationStamp(
    String publicationId,
    String annotationId,
  ) async {
    final row =
        await (database.select(database.storedReadingAnnotations)..where(
              (a) =>
                  a.id.equals(annotationId) &
                  a.publicationId.equals(publicationId),
            ))
            .getSingle();
    return jsonEncode(row.toJson());
  }

  @override
  Future<List<AnnotationVersionBinding>> bindings(String publicationId) async =>
      [
        for (final row in await (database.select(
          database.storedAnnotationVersionBindings,
        )..where((b) => b.publicationId.equals(publicationId))).get())
          AnnotationVersionBinding(
            id: row.id,
            publicationId: row.publicationId,
            annotationId: row.annotationId,
            versionId: row.versionId,
            locator: ReadingLocatorCodec.decode(
              type: row.locatorType,
              value: row.locatorValue,
            ),
            quote: row.quote,
            anchorProof: row.anchorProof,
            originalJson: row.originalJson,
            previousId: row.previousId,
            createdAt: row.createdAt,
            revokedAt: row.revokedAt,
          ),
      ];

  @override
  Future<void> confirm(AnnotationMigrationPreview preview) =>
      database.transaction(() => _confirm(preview));

  @override
  Future<void> confirmBatch(
    List<AnnotationMigrationPreview> previews,
    PublicationVersionOperation operation, {
    void Function()? checkCancelled,
  }) => database.transaction(() async {
    final entries = List<AnnotationMigrationPreview>.of(previews);
    if (entries.isEmpty ||
        operation.kind != 'annotation-difference' ||
        operation.state != 'committed' ||
        entries.any(
          (p) => p.binding.publicationId != operation.publicationId,
        ) ||
        entries.map((p) => p.binding.annotationId).toSet().length !=
            entries.length ||
        entries.map((p) => p.generation).toSet().length > 1 ||
        entries.map((p) => p.binding.versionId).toSet().length > 1) {
      throw const FormatException('Invalid annotation migration batch');
    }
    for (final preview in entries) {
      checkCancelled?.call();
      await _confirm(preview);
    }
    checkCancelled?.call();
    await recordOperation(operation);
    checkCancelled?.call();
  });

  Future<void> _confirm(AnnotationMigrationPreview preview) async {
    final b = preview.binding;
    final current = await _check(b.publicationId, preview.generation);
    if (current?.versionId != b.versionId ||
        await annotationStamp(b.publicationId, b.annotationId) !=
            b.originalJson) {
      throw const PublicationVersionConflict();
    }
    final version = (await list(b.publicationId))
        .singleWhere((v) => v.id == b.versionId);
    final proof = const JsonAnnotationAnchorProofCodec().decode(b.anchorProof);
    final ranges = annotationRangeParts(b.locator);
    if (proof == null ||
        proof.publicationId != b.publicationId ||
        proof.source.scope != 'original-file' ||
        proof.source.sha256 != version.sha256 ||
        ranges.isEmpty ||
        ranges.length != proof.parts.length ||
        proof.parts.map((p) => p.quote).join('\n') != b.quote ||
        ranges.indexed.any(
          (p) => !sameAnnotationRange(p.$2, proof.parts[p.$1].locator),
        )) {
      throw const FormatException('Invalid migration target proof');
    }
    final active = activeAnnotationBindings(await bindings(b.publicationId))
        .where(
          (v) => v.annotationId == b.annotationId && v.versionId == b.versionId,
        );
    if (active.length > 1 ||
        (active.isEmpty ? null : active.single.id) != b.previousId) {
      throw const PublicationVersionConflict();
    }
    final locator = ReadingLocatorCodec.encode(b.locator);
    await database
        .into(database.storedAnnotationVersionBindings)
        .insert(
          StoredAnnotationVersionBindingsCompanion.insert(
            id: b.id,
            publicationId: b.publicationId,
            annotationId: b.annotationId,
            versionId: b.versionId,
            locatorType: locator.type,
            locatorValue: locator.value,
            quote: b.quote,
            anchorProof: b.anchorProof,
            originalJson: b.originalJson,
            previousId: Value(b.previousId),
            createdAt: b.createdAt,
          ),
        );
  }

  @override
  Future<void> revoke(String bindingId, {required int expectedGeneration}) =>
      database.transaction(() => _revoke(bindingId, expectedGeneration));

  @override
  Future<void> revokeBatch(
    List<String> bindingIds, {
    required int expectedGeneration,
  }) => database.transaction(() async {
    final ids = List<String>.of(bindingIds);
    if (ids.isEmpty || ids.toSet().length != ids.length) {
      throw const FormatException('Invalid migration undo batch');
    }
    final rows = await (database.select(database.storedAnnotationVersionBindings)
          ..where((b) => b.id.isIn(ids)))
        .get();
    if (rows.length != ids.length ||
        rows.map((r) => r.publicationId).toSet().length != 1 ||
        rows.map((r) => r.versionId).toSet().length != 1) {
      throw const PublicationVersionConflict();
    }
    for (final id in ids) {
      await _revoke(id, expectedGeneration);
    }
  });

  Future<void> _revoke(String bindingId, int expectedGeneration) async {
    final row = await (database.select(
      database.storedAnnotationVersionBindings,
    )..where((b) => b.id.equals(bindingId))).getSingle();
    final current = await _check(row.publicationId, expectedGeneration);
    if (current?.versionId != row.versionId) {
      throw const PublicationVersionConflict();
    }
    if (!activeAnnotationBindings(await bindings(row.publicationId))
        .any((b) => b.id == bindingId)) {
      throw const PublicationVersionConflict();
    }
    await (database.update(
      database.storedAnnotationVersionBindings,
    )..where((b) => b.id.equals(bindingId) & b.revokedAt.isNull())).write(
      StoredAnnotationVersionBindingsCompanion(
        revokedAt: Value(DateTime.now()),
      ),
    );
  }
}

List<AnnotationVersionBinding> activeAnnotationBindings(
  Iterable<AnnotationVersionBinding> bindings,
) {
  final live = bindings.where((b) => b.revokedAt == null).toList();
  final superseded = live.map((b) => b.previousId).whereType<String>().toSet();
  return live.where((b) => !superseded.contains(b.id)).toList();
}

bool bindingPreservesOriginal(
  AnnotationVersionBinding binding,
  ReadingAnnotation original,
) {
  try {
    final stored = StoredReadingAnnotation.fromJson(
      Map<String, dynamic>.from(jsonDecode(binding.originalJson) as Map),
    );
    final locator = ReadingLocatorCodec.encode(original.locator);
    final oldLocator = ReadingLocatorCodec.encode(
      ReadingLocatorCodec.decode(
        type: stored.locatorType,
        value: stored.locatorValue,
      ),
    );
    return stored.id == original.id &&
        stored.publicationId == original.publicationId &&
        stored.anchorProof == original.anchorProof &&
        stored.quote == original.quote &&
        oldLocator.type == locator.type &&
        oldLocator.value == locator.value &&
        stored.createdAt.isAtSameMomentAs(original.createdAt);
  } on Object {
    return false;
  }
}
