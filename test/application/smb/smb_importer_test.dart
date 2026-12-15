import 'dart:async';

import 'package:archive/archive.dart';
import 'package:fbooks/data/remote_files/remote_comic_reader.dart';
import 'package:fbooks/data/remote_files/remote_cbz.dart';
import 'package:fbooks/data/persistence/drift_reading_bookmark_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:fbooks/domain/reading/reading_bookmark.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';

import 'dart:convert';

import 'package:fbooks/data/backup/backup_tables.dart';
import 'package:fbooks/data/persistence/drift_library_source_repository.dart';
import 'package:fbooks/application/transfers/transfer_tasks.dart';
import 'package:fbooks/application/transfers/tracked_downloads.dart';
import 'package:fbooks/data/kavita/kavita_original_files.dart';

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/local_publication_repairer.dart';
import 'package:fbooks/application/library/publication_import_coordinator.dart';
import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/application/remote_files/remote_file_importer.dart';
import 'package:fbooks/data/import/file_shared_publication_identity.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/preferences/shared_preferences_comic_archive_file_name_encoding_repository.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/opds_fakes.dart';
import '../../support/mansou_fakes.dart';
import '../../support/smb_fixture.dart';

class _Store implements ManagedAssetStore {
  _Store(this.root);
  final Directory root;
  @override
  Future<Uri> save({
    required String assetId,
    required String fileName,
    required Stream<Uint8List> bytes,
  }) async {
    final f = File('${root.path}/$assetId.txt');
    await bytes.cast<List<int>>().pipe(f.openWrite());
    return f.uri;
  }

  @override
  Future<void> delete(Uri location) => File.fromUri(location).delete();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final endpoint = smbEndpoint('NAS', '共享', signedOnly: false);
  final login = RemoteFileLogin('reader', 'private');
  final item = RemoteFileEntry(['书', 'A.txt'], size: 3);
  test('rejects unsafe segments, credential URLs and folder-only formats', () {
    for (final bad in [
      '',
      '..',
      '.',
      'x/../a',
      'a\\b',
      'c:',
      'a\x00',
      'a.',
      'b ',
    ]) {
      expect(() => RemoteFileEntry([bad]), throwsFormatException);
    }
    for (final bad in [
      'smb://u:p@nas/books',
      'smb://nas/a%2Fb',
      'smb://nas/books?token=bad',
      'http://nas/books',
    ]) {
      expect(() => checkedSmbEndpoint(Uri.parse(bad)), throwsFormatException);
    }
    expect(supportedRemoteFile('chapter.html'), isFalse);
    expect(supportedRemoteFile('book.fb2.zip'), isTrue);
    expect(supportedRemoteFile('book.cbr'), isFalse);
  });
  test('stored account bound to endpoint and mode, credentials roll back with source', () async {
    final repo = FakeLibrarySourceRepository();
    final tokens = MemoryMansouTokens();
    final sources = RemoteFileSources(
      repo,
      tokens,
      FixtureShare(),
      kind: LibrarySourceKind.smb,
    );
    final s = await sources.save(endpoint, login, 'Home');
    expect(s.endpoint!.userInfo, isEmpty);
    expect(s.id, isNot(contains('reader')));
    final stale = LibrarySource(
      id: s.id,
      kind: s.kind,
      name: s.name,
      endpoint: endpoint.replace(scheme: 'smb+signed'),
    );
    await expectLater(
      sources.login(stale),
      throwsA(RemoteFileFailure.credentials),
    );
    repo.failSave = true;
    await expectLater(
      sources.save(
        endpoint,
        RemoteFileLogin('reader', 'changed'),
        'Home',
        previous: s,
      ),
      throwsStateError,
    );
    expect((await sources.login(s)).password, 'private');
    repo.failDelete = true;
    await expectLater(sources.remove(s), throwsStateError);
    expect((await sources.login(s)).user, 'reader');
    repo.failDelete = false;
    await sources.remove(s);
    expect(tokens.values, isEmpty);
  });
  for (final kind in [LibrarySourceKind.smb, LibrarySourceKind.webdav]) {
    test(
      '${kind.name} backup keeps only a canonical endpoint and rejects injected credentials',
      () async {
        final db = LocalDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final manager = RemoteFileSources(
          DriftLibrarySourceRepository(db),
          MemoryMansouTokens(),
          FixtureShare(),
          kind: kind,
        );
        final address = kind == LibrarySourceKind.webdav
            ? webdavEndpoint('https://nas:9443/Books/')
            : endpoint;
        final source = await manager.save(address, login, 'NAS');
        expect(item.identity(source).scheme, 'fbooks-${kind.name}');
        if (kind == LibrarySourceKind.webdav) {
          final stale = LibrarySource(
            id: source.id,
            name: source.name,
            kind: kind,
            endpoint: address.replace(port: 9444),
          );
          await expectLater(
            manager.login(stale),
            throwsA(RemoteFileFailure.credentials),
          );
          await expectLater(
            manager.save(stale.endpoint!, login, 'NAS', previous: source),
            throwsA(RemoteFileFailure.changed),
          );
        }

        final definitions = backupTables(db);
        final tables = {for (final t in definitions) t.name: await t.read(db)};
        final manifest = {
          'app': 'fbooks',
          'schema': db.schemaVersion,
          'tables': tables,
        };
        final serialized = jsonEncode(
          validateBackupTables(manifest, definitions, db.schemaVersion),
        );
        expect(serialized, isNot(contains(login.password)));
        expect(serialized, isNot(contains(login.user)));
        tables['stored_library_sources']!.single['endpoint'] =
            kind == LibrarySourceKind.webdav
            ? 'https://user:password@nas/books/'
            : 'smb://user:password@nas/books';
        expect(
          () => validateBackupTables(manifest, definitions, db.schemaVersion),
          throwsFormatException,
        );
      },
    );
  }
  group('offline managed imports', () {
    late LocalDatabase db;
    late RemoteFileImporter importer;
    late FixtureShare share;
    late LibrarySource source;
    late RemoteFileSources sources;
    late DriftPublicationRepository books;
    late Directory dir;
    late MansouImportCancellation token;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      dir = await Directory.systemTemp.createTemp();
      db = LocalDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() async {
        await db.close();
        await dir.delete(recursive: true);
      });
      final store = _Store(dir);
      books = DriftPublicationRepository(db);
      share = FixtureShare();
      sources = RemoteFileSources(
        FakeLibrarySourceRepository(),
        MemoryMansouTokens(),
        share,
        kind: LibrarySourceKind.smb,
      );
      source = await sources.save(endpoint, login, 'Example');
      token = MansouImportCancellation();
      const identity = FileSharedPublicationIdentity();
      importer = RemoteFileImporter(
        sources,
        ManagedFileImport(
          validate: validateDownloadedOriginal,
          books: books,
          importer: LocalPublicationImporter(books, store),
          repairer: LocalPublicationRepairer(
            books,
            store,
            sharedIdentity: identity,
            comicArchiveFileNameEncodingRepository:
                SharedPreferencesComicArchiveFileNameEncodingRepository(),
          ),
          identity: identity,
          coordinator: PublicationImportCoordinator(),
          freeBytes: (_) async => share.comic == null ? 100 : null,
        ),
        comicDigest: RemoteCbz.localDigest,
      );
    });
    Future<Publication> get([RemoteFileEntry? e]) => importer.acquire(
      source,
      e ?? item,
      token,
      progress: (_) {},
      committing: () {},
    );
    File local(Publication book) => File.fromUri(
      book.assets
          .singleWhere((a) => a.kind == PublicationAssetKind.managedFile)
          .location,
    );
    test('parallel page reads share one connection and close during connect drains it', () async {
      final archive = Archive()
        ..addFile(ArchiveFile.bytes('1.jpg', Uint8List.fromList([1])))
        ..addFile(ArchiveFile.bytes('2.jpg', Uint8List.fromList([2])));
      share.payload = ZipEncoder().encode(archive);
      final entry = share.comic = RemoteFileEntry(
        ['书', 'book.cbz'],
        size: share.payload.length,
        fileId: 1,
        modified: DateTime.utc(2026),
        changed: DateTime.utc(2026),
      );
      final reader = RemoteComicReader(
        sources,
        books,
        importer.files.coordinator,
        SharedPreferencesComicArchiveFileNameEncodingRepository(),
        RemotePageCache(() async => Directory('${dir.path}/cache'), limit: 0),
      );
      final book = await reader.prepare(source, entry, token);
      final session = await reader.open(book, MansouImportCancellation());
      final started = Completer<void>();
      final ready = Completer<void>();
      share.connecting = () {
        if (!started.isCompleted) started.complete();
        return ready.future;
      };
      final pages = Future.wait([session.readPage(0), session.readPage(1)]);
      await started.future;
      ready.complete();
      expect(await pages, [
        [1],
        [2],
      ]);
      expect(share.connections, 1);
      await session.close();
      expect(share.disconnections, 1);
      await reader.prepare(source, entry, token);
      final next = await reader.open(book, MansouImportCancellation());
      final waiting = Completer<void>();
      final connected = Completer<void>();
      share.connecting = () {
        waiting.complete();
        return connected.future;
      };
      final result = expectLater(
        next.readPage(1),
        throwsA(isA<MansouImportCancelled>()),
      );
      await waiting.future;
      final closing = next.close();
      connected.complete();
      await closing;
      await result;
      expect(share.disconnections, 2);
    });

    test('direct CBZ retains bookmarks and progress through eviction, failure and matching download', () async {
      final archive = Archive()
        ..addFile(ArchiveFile.bytes('10.jpg', Uint8List.fromList([9, 8, 7])))
        ..addFile(ArchiveFile.bytes('2.jpg', Uint8List.fromList([1, 2, 3])));
      share.payload = ZipEncoder().encode(archive);
      RemoteFileEntry entry(int version) => RemoteFileEntry(
        ['书', 'book.cbz'],
        size: share.payload.length,
        fileId: 23,
        modified: DateTime.utc(2026),
        changed: DateTime.utc(2026, 1, version),
      );
      final item = share.comic = entry(1);
      final root = Directory('${dir.path}/cache');
      final reader = RemoteComicReader(
        sources,
        books,
        importer.files.coordinator,
        SharedPreferencesComicArchiveFileNameEncodingRepository(),
        RemotePageCache(() async => root, limit: 3),
      );
      final book = await reader.prepare(source, item, token);
      final session = await reader.open(book, MansouImportCancellation());
      expect(session.document.pages.first.name, '2.jpg');
      expect(
        share.rangeBytes,
        share.payload.length,
        reason: 'first open reuses the verified directory',
      );
      expect(await session.readPage(0), [1, 2, 3]);
      share.failure = RemoteFileFailure.unavailable;
      expect(await session.readPage(0), [1, 2, 3]);
      await expectLater(
        session.readPage(1),
        throwsA(RemoteFileFailure.unavailable),
      );
      share.failure = null;
      expect(await session.readPage(1), [9, 8, 7]);
      expect(share.connections, 2);
      expect(share.disconnections, 1);
      expect(await root.list().length, 1);
      share.failure = RemoteFileFailure.changed;
      await expectLater(
        session.readPage(0),
        throwsA(RemoteFileFailure.changed),
      );
      share.failure = null;
      await expectLater(
        session.readPage(1),
        throwsA(RemoteFileFailure.changed),
      );
      await session.close();
      final reopened = await reader.open(book, MansouImportCancellation());
      await reopened.close();
      await expectLater(
        reopened.readPage(0),
        throwsA(isA<MansouImportCancelled>()),
      );
      final progress = DriftReadingProgressRepository(db);
      final marks = DriftReadingBookmarkRepository(db);
      const locator = ComicPageLocator(1);
      await progress.save(
        ReadingProgress(
          publicationId: book.id,
          locator: locator,
          updatedAt: DateTime.now(),
        ),
      );
      await marks.add(
        ReadingBookmark(
          id: 'mark',
          publicationId: book.id,
          name: 'page',
          locator: locator,
          createdAt: DateTime.now(),
        ),
      );
      await root.delete(recursive: true);
      expect((await reader.prepare(source, item, token)).id, book.id);
      share.comic = entry(2);
      await expectLater(
        reader.open(book, token),
        throwsA(RemoteFileFailure.changed),
      );
      share.comic = item;
      share.failure = RemoteFileFailure.unavailable;
      await expectLater(get(item), throwsA(RemoteFileFailure.unavailable));
      expect(
        RemoteComicReader.identity((await books.findById(book.id))!),
        isNotNull,
      );
      share.failure = null;
      final converted = await get(item);
      expect(converted.id, book.id);
      expect(await local(converted).readAsBytes(), share.payload);
      expect((await marks.list(converted.id)).single.name, 'page');
      expect(
        ((await progress.load(converted.id))!.locator as ComicPageLocator)
            .pageIndex,
        1,
      );
      expect(RemoteComicReader.identity(converted), isNull);
      expect((await books.listPublications()).length, 1);
    });
    test(
      'task retry reuses the task and rejects cancellation after commit begins',
      () async {
        final tasks = TransferTasks();
        addTearDown(tasks.close);
        final tracker = TrackedDownloads(
          tasks: tasks,
          remoteFileImporter: (_) => importer,
          opdsImporter: () => throw UnimplementedError(),
          mansouImporter: () => throw UnimplementedError(),
          audioImporter: () => throw UnimplementedError(),
          urlImporter: () => throw UnimplementedError(),
        );
        share.failure = RemoteFileFailure.unavailable;
        await expectLater(
          tracker.remoteFile(source, item),
          throwsA(RemoteFileFailure.unavailable),
        );
        final id = tasks.tasks.single.id;
        expect(tasks.canRetry(id), isTrue);
        share.failure = null;
        final stages = <TransferStage>[];
        final sub = tasks.changes.listen((rows) {
          stages.add(rows.single.stage);
          if (rows.single.stage == TransferStage.importing) {
            expect(tasks.canCancel(id), isFalse);
          }
        });
        addTearDown(sub.cancel);
        await tasks.retry(id);
        expect(stages, contains(TransferStage.importing));
        expect(tasks.tasks.single.stage, TransferStage.completed);
        expect(await books.listPublications(), hasLength(1));
      },
    );
    test('deduplicates paths and hashes, preserves offline book after removing share', () async {
      final book = await get();
      expect((await get()).id, book.id);
      expect(share.reads, 1);
      final other = RemoteFileEntry(['B.txt'], size: 3);
      expect((await get(other)).id, book.id);
      expect(
        (await books.findByAssetLocation(other.identity(source)))?.id,
        book.id,
      );
      await sources.remove(source);
      expect(
        await local((await books.listPublications()).single).readAsBytes(),
        share.payload,
      );
    });
    test(
      'missing original requires matching bytes even for same path and length',
      () async {
        final original = await get();
        await local(original).delete();
        share.payload = [4, 5, 6];
        await expectLater(get(), throwsA(RemoteFileFailure.changed));
        expect(await dir.list().isEmpty, isTrue);
        share.payload = [1, 2, 3];
        final repaired = await get();
        expect(repaired.id, original.id);
        expect(await local(repaired).readAsBytes(), share.payload);
      },
    );
    test(
      'partial, failed, and cancelled reads clean staging, retry works',
      () async {
        share.payload = [1];
        await expectLater(get(), throwsA(RemoteFileFailure.changed));
        share.payload = [1, 2, 3];
        share.failure = RemoteFileFailure.unavailable;
        await expectLater(get(), throwsA(RemoteFileFailure.unavailable));
        share.failure = null;
        share.afterWrite = () async {
          token.isCancelled = true;
        };
        await expectLater(get(), throwsA(isA<MansouImportCancelled>()));
        expect(File(share.destination!).parent.existsSync(), isFalse);
        expect(await books.listPublications(), isEmpty);
        share.afterWrite = null;
        token = MansouImportCancellation();
        expect(await local(await get()).exists(), isTrue);
      },
    );
    test(
      'authentication failure during download allows a corrected login',
      () async {
        share.failure = RemoteFileFailure.credentials;
        await expectLater(get(), throwsA(RemoteFileFailure.credentials));
        expect(await File(share.destination!).parent.exists(), isFalse);
        expect(await books.listPublications(), isEmpty);
        await sources.save(
          endpoint,
          RemoteFileLogin('reader', 'corrected'),
          source.name,
          previous: source,
        );
        share.failure = null;
        expect(await local(await get()).readAsBytes(), share.payload);
      },
    );
    test(
      'database rejection cleans only the new file and permits retry',
      () async {
        final first = await get();
        final next = RemoteFileEntry(['next.txt'], size: 3);
        share.payload = [4, 5, 6];
        await db.customStatement('''
        CREATE TEMP TRIGGER reject_import BEFORE INSERT ON stored_publications
        BEGIN SELECT RAISE(ABORT, 'reject_smb_import'); END
      ''');
        await expectLater(
          get(next),
          throwsA(
            predicate<Object>(
              (e) => e.toString().contains('reject_smb_import'),
            ),
          ),
        );
        expect((await books.listPublications()).single.id, first.id);
        expect(await local(first).readAsBytes(), [1, 2, 3]);
        expect(await dir.list().toList(), hasLength(1));
        expect(await File(share.destination!).parent.exists(), isFalse);
        await db.customStatement('DROP TRIGGER reject_import');
        expect(await local(await get(next)).readAsBytes(), share.payload);
        expect(await books.listPublications(), hasLength(2));
      },
    );
    test('invalid comic cannot publish a file or metadata', () async {
      await expectLater(
        get(RemoteFileEntry(['bad.cbz'], size: 3)),
        throwsFormatException,
      );
      expect(await dir.list().isEmpty, isTrue);
      expect(await books.listPublications(), isEmpty);
    });
    test('insufficient staging space stops before any request', () async {
      await expectLater(
        get(RemoteFileEntry(['too-big.txt'], size: 51)),
        throwsA(RemoteFileFailure.space),
      );
      expect(share.reads, 0);
    });
    test(
      'removed credentials invalidate a late transfer before publication',
      () async {
        share.afterWrite = () => sources.remove(source);
        await expectLater(get(), throwsA(RemoteFileFailure.credentials));
        expect(await books.listPublications(), isEmpty);
      },
    );
  });
}
