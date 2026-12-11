import 'package:fbooks/application/kavita/kavita_credentials.dart';

import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:fbooks/application/kavita/kavita_client.dart';
import 'package:fbooks/application/library/publication_versions.dart';
import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/catalog_library.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/data/kavita/http_kavita_client.dart';
import 'package:fbooks/data/kavita/local_kavita_importer.dart';
import 'package:fbooks/data/persistence/drift_library_source_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_version_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_annotation_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/storage/publication_version_files.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/mansou_fakes.dart';

class _Files implements ManagedAssetStore {
  _Files(this.root);
  final Directory root;
  @override
  Future<Uri> save({
    required String assetId,
    required String fileName,
    required Stream<Uint8List> bytes,
  }) async {
    final file = File('${root.path}/$assetId.${fileName.split('.').last}');
    final sink = file.openWrite();
    try {
      await for (final chunk in bytes) {
        sink.add(chunk);
      }
      await sink.close();
      return file.uri;
    } catch (_) {
      await sink.close();
      if (await file.exists()) await file.delete();
      rethrow;
    }
  }

  @override
  Future<void> delete(Uri location) async {
    final f = File.fromUri(location);
    if (await f.exists()) await f.delete();
  }
}

void main() {
  late Directory root;
  late LocalDatabase db;
  late DriftPublicationRepository books;
  late DriftPublicationVersionRepository versions;
  late LocalPublicationVersionFiles versionFiles;
  late _Files files;
  late MemoryMansouTokens tokens;
  late HttpKavitaClient client;
  late MockClient transport;
  late LocalKavitaImporter importer;
  late Uint8List original;
  late List<int> payload;
  late LibrarySource source;
  int downloadStatus = 200;
  bool packaged = false;
  List<String> archiveNames = [];
  Completer<void>? started;
  Completer<void>? release;
  int calls = 0;
  CatalogBook seed({String key = '1:11:101'}) => CatalogBook(
    source: source,
    key: key,
    sourceKey: '1',
    title: 'Book',
    format: PublicationFormat.epub,
  );
  LocalKavitaImporter makeImporter() => LocalKavitaImporter(
    client: client,
    database: db,
    publications: books,
    assets: files,
    versions: versions,
    versionFiles: versionFiles,
  );
  setUp(() async {
    root = await Directory.systemTemp.createTemp('fbooks-kavita-import-test-');
    final managed = await Directory('${root.path}/managed').create();
    files = _Files(managed);
    db = LocalDatabase.forTesting(
      NativeDatabase(File('${root.path}/library.sqlite')),
    );
    books = DriftPublicationRepository(db);
    versions = DriftPublicationVersionRepository(db);
    versionFiles = LocalPublicationVersionFiles(
      root: () async => Directory('${root.path}/versions'),
    );
    source = LibrarySource(
      id: 'kavita',
      kind: LibrarySourceKind.kavita,
      name: 'Kavita',
      endpoint: Uri.parse('http://localhost/reader/'),
    );
    await DriftLibrarySourceRepository(db).save(source);
    tokens = MemoryMansouTokens();
    await tokens.save(source.id, bindKavitaToken(source, 'fixture-key'));
    original = await File('test/fixtures/epub/complex-reading-images.epub')
        .readAsBytes();
    payload = original;
    downloadStatus = 200;
    packaged = false;
    archiveNames = [];
    started = null;
    release = null;
    calls = 0;
    transport = MockClient((request) async {
      expect(request.headers['x-api-key'], 'fixture-key');
      expect(request.followRedirects, isFalse);
      final Object data;
      if (request.url.path.endsWith('/Download/chapter')) {
        calls++;
        if (started?.isCompleted == false) started!.complete();
        await release?.future;
        if (downloadStatus != 200) return http.Response('', downloadStatus);
        if (!packaged) return http.Response.bytes(payload, 200);
        final archive = Archive();
        for (final name
            in archiveNames.isEmpty
                ? ['book.epub', 'other.epub']
                : archiveNames) {
          archive.addFile(ArchiveFile(name, payload.length, payload));
        }
        return http.Response.bytes(ZipEncoder().encode(archive), 200);
      }
      if (request.url.path.endsWith('/metadata')) {
        data = {
          'seriesId': 1,
          'summary': 'Description',
          'writers': [
            {'name': 'Writer'},
          ],
        };
      } else if (request.url.path.endsWith('/volumes')) {
        data = [
          {
            'id': 10,
            'seriesId': 1,
            'name': '-100000',
            'chapters': [
              {
                'id': 11,
                'volumeId': 10,
                'titleName': 'Book',
                'files': [
                  {
                    'id': 101,
                    'filePath': '/server/books/book.epub',
                    'format': 3,
                    'bytes': payload.length,
                  },
                  if (packaged)
                    {
                      'id': 102,
                      'filePath': '/server/other/other.epub',
                      'format': 3,
                      'bytes': payload.length,
                    },
                ],
              },
            ],
          },
        ];
      } else {
        data = {'id': 1, 'name': 'Series', 'libraryId': 1, 'format': 3};
      }
      return http.Response(jsonEncode(data), 200);
    });
    client = HttpKavitaClient(transport, tokens);
    importer = makeImporter();
  });
  tearDown(() async {
    if (release != null && !release!.isCompleted) release!.complete();
    transport.close();
    await db.close();
    await root.delete(recursive: true);
  });

  test('真实 EPUB 原件入库，重复离线调用不联网且修复保留进度和批注', () async {
    final first = await importer.acquire(seed(), MansouImportCancellation());
    expect(first.source.kind, LibrarySourceKind.kavita);
    expect(first.series, 'Series');
    expect(calls, 1);
    final local = first.assets.singleWhere(
      (a) => a.kind == PublicationAssetKind.managedFile,
    );
    expect(await File.fromUri(local.location).readAsBytes(), original);
    expect(
      first.assets.any((a) => a.location.toString().contains('fixture-key')),
      isFalse,
    );
    final restored = catalogBookFromPublication(first)!;
    expect(restored.key, seed().key);
    expect(restored.identity, seed().identity);
    final progress = DriftReadingProgressRepository(db);
    final annotation = DriftReadingAnnotationRepository(db);
    final time = DateTime.utc(2026, 12, 11);
    const locator = TextOffsetLocator(chapterIndex: 1, offset: 12);
    await progress.save(
      ReadingProgress(
        publicationId: first.id,
        locator: locator,
        updatedAt: time,
      ),
    );
    await annotation.save(
      ReadingAnnotation(
        id: 'note',
        publicationId: first.id,
        locator: TextOffsetLocator(
          chapterIndex: 0,
          offset: 0,
          textRange: TextRange(
            chapterKey: 'c',
            revision: 'v',
            start: 0,
            end: 4,
          ),
        ),
        quote: 'Book',
        color: AnnotationColor.yellow,
        note: 'Keep original note',
        createdAt: time,
        updatedAt: time,
      ),
    );
    final beforeProgress = await db
        .customSelect('SELECT * FROM stored_reading_progresses')
        .get();
    final beforeNotes = await db
        .customSelect('SELECT * FROM stored_reading_annotations')
        .get();
    downloadStatus = 401;
    expect(
      (await importer.acquire(restored, MansouImportCancellation())).id,
      first.id,
    );
    expect(calls, 1);
    await File.fromUri(local.location).delete();
    downloadStatus = 200;
    final repaired = await importer.acquire(
      restored,
      MansouImportCancellation(),
    );
    expect(repaired.id, first.id);
    expect(calls, 2);
    expect(
      (await db.customSelect('SELECT * FROM stored_reading_progresses').get())
          .single
          .data,
      beforeProgress.single.data,
    );
    expect(
      (await db.customSelect('SELECT * FROM stored_reading_annotations').get())
          .single
          .data,
      beforeNotes.single.data,
    );
  });

  test('失败保留元数据，重试原身份，数据库拒绝发布时删除暂存原件', () async {
    downloadStatus = 401;
    await expectLater(
      importer.acquire(seed(), MansouImportCancellation()),
      throwsA(isA<KavitaRequestException>()),
    );
    final placeholder = (await books.listPublications()).single;
    expect(placeholder.assets.any((a) => a.kind.isReadableLocalFile), isFalse);
    downloadStatus = 200;
    await db.customStatement(
      "CREATE TRIGGER refuse_original BEFORE INSERT ON stored_publication_assets WHEN NEW.kind='managedFile' BEGIN SELECT RAISE(ABORT, 'refuse original'); END",
    );
    await expectLater(
      importer.acquire(seed(), MansouImportCancellation()),
      throwsA(anything),
    );
    expect(await files.root.list().toList(), isEmpty);
    expect(
      (await books.findById(placeholder.id))!.assets
          .any((a) => a.kind.isReadableLocalFile),
      isFalse,
    );
    await db.customStatement('DROP TRIGGER refuse_original');
    expect(
      (await importer.acquire(seed(), MansouImportCancellation())).id,
      placeholder.id,
    );
  });

  test('取消在完整数据到达但发布前发生，保留可重试元数据并清理文件', () async {
    final cancel = MansouImportCancellation();
    await expectLater(
      importer.acquire(
        seed(),
        cancel,
        onProgress: (_) => cancel.isCancelled = true,
      ),
      throwsA(isA<MansouImportCancelled>()),
    );
    expect(await files.root.list().toList(), isEmpty);
    expect(
      (await books.listPublications()).single.assets.any(
        (a) => a.kind.isReadableLocalFile,
      ),
      isFalse,
    );
    expect(
      await importer.acquire(seed(), MansouImportCancellation()),
      isA<Publication>(),
    );
  });

  test('远端原件已变化时拒绝修复，不改写原记录和摘要', () async {
    final first = await importer.acquire(seed(), MansouImportCancellation());
    final local = first.assets.singleWhere((a) => a.kind.isReadableLocalFile);
    await File.fromUri(local.location).delete();
    final snapshot = first.assets.map((a) => a.location.toString()).toList();
    payload = [...original, 0];
    await expectLater(
      importer.acquire(seed(), MansouImportCancellation()),
      throwsA(isA<KavitaOriginalChanged>()),
    );
    expect(
      (await books.findById(first.id))!.assets
          .map((a) => a.location.toString()),
      snapshot,
    );
    expect(await files.root.list().toList(), isEmpty);
  });

  test('下载中正式删除出版物不会被完成事件复活', () async {
    started = Completer<void>();
    release = Completer<void>();
    final expectation = expectLater(
      importer.acquire(seed(), MansouImportCancellation()),
      throwsStateError,
    );
    await started!.future;
    final pending = (await books.listPublications()).single;
    await books.delete(pending.id);
    release!.complete();
    await expectation;
    expect(await books.listPublications(), isEmpty);
    expect(await files.root.list().toList(), isEmpty);
  });

  test('两个独立导入器竞争同一书，仅一个事务发布，另一方清理暂存', () async {
    started = Completer<void>();
    release = Completer<void>();
    Future<Object> outcome(LocalKavitaImporter target) async {
      try {
        return await target.acquire(seed(), MansouImportCancellation());
      } catch (e) {
        return e;
      }
    }

    final first = outcome(importer);
    await started!.future;
    final second = outcome(makeImporter());
    while (calls < 2) {
      await Future<void>.delayed(Duration.zero);
    }
    release!.complete();
    final values = await Future.wait([first, second]);
    expect(values.whereType<Publication>(), hasLength(1));
    expect(values.whereType<StateError>(), hasLength(1));
    expect(await files.root.list().toList(), hasLength(1));
    expect(await books.listPublications(), hasLength(1));
  });

  test('多文件传输 ZIP 每个原件独立入库，不以共享下载链接合并书籍', () async {
    packaged = true;
    final first = await importer.acquire(seed(), MansouImportCancellation());
    final second = await importer.acquire(
      seed(key: '1:11:102'),
      MansouImportCancellation(),
    );
    expect(first.id, isNot(second.id));
    expect(await books.listPublications(), hasLength(2));
    for (final book in [first, second]) {
      final local = book.assets.singleWhere((a) => a.kind.isReadableLocalFile);
      expect(await File.fromUri(local.location).readAsBytes(), original);
    }
  });

  test('传输 ZIP 路径穿越或同名原件歧义在发布前拒绝', () async {
    packaged = true;
    for (final names in [
      ['../book.epub', 'other.epub'],
      ['a/book.epub', 'b/book.epub'],
    ]) {
      archiveNames = names;
      await expectLater(
        importer.acquire(seed(), MansouImportCancellation()),
        throwsFormatException,
      );
      expect(await files.root.list().toList(), isEmpty);
    }
  });

  test('已纳管版本的缺失原件按原路径恢复，当前指针和历史保持', () async {
    final first = await importer.acquire(seed(), MansouImportCancellation());
    final service = PublicationVersions(
      repository: versions,
      publications: books,
      files: versionFiles,
      sessions: PublicationVersionSessions(),
      discardDuplicateManagedFile: files.delete,
    );
    final head = await service.ensureCurrent(first.id);
    final version = (await versions.list(first.id)).single;
    await File.fromUri(version.location!).delete();
    final repaired = await importer.acquire(seed(), MansouImportCancellation());
    expect(
      repaired.assets.singleWhere((a) => a.kind.isReadableLocalFile).location,
      version.location,
    );
    expect(
      await versionFiles.verify((await versions.list(first.id)).single),
      isTrue,
    );
    final after = await versions.head(first.id);
    expect(after!.versionId, head.versionId);
    expect(after.generation, head.generation);
    expect(
      (await versions.list(first.id)).single.sha256,
      sha256.convert(original).toString(),
    );
  });
}
