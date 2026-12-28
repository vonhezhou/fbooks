import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/local_publication_repairer.dart';
import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/backup/local_library_backup.dart';
import 'package:fbooks/data/import/local_document_asset_writer.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/reader/local_document_publication_inspector.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/comic_archive_file_name_encoding_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/peer_database.dart';
import '../../support/document_folder_fixture.dart';

class _Store implements ManagedAssetStore {
  _Store(this.root);
  final Directory root;
  bool fail = false;
  @override
  Future<Uri> save({
    required String assetId,
    required String fileName,
    required Stream<Uint8List> bytes,
  }) async {
    if (fail) throw const FileSystemException('disk unavailable');
    await root.create(recursive: true);
    final file = File('${root.path}/$assetId.fbooksdoc');
    final sink = file.openWrite();
    await sink.addStream(bytes);
    await sink.close();
    return file.uri;
  }

  @override
  Future<void> delete(Uri location) async => File.fromUri(location).delete();
}

class _Encoding implements ComicArchiveFileNameEncodingRepository {
  bool fail = false;
  @override
  Future<String?> load(String publicationId) async => null;
  @override
  Future<void> save(String publicationId, String? value) async {}
  @override
  Future<void> delete(String publicationId) async {
    if (fail) throw StateError('encoding preferences unavailable');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late Directory root;
  late Directory temporary;
  late LocalDatabase database;
  late DriftPublicationRepository repository;
  late _Store store;
  late LocalDocumentAssetWriter writer;
  late LocalPublicationImporter importer;
  late LocalPublicationCandidate candidate;
  final factory = LocalFlowReadingSessionFactory(registerFont: (_) async {});
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    directory = await Directory.systemTemp.createTemp(
      'fbooks-document-import-',
    );
    root = Directory('${directory.path}/original');
    await writeDocumentFolderFixture(root);
    temporary = Directory('${directory.path}/temporary');
    await temporary.create();
    database = LocalDatabase.forTesting(NativeDatabase.memory());
    repository = DriftPublicationRepository(database);
    store = _Store(Directory('${directory.path}/managed'));
    writer = LocalDocumentAssetWriter(store, temporary: () async => temporary);
    importer = LocalPublicationImporter(
      repository,
      store,
      assetWriter: writer,
      publicationFormatInspector: LocalDocumentPublicationInspector(),
    );
    candidate = LocalPublicationCandidate(
      fileName: 'docs/index.md',
      location: File('${root.path}/docs/index.md').uri,
      resourceRoot: root.uri,
    );
  });
  tearDown(() async {
    await database.close();
    await directory.delete(recursive: true);
  });
  Uri managed(Publication publication) => publication.assets
      .singleWhere((asset) => asset.kind == PublicationAssetKind.managedFile)
      .location;

  test(
    'folder access ends after import, duplicate detection and failed repair',
    () async {
      var releases = 0;
      LocalPublicationCandidate scoped() => LocalPublicationCandidate(
        fileName: candidate.fileName,
        location: candidate.location,
        resourceRoot: candidate.resourceRoot,
        access: LocalPublicationAccess(() async {
          releases++;
        }),
      );
      final result = await importer.importCandidates([scoped()]);
      expect(releases, 1);
      expect(
        (await importer.importCandidates([scoped()])).duplicates,
        hasLength(1),
      );
      expect(releases, 2);
      final repairer = LocalPublicationRepairer(
        repository,
        store,
        comicArchiveFileNameEncodingRepository: _Encoding(),
        assetWriter: writer,
      );
      await expectLater(
        repairer.repair(publicationId: 'missing', replacement: scoped()),
        throwsStateError,
      );
      expect(releases, 3);
      await repairer.repair(
        publicationId: result.imported.single.id,
        replacement: scoped(),
      );
      expect(releases, 4);
    },
  );

  test('failed import releases every acquired candidate including unprocessed entries', () async {
    var releases = 0;
    LocalPublicationCandidate scoped() => LocalPublicationCandidate(
      fileName: candidate.fileName,
      location: candidate.location,
      resourceRoot: candidate.resourceRoot,
      access: LocalPublicationAccess(() async {
        releases++;
      }),
    );
    store.fail = true;
    await expectLater(
      importer.importCandidates([scoped(), scoped()]),
      throwsA(isA<FileSystemException>()),
    );
    expect(releases, 2);
    expect(await repository.listPublications(), isEmpty);
  });

  test('normal import, deduplication, source removal and backup preserve a readable document bundle', () async {
    final result = await importer.importCandidates([candidate]);
    final book = result.imported.single;
    expect(book.format, PublicationFormat.markdown);
    expect(book.title, '读物');
    expect((await importer.importCandidates([candidate])).duplicates, [
      candidate,
    ]);
    expect(await temporary.list().length, 0);
    final session = await factory.open(book);
    final chapter = await session.loadChapter(0);
    final range = FlowTextIndex(chapter).range(5, 5);
    await session.close();
    final preferences = await SharedPreferences.getInstance();
    final backup = LocalLibraryBackup(
      database,
      root: () async => Directory('${directory.path}/support'),
      temporary: () async => temporary,
      preferences: () async => preferences,
    );
    final archive = await backup.create(includeBooks: true);
    await root.delete(recursive: true);
    final restoredDb = PeerDatabase.memory();
    addTearDown(restoredDb.close);
    final restore = LocalLibraryBackup(
      restoredDb,
      root: () async => Directory('${directory.path}/restore'),
      temporary: () async => temporary,
      preferences: () async => preferences,
    );
    final plan = await restore.inspect(archive);
    await restore.restore(plan.id);
    final restored = (await DriftPublicationRepository(
      restoredDb,
    ).listPublications()).single;
    final reopened = await factory.open(restored);
    addTearDown(reopened.close);
    expect(
      FlowTextIndex(await reopened.loadChapter(0)).validate(range),
      TextRangeStatus.resolved,
    );
    expect(
      (await reopened.loadChapter(0)).blocks
          .any((block) => block.imageBytes != null),
      true,
    );
    expect(
      (await (reopened as FlowSearchReadingSession).loadSearchChapter(1)).text,
      contains('Linked chapter'),
    );
  });

  test(
    'failed persistence and bundle writes clean staged copies and allow retry',
    () async {
      store.fail = true;
      await expectLater(
        importer.importCandidates([candidate]),
        throwsA(isA<FileSystemException>()),
      );
      expect(await temporary.list().length, 0);
      expect(await repository.listPublications(), isEmpty);
      store.fail = false;
      await database.customStatement('PRAGMA query_only = ON');
      await expectLater(
        importer.importCandidates([candidate]),
        throwsA(anything),
      );
      await database.customStatement('PRAGMA query_only = OFF');
      expect(await store.root.list().length, 0);
      expect(await temporary.list().length, 0);
      expect(
        (await importer.importCandidates([candidate])).imported,
        hasLength(1),
      );
    },
  );

  test('repair preserves old data on failure and keeps committed bundles after later preference failures', () async {
    final original = (await importer.importCandidates([candidate]))
        .imported
        .single;
    final previous = managed(original);
    final replacement = Directory('${directory.path}/replacement');
    await writeDocumentFolderFixture(replacement);
    final entry = File('${replacement.path}/docs/index.md');
    final fresh = LocalPublicationCandidate(
      fileName: 'docs/index.md',
      location: entry.uri,
      resourceRoot: replacement.uri,
    );
    final encoding = _Encoding();
    final repairer = LocalPublicationRepairer(
      repository,
      store,
      assetWriter: writer,
      publicationFormatInspector: LocalDocumentPublicationInspector(),
      comicArchiveFileNameEncodingRepository: encoding,
    );
    await entry.writeAsBytes([0xff, 0x20]);
    await expectLater(
      repairer.repair(publicationId: original.id, replacement: fresh),
      throwsA(anything),
    );
    expect(managed((await repository.findById(original.id))!), previous);
    expect(await File.fromUri(previous).exists(), true);
    await writeDocumentFolderFixture(replacement);
    encoding.fail = true;
    await expectLater(
      repairer.repair(publicationId: original.id, replacement: fresh),
      throwsStateError,
    );
    final committed = (await repository.findById(original.id))!;
    expect(await File.fromUri(managed(committed)).exists(), true);
    final session = await factory.open(committed);
    expect((await session.loadChapter(0)).text, contains('Stable Markdown'));
    await session.close();
    encoding.fail = false;
    expect(
      (await repairer.repair(
        publicationId: original.id,
        replacement: fresh,
      )).id,
      original.id,
    );
  });

  test('folder candidates require the resource writer and HTML entries select the HTML reader', () async {
    await expectLater(
      LocalPublicationImporter(repository, store).importCandidates([candidate]),
      throwsUnsupportedError,
    );
    final html = LocalPublicationCandidate(
      fileName: 'next.html',
      location: File('${root.path}/next.html').uri,
      resourceRoot: root.uri,
    );
    final book = (await importer.importCandidates([html])).imported.single;
    expect(book.format, PublicationFormat.html);
    final session = await factory.open(book);
    addTearDown(session.close);
    expect((await session.loadChapter(0)).text, contains('Linked chapter'));
    expect(
      (await session.loadChapter(0)).blocks
          .any((block) => block.imageBytes != null),
      true,
    );
  });
}
