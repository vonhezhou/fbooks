import 'dart:io';
import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/local_publication_repairer.dart';
import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/data/storage/managed_asset_store.dart';
import 'package:fbooks/data/preferences/shared_preferences_comic_archive_file_name_encoding_repository.dart';
import 'package:fbooks/data/persistence/publication_metadata_codec.dart';
import 'package:fbooks/domain/publication/publication_metadata.dart';
import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:fbooks/application/library/publication_versions.dart';
import 'package:fbooks/application/reader/annotation_resolver.dart';
import 'package:fbooks/data/persistence/annotation_anchor_proof_codec.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_version_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_annotation_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/storage/publication_version_files.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_version.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/data/backup/local_library_backup.dart';
import 'package:fbooks/domain/reading/reading_highlight.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fbooks/data/reader/publication_version_structure.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:flutter_test/flutter_test.dart';

class _Evidence implements AnnotationEvidenceReader {
  _Evidence(this.digest);
  final String digest;
  @override
  String get publicationId => 'book';
  @override
  Future<AnnotationSourceIdentity?> sourceIdentity() async =>
      AnnotationSourceIdentity(scope: 'original-file', sha256: digest);
  @override
  Future<String?> readQuote(ReadingLocator locator) async => 'target quote';
}

class _MetadataInspection implements PublicationFormatInspector {
  @override
  bool supports(PublicationFormat format) => true;
  @override
  Future<PublicationInspection?> inspect({
    required PublicationFormat format,
    required Uri location,
  }) async => const PublicationInspection(
    metadata: PublicationMetadataPatch(title: 'Updated source title'),
  );
}

TextOffsetLocator _range(int start) => TextOffsetLocator(
  chapterIndex: 0,
  offset: 0,
  chapterId: 'text:body',
  textRange: TextRange(
    chapterKey: 'text:body',
    revision: 'revision',
    start: start,
    end: start + 12,
  ),
);

void main() {
  late Directory root;
  late LocalDatabase db;
  late DriftPublicationVersionRepository repository;
  late LocalPublicationVersionFiles files;
  late PublicationVersions versions;
  late File original;
  late File replacement;
  late DriftReadingAnnotationRepository annotations;
  late DriftReadingProgressRepository progress;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    root = await Directory.systemTemp.createTemp('fbooks-version-contract-');
    db = LocalDatabase.forTesting(
      NativeDatabase(File('${root.path}/library.sqlite')),
    );
    repository = DriftPublicationVersionRepository(db);
    files = LocalPublicationVersionFiles(
      root: () async => Directory('${root.path}/versions'),
    );
    versions = PublicationVersions(
      repository: repository,
      publications: DriftPublicationRepository(db),
      files: files,
      sessions: PublicationVersionSessions(),
    );
    annotations = DriftReadingAnnotationRepository(db);
    progress = DriftReadingProgressRepository(db);
    original = await File('${root.path}/old.txt')
        .writeAsString('a part in original text');
    replacement = await File('${root.path}/new.txt')
        .writeAsString('new preface and target quote');
    await db.customStatement(
      "INSERT INTO stored_library_sources (id,kind,name,created_at) VALUES ('local','local','Local',0)",
    );
    await db.customStatement(
      "INSERT INTO stored_publications (id,source_id,title,format,created_at,updated_at) VALUES ('book','local','Original','text',0,0)",
    );
    await db.customStatement(
      "INSERT INTO stored_publication_assets (id,publication_id,kind,location,created_at) VALUES ('asset','book','localFile',?,0)",
      [original.uri.toString()],
    );
    final time = DateTime.utc(2026);
    await annotations.save(
      ReadingAnnotation(
        id: 'note',
        publicationId: 'book',
        locator: _range(0),
        quote: 'old quote',
        color: AnnotationColor.blue,
        note: 'memo',
        createdAt: time,
        updatedAt: time,
      ),
    );
  });
  tearDown(() async {
    await db.close();
    await root.delete(recursive: true);
  });

  Future<void> addReplacement() => versions.add(
    publicationId: 'book',
    input: LocalPublicationCandidate(
      fileName: 'new.txt',
      location: replacement.uri,
    ),
  );

  Future<void> reopen() async {
    await db.close();
    db = LocalDatabase.forTesting(
      NativeDatabase(File('${root.path}/library.sqlite')),
    );
    repository = DriftPublicationVersionRepository(db);
    files = LocalPublicationVersionFiles(
      root: () async => Directory('${root.path}/versions'),
    );
    versions = PublicationVersions(
      repository: repository,
      publications: DriftPublicationRepository(db),
      files: files,
      sessions: PublicationVersionSessions(),
    );
    annotations = DriftReadingAnnotationRepository(db);
    progress = DriftReadingProgressRepository(db);
  }

  test('a verified opening identity still saves the final position after source disposal without promoting a late identity', () async {
    await versions.ensureCurrent('book');
    final version = (await repository.list('book')).single;
    final identity = AnnotationSourceIdentity(
      scope: 'original-file',
      sha256: version.sha256,
    );
    AnnotationSourceIdentity? available = identity;
    final writer = progress.forSource('book', () async => available);
    available = null;
    final position = ReadingProgress(
      publicationId: 'book',
      locator: _range(0),
      updatedAt: DateTime.utc(2026),
    );
    await writer.save(position);
    expect((await progress.load('book'))!.locator, isA<TextOffsetLocator>());
    final unavailableWriter = progress.forSource('book', () async => available);
    available = identity;
    await expectLater(
      unavailableWriter.save(position),
      throwsA(isA<PublicationVersionConflict>()),
    );
  });

  test('repair can replace an unavailable container reference without deleting an unowned file', () async {
    final baseline = await versions.ensureCurrent('book');
    final outside = await File('${root.path}/unowned.txt')
        .writeAsString('protected unowned bytes');
    await db.customStatement(
      'UPDATE stored_publication_versions SET location = ? WHERE id = ?',
      [outside.uri.toString(), baseline.versionId],
    );
    await db.customStatement(
      'UPDATE stored_publication_assets SET location = ? WHERE publication_id = ?',
      [outside.uri.toString(), 'book'],
    );
    await versions.add(
      publicationId: 'book',
      input: LocalPublicationCandidate(
        fileName: 'old.txt',
        location: original.uri,
      ),
    );
    expect((await repository.head('book'))!.versionId, baseline.versionId);
    expect(await files.verify((await repository.list('book')).single), isTrue);
    expect(await outside.readAsString(), 'protected unowned bytes');
    expect(await repository.unfinishedOperations(), isEmpty);
  });

  for (final missing in [true, false]) {
    test(
      'repair of a missing or changed managed original restores the same version without losing notes missing=$missing',
      () async {
        final old = await versions.ensureCurrent('book');
        final previous = (await repository.list('book')).single;
        final stamp = await repository.annotationStamp('book', 'note');
        if (missing) {
          await File.fromUri(previous.location!).delete();
        } else {
          await File.fromUri(previous.location!)
              .writeAsString('corrupted outside the reader');
        }
        await versions.add(
          publicationId: 'book',
          input: LocalPublicationCandidate(
            fileName: 'old.txt',
            location: original.uri,
          ),
        );
        final restored = (await repository.list('book')).single;
        expect(restored.id, old.versionId);
        expect(restored.sequence, previous.sequence);
        expect(await files.verify(restored), isTrue);
        expect(await File.fromUri(previous.location!).exists(), isFalse);
        expect(await repository.annotationStamp('book', 'note'), stamp);
        expect(await repository.unfinishedOperations(), isEmpty);
      },
    );
  }

  test('same-second versions retain publication order rather than sorting random IDs', () async {
    final time = DateTime.utc(2026);
    for (final (index, id, source) in [
      (0, 'a-old', original),
      (1, 'z-new', replacement),
    ]) {
      await repository.recordOperation(
        PublicationVersionOperation(
          id: 'order-$id',
          publicationId: 'book',
          kind: 'publish',
          state: 'prepared',
          payloadJson: jsonEncode({
            'versionId': id,
            'location': source.uri.toString(),
          }),
          createdAt: time,
        ),
      );
      await repository.publish(
        PublicationVersion(
          id: id,
          publicationId: 'book',
          format: PublicationFormat.text,
          sha256: (await sha256.bind(source.openRead()).single).toString(),
          location: source.uri,
          fileName: '$id.txt',
          byteLength: await source.length(),
          createdAt: time,
        ),
        expectedGeneration: index == 0 ? null : 1,
        operationId: 'order-$id',
      );
    }
    final ordered = await repository.list('book');
    expect(ordered.map((v) => v.id), ['z-new', 'a-old']);
    expect(ordered.map((v) => v.sequence), [2, 1]);
    expect(ordered[0].createdAt, ordered[1].createdAt);
  });

  test('version-aware repair retains metadata refresh and user overrides without deleting retained originals', () async {
    await db.customStatement(
      'UPDATE stored_publications SET user_metadata_json = ?',
      [
        PublicationMetadataCodec.encode(
          PublicationMetadataOverrides(
            values: {PublicationMetadataField.title: 'My title'},
          ),
        ),
      ],
    );
    final repairer = LocalPublicationRepairer(
      DriftPublicationRepository(db),
      AppSupportManagedAssetStore(),
      comicArchiveFileNameEncodingRepository:
          SharedPreferencesComicArchiveFileNameEncodingRepository(),
      versions: versions,
      publicationFormatInspector: _MetadataInspection(),
    );
    final result = await repairer.repair(
      publicationId: 'book',
      replacement: LocalPublicationCandidate(
        fileName: 'new.txt',
        location: replacement.uri,
      ),
    );
    expect(result.title, 'My title');
    expect(result.withoutMetadataOverrides().title, 'Updated source title');
    expect(await repository.list('book'), hasLength(2));
    for (final version in await repository.list('book')) {
      expect(await files.verify(version), isTrue);
    }
  });

  test('backup rejects a version identity that disagrees with its archived original before writing library records', () async {
    await versions.ensureCurrent('book');
    final exporter = LocalLibraryBackup(
      db,
      root: () async => root,
      temporary: () async => root,
    );
    final archiveUri = await exporter.create(includeBooks: true);
    final archive = ZipDecoder().decodeBytes(
      await File.fromUri(archiveUri).readAsBytes(),
    );
    final header = archive.findFile('manifest.json')!;
    final manifest =
        jsonDecode(utf8.decode(header.content)) as Map<String, dynamic>;
    (manifest['tables']['stored_publication_versions'] as List)
        .single['sourceSha256'] = List.filled(
      64,
      'f',
    ).join();
    archive.removeFile(header);
    final bytes = utf8.encode(jsonEncode(manifest));
    archive.addFile(ArchiveFile('manifest.json', bytes.length, bytes));
    final bad = await File('${root.path}/bad-version.zip')
        .writeAsBytes(ZipEncoder().encode(archive));
    final target = LocalDatabase.forTesting(NativeDatabase.memory());
    addTearDown(target.close);
    final importer = LocalLibraryBackup(
      target,
      root: () async => Directory('${root.path}/target-app'),
      temporary: () async => root,
    );
    await expectLater(importer.inspect(bad.uri), throwsFormatException);
    expect(
      await DriftPublicationRepository(target).listPublications(),
      isEmpty,
    );
    expect(await files.verify((await repository.list('book')).single), isTrue);
  });

  test('concurrent update rejection releases the unconsumed picker grant exactly once', () async {
    await versions.ensureCurrent('book');
    final entered = Completer<void>();
    final release = Completer<void>();
    final unregister = versions.sessions.register('book', () async {
      entered.complete();
      await release.future;
    });
    final running = addReplacement();
    await entered.future;
    var releases = 0;
    final access = LocalPublicationAccess(() async {
      releases++;
    });
    await expectLater(
      versions.add(
        publicationId: 'book',
        input: LocalPublicationCandidate(
          fileName: 'new.txt',
          location: replacement.uri,
          access: access,
        ),
      ),
      throwsA(isA<PublicationVersionConflict>()),
    );
    expect(releases, 1);
    release.complete();
    await running;
    unregister();
    expect(await repository.list('book'), hasLength(2));
  });

  test('new annotation writes from the old source are rejected after switching while historical rows survive', () async {
    await versions.ensureCurrent('book');
    final oldVersion = (await repository.list('book')).single;
    final resolver = AnnotationResolver(
      reader: _Evidence(oldVersion.sha256),
      codec: const JsonAnnotationAnchorProofCodec(),
    );
    final captured = (await resolver.capture(
      publicationId: 'book',
      locator: _range(0),
    ))!;
    final lateAnnotation = ReadingAnnotation(
      id: 'late-note',
      publicationId: 'book',
      locator: _range(0),
      quote: captured.quote,
      anchorProof: captured.anchorProof,
      color: AnnotationColor.blue,
      note: 'late draft',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
    await addReplacement();
    await expectLater(
      annotations.save(lateAnnotation),
      throwsA(isA<PublicationVersionConflict>()),
    );
    expect((await annotations.list('book')).map((a) => a.id), ['note']);
  });

  test('real TXT structure uses fixed source identity; invalid UTF-8 cannot replace the readable version', () async {
    versions = PublicationVersions(
      repository: repository,
      publications: DriftPublicationRepository(db),
      files: files,
      sessions: PublicationVersionSessions(),
      readStructure: PublicationVersionStructure(
        LocalFlowReadingSessionFactory(),
      ).read,
    );
    final baseline = await versions.ensureCurrent('book');
    final stored = (await repository.list('book')).single;
    final structure = jsonDecode(stored.structureJson) as Map;
    expect(structure['sourceSha256'], stored.sha256);
    expect(structure['locatorProtocol'], 'text-range-v1');
    expect((structure['chapters'] as List).single['sourceKey'], 'text:body');
    await replacement.writeAsBytes([0xff]);
    await expectLater(addReplacement(), throwsFormatException);
    expect((await repository.head('book'))!.versionId, baseline.versionId);
    expect(await files.verify(stored), isTrue);
  });

  test('restoring a cleared original reuses version identity, anchors and history instead of creating a duplicate', () async {
    final baseline = await versions.ensureCurrent('book');
    final oldLocation = (await repository.list('book')).single.location;
    await addReplacement();
    final current = (await repository.head('book'))!;
    await versions.clearOriginal(
      'book',
      baseline.versionId,
      current.generation,
    );
    await versions.add(
      publicationId: 'book',
      input: LocalPublicationCandidate(
        fileName: 'old.txt',
        location: original.uri,
      ),
    );
    final restored = (await repository.list('book'))
        .singleWhere((v) => v.id == baseline.versionId);
    expect(restored.location, isNotNull);
    expect(restored.location, isNot(oldLocation));
    expect(await files.verify(restored), isTrue);
    expect(await repository.list('book'), hasLength(2));
    expect((await repository.head('book'))!.versionId, baseline.versionId);
    final newHead = (await repository.head('book'))!;
    await versions.select('book', current.versionId, newHead.generation);
    await versions.clearOriginal(
      'book',
      baseline.versionId,
      (await repository.head('book'))!.generation,
    );
    expect(
      (await repository.list('book'))
          .singleWhere((v) => v.id == baseline.versionId)
          .location,
      isNull,
    );
  });

  test('first enrollment removes a redundant managed copy only after its fixed version is committed', () async {
    await db.customStatement(
      "UPDATE stored_publication_assets SET kind = 'managedFile'",
    );
    versions = PublicationVersions(
      repository: repository,
      publications: DriftPublicationRepository(db),
      files: files,
      sessions: PublicationVersionSessions(),
      discardDuplicateManagedFile: (location) async {
        expect((await repository.list('book')), hasLength(1));
        expect((await repository.head('book')), isNotNull);
        await File.fromUri(location).delete();
      },
    );
    await versions.ensureCurrent('book');
    expect(await original.exists(), isFalse);
    expect(await files.verify((await repository.list('book')).single), isTrue);
    expect(await repository.unfinishedOperations(), isEmpty);
  });

  test('parallel file-store instances cannot recover a live preparation in the same process', () async {
    await versions.ensureCurrent('book');
    final second = LocalPublicationVersionFiles(
      root: () async => Directory('${root.path}/versions'),
    );
    final lease = await files.acquire('live-input');
    try {
      await expectLater(
        second.acquire('live-input'),
        throwsA(isA<PublicationVersionConflict>()),
      );
    } finally {
      await lease.release();
    }
    final acquired = await second.acquire('live-input');
    await acquired.release();
  });

  test('progress writers are fenced by both source identity and opening generation, including switch-back', () async {
    final old = await versions.ensureCurrent('book');
    final oldVersion = (await repository.list('book')).single;
    final oldWriter = progress.forSource(
      'book',
      () async => AnnotationSourceIdentity(
        scope: 'original-file',
        sha256: oldVersion.sha256,
      ),
    );
    final point = ReadingProgress(
      publicationId: 'book',
      locator: _range(0),
      updatedAt: DateTime.utc(2026),
    );
    await oldWriter.save(point);
    await addReplacement();
    final current = (await repository.head('book'))!;
    await expectLater(
      oldWriter.save(point),
      throwsA(isA<PublicationVersionConflict>()),
    );
    await expectLater(
      progress.save(point),
      throwsA(isA<PublicationVersionConflict>()),
    );
    final wrongSource = progress.forSource(
      'book',
      () async => AnnotationSourceIdentity(
        scope: 'original-file',
        sha256: oldVersion.sha256,
      ),
    );
    await expectLater(
      wrongSource.save(point),
      throwsA(isA<PublicationVersionConflict>()),
    );
    await versions.select('book', old.versionId, current.generation);
    await expectLater(
      oldWriter.save(point),
      throwsA(isA<PublicationVersionConflict>()),
    );
    final fresh = progress.forSource(
      'book',
      () async => AnnotationSourceIdentity(
        scope: 'original-file',
        sha256: oldVersion.sha256,
      ),
    );
    await fresh.save(point);
    expect(
      (await progress.load('book'))!.updatedAt
          .isAtSameMomentAs(point.updatedAt),
      isTrue,
    );
  });

  test('restart recovers an unpublished staged original without touching the committed head', () async {
    final old = await versions.ensureCurrent('book');
    final target = await files.target('abandoned', 'new.txt');
    await repository.recordOperation(
      PublicationVersionOperation(
        id: 'abandoned-op',
        publicationId: 'book',
        kind: 'publish',
        state: 'prepared',
        payloadJson: jsonEncode({
          'versionId': 'abandoned',
          'location': target.toString(),
        }),
        createdAt: DateTime.utc(2026),
      ),
    );
    final lease = await files.acquire('abandoned');
    await files.prepare(
      target: target,
      input: LocalPublicationCandidate(
        fileName: 'new.txt',
        location: replacement.uri,
      ),
      format: PublicationFormat.text,
    );
    await lease.release();
    expect(await File.fromUri(target).exists(), isTrue);
    await reopen();
    await versions.recover();
    expect(await File.fromUri(target).exists(), isFalse);
    expect((await repository.head('book'))!.versionId, old.versionId);
    expect(await files.verify((await repository.list('book')).single), isTrue);
    expect(await repository.unfinishedOperations(), isEmpty);
  });

  test('restart completes explicitly committed cleanup and retains original quotes and current file', () async {
    final old = await versions.ensureCurrent('book');
    final oldLocation = (await repository.list('book')).single.location!;
    await addReplacement();
    final head = (await repository.head('book'))!;
    await repository.recordOperation(
      PublicationVersionOperation(
        id: 'cleanup-op',
        publicationId: 'book',
        kind: 'clear',
        state: 'prepared',
        payloadJson: jsonEncode({
          'versionId': old.versionId,
          'location': oldLocation.toString(),
        }),
        createdAt: DateTime.utc(2026),
      ),
    );
    await repository.forgetOriginal(
      'book',
      old.versionId,
      expectedGeneration: head.generation,
      operationId: 'cleanup-op',
    );
    expect(await File.fromUri(oldLocation).exists(), isTrue);
    await reopen();
    await versions.recover();
    expect(await File.fromUri(oldLocation).exists(), isFalse);
    expect((await annotations.list('book')).single.quote, 'old quote');
    expect(
      await files.verify(
        (await repository.list('book'))
            .singleWhere((v) => v.id == head.versionId),
      ),
      isTrue,
    );
  });

  for (final includeBooks in [true, false]) {
    test(
      'backup and restart preserve versions, raw original and independent migration binding includeBooks=$includeBooks',
      () async {
        await versions.ensureCurrent('book');
        await addReplacement();
        final head = (await repository.head('book'))!;
        final version = (await repository.list('book'))
            .singleWhere((v) => v.id == head.versionId);
        final originalNote = (await annotations.list('book')).single;
        final resolver = AnnotationResolver(
          reader: _Evidence(version.sha256),
          codec: const JsonAnnotationAnchorProofCodec(),
        );
        final migration = AnnotationVersionMigration(repository);
        final preview = await migration.preview(
          original: originalNote,
          target: _range(10),
          resolver: resolver,
        );
        await migration.confirm(preview, originalNote, resolver);
        final exporter = LocalLibraryBackup(
          db,
          root: () async => root,
          temporary: () async => root,
        );
        final archive = await exporter.create(includeBooks: includeBooks);
        final restored = LocalDatabase.forTesting(
          NativeDatabase(File('${root.path}/restored.sqlite')),
        );
        addTearDown(restored.close);
        final appRoot = Directory('${root.path}/restored-app');
        final importer = LocalLibraryBackup(
          restored,
          root: () async => appRoot,
          temporary: () async => root,
        );
        final plan = await importer.inspect(archive);
        await importer.restore(plan.id);
        await importer.recover();
        final copied = DriftPublicationVersionRepository(restored);
        final copiedVersions = await copied.list('book');
        expect(copiedVersions, hasLength(2));
        expect((await copied.head('book'))!.versionId, head.versionId);
        expect(
          (await copied.bindings('book')).single.anchorProof,
          preview.binding.anchorProof,
        );
        expect(
          (await DriftReadingAnnotationRepository(restored).list('book'))
              .single
              .quote,
          originalNote.quote,
        );
        expect(
          (await DriftReadingAnnotationRepository(restored).list('book'))
              .single
              .anchorProof,
          isNull,
        );
        final copiedFiles = LocalPublicationVersionFiles(
          root: () async => Directory('${appRoot.path}/library/versions'),
        );
        for (final v in copiedVersions) {
          expect(v.location != null, includeBooks);
          expect(await copiedFiles.verify(v), includeBooks);
        }
        if (includeBooks) {
          final boundResolver = AnnotationResolver(
            reader: _Evidence(version.sha256),
            codec: const JsonAnnotationAnchorProofCodec(),
            bindingLookup: (original, _) async => (
              annotation: (await copied.bindings('book')).single
                  .project(original),
              bindingId: preview.binding.id,
            ),
          );
          final resolution = await boundResolver.resolve(originalNote);
          expect(resolution.isValid, isTrue);
          expect(
            (ResolvedReadingHighlight(originalNote, resolution).locator
                    as TextOffsetLocator)
                .textRange!
                .start,
            10,
          );
          expect(originalNote.quote, 'old quote');
        }
      },
    );
  }

  test('enroll and update retain both immutable originals, exact notes and per-version progress', () async {
    await progress.save(
      ReadingProgress(
        publicationId: 'book',
        locator: _range(0),
        updatedAt: DateTime.utc(2026),
      ),
    );
    final baseline = await versions.ensureCurrent('book');
    final originalNote = await repository.annotationStamp('book', 'note');
    await addReplacement();
    final updated = (await repository.head('book'))!;
    expect(updated.generation, baseline.generation + 1);
    expect(await progress.load('book'), isNull);
    expect(await repository.annotationStamp('book', 'note'), originalNote);
    final stored = await repository.list('book');
    expect(stored, hasLength(2));
    for (final v in stored) {
      expect(await files.verify(v), isTrue);
    }
    expect(await original.readAsString(), 'a part in original text');
    await versions.select('book', baseline.versionId, updated.generation);
    expect((await progress.load('book'))!.locator, isA<TextOffsetLocator>());
    expect((await repository.head('book'))!.generation, updated.generation + 1);
  });

  test('failed head write rolls back the asset and version then removes only the new file', () async {
    final baseline = await versions.ensureCurrent('book');
    final before = (await repository.list('book')).single;
    await db.customStatement(
      "CREATE TRIGGER reject_version BEFORE UPDATE ON stored_publication_version_heads BEGIN SELECT RAISE(ABORT, 'injected head failure'); END",
    );
    await expectLater(addReplacement(), throwsA(isA<Exception>()));
    expect((await repository.head('book'))!.versionId, baseline.versionId);
    expect(await repository.list('book'), hasLength(1));
    expect(await files.verify(before), isTrue);
    expect(await repository.unfinishedOperations(), isEmpty);
    expect(
      await Directory('${root.path}/versions')
          .list()
          .where((e) => e is Directory && !e.path.endsWith('.leases'))
          .length,
      1,
    );
  });

  test('cancellation after staging preserves the old head, old notes and no partial original', () async {
    final baseline = await versions.ensureCurrent('book');
    var checks = 0;
    await expectLater(
      versions.add(
        publicationId: 'book',
        input: LocalPublicationCandidate(
          fileName: 'new.txt',
          location: replacement.uri,
        ),
        checkCancelled: () {
          if (++checks == 4) throw StateError('cancelled');
        },
      ),
      throwsStateError,
    );
    expect((await repository.head('book'))!.versionId, baseline.versionId);
    expect(await repository.list('book'), hasLength(1));
    expect(await repository.unfinishedOperations(), isEmpty);
    expect(await annotations.list('book'), hasLength(1));
  });

  test(
    'stale switch loses CAS without reverting the current asset or progress',
    () async {
      final old = await versions.ensureCurrent('book');
      await addReplacement();
      final current = (await repository.head('book'))!;
      await expectLater(
        repository.select(
          'book',
          old.versionId,
          expectedGeneration: old.generation,
        ),
        throwsA(isA<PublicationVersionConflict>()),
      );
      expect((await repository.head('book'))!.versionId, current.versionId);
    },
  );

  test('confirmed binding is separate; note edits stale previews; undo rejects a superseded binding', () async {
    await versions.ensureCurrent('book');
    await addReplacement();
    final currentHead = (await repository.head('book'))!;
    final version = (await repository.list('book'))
        .singleWhere((v) => v.id == currentHead.versionId);
    final resolver = AnnotationResolver(
      reader: _Evidence(version.sha256),
      codec: const JsonAnnotationAnchorProofCodec(),
    );
    final migration = AnnotationVersionMigration(repository);
    final originalNote = (await annotations.list('book')).single;
    final stale = await migration.preview(
      original: originalNote,
      target: _range(10),
      resolver: resolver,
    );
    await annotations.save(
      originalNote.edit(
        color: AnnotationColor.blue,
        note: 'changed',
        updatedAt: DateTime.utc(2026, 2),
      ),
    );
    await expectLater(
      migration.confirm(stale, originalNote, resolver),
      throwsA(isA<PublicationVersionConflict>()),
    );
    expect(await repository.bindings('book'), isEmpty);
    final edited = (await annotations.list('book')).single;
    final stamp = await repository.annotationStamp('book', 'note');
    final first = await migration.preview(
      original: edited,
      target: _range(10),
      resolver: resolver,
    );
    await migration.confirm(first, edited, resolver);
    final second = await migration.preview(
      original: edited,
      target: _range(20),
      resolver: resolver,
    );
    await migration.confirm(second, edited, resolver);
    await expectLater(
      repository.revoke(first.binding.id, expectedGeneration: first.generation),
      throwsA(isA<PublicationVersionConflict>()),
    );
    await repository.revoke(
      second.binding.id,
      expectedGeneration: second.generation,
    );
    expect(
      activeAnnotationBindings(await repository.bindings('book')).single.id,
      first.binding.id,
    );
    expect(await repository.annotationStamp('book', 'note'), stamp);
  });

  test('explicit cleanup keeps notes and version metadata, refuses current original, and disables old reading', () async {
    final old = await versions.ensureCurrent('book');
    await addReplacement();
    final current = (await repository.head('book'))!;
    final stamp = await repository.annotationStamp('book', 'note');
    await expectLater(
      versions.clearOriginal('book', current.versionId, current.generation),
      throwsStateError,
    );
    await versions.clearOriginal('book', old.versionId, current.generation);
    final oldVersion = (await repository.list('book'))
        .singleWhere((v) => v.id == old.versionId);
    expect(oldVersion.location, isNull);
    expect(oldVersion.sha256, hasLength(64));
    expect(await repository.annotationStamp('book', 'note'), stamp);
    await expectLater(
      versions.select('book', old.versionId, current.generation),
      throwsStateError,
    );
    expect(
      await files.verify(
        (await repository.list('book'))
            .singleWhere((v) => v.id == current.versionId),
      ),
      isTrue,
    );
  });

  test('failed reader flush prevents update before staging', () async {
    final old = await versions.ensureCurrent('book');
    final unregister = versions.sessions.register(
      'book',
      () async => throw StateError('save failed'),
    );
    await expectLater(addReplacement(), throwsStateError);
    expect((await repository.head('book'))!.versionId, old.versionId);
    expect(await repository.list('book'), hasLength(1));
    unregister();
  });

  test('file store refuses changing an existing version and rejects symlink cleanup', () async {
    final old = await versions.ensureCurrent('book');
    final v = (await repository.list('book')).single;
    final lease = await files.acquire(old.versionId);
    try {
      await expectLater(
        files.prepare(
          target: v.location!,
          input: LocalPublicationCandidate(
            fileName: 'new.txt',
            location: replacement.uri,
          ),
          format: PublicationFormat.text,
        ),
        throwsStateError,
      );
    } finally {
      await lease.release();
    }
    final outside = await File('${root.path}/outside.txt')
        .writeAsString('protected');
    await Link('${root.path}/versions/link').create(root.path);
    await expectLater(
      files.remove(Uri.file('${root.path}/versions/link/source.txt')),
      throwsFormatException,
    );
    expect(await outside.readAsString(), 'protected');
  });
}
