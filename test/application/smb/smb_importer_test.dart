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
import 'package:fbooks/application/smb/smb_source.dart';
import 'package:fbooks/application/smb/smb_importer.dart';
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
  final login = SmbLogin('reader', 'private');
  final item = SmbEntry(['书', 'A.txt'], size: 3);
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
      expect(() => SmbEntry([bad]), throwsFormatException);
    }
    for (final bad in [
      'smb://u:p@nas/books',
      'smb://nas/a%2Fb',
      'smb://nas/books?token=bad',
      'http://nas/books',
    ]) {
      expect(() => checkedSmbEndpoint(Uri.parse(bad)), throwsFormatException);
    }
    expect(supportedSmbFile('chapter.html'), isFalse);
    expect(supportedSmbFile('book.fb2.zip'), isTrue);
    expect(supportedSmbFile('book.cbr'), isFalse);
  });
  test('stored account bound to endpoint and mode, credentials roll back with source', () async {
    final repo = FakeLibrarySourceRepository();
    final tokens = MemoryMansouTokens();
    final sources = SmbSources(repo, tokens, FixtureShare());
    final s = await sources.save(endpoint, login, 'Home');
    expect(s.endpoint!.userInfo, isEmpty);
    expect(s.id, isNot(contains('reader')));
    final stale = LibrarySource(
      id: s.id,
      kind: s.kind,
      name: s.name,
      endpoint: endpoint.replace(scheme: 'smb+signed'),
    );
    await expectLater(sources.login(stale), throwsA(SmbFailure.credentials));
    repo.failSave = true;
    await expectLater(
      sources.save(
        endpoint,
        SmbLogin('reader', 'changed'),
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
  test(
    'backup keeps only a canonical endpoint and rejects injected credentials',
    () async {
      final db = LocalDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final manager = SmbSources(
        DriftLibrarySourceRepository(db),
        MemoryMansouTokens(),
        FixtureShare(),
      );
      await manager.save(endpoint, login, 'NAS');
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
          'smb://user:password@nas/books';
      expect(
        () => validateBackupTables(manifest, definitions, db.schemaVersion),
        throwsFormatException,
      );
    },
  );
  group('offline managed imports', () {
    late LocalDatabase db;
    late SmbImporter importer;
    late FixtureShare share;
    late LibrarySource source;
    late SmbSources sources;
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
      sources = SmbSources(
        FakeLibrarySourceRepository(),
        MemoryMansouTokens(),
        share,
      );
      source = await sources.save(endpoint, login, 'Example');
      token = MansouImportCancellation();
      const identity = FileSharedPublicationIdentity();
      importer = SmbImporter(
        validate: validateDownloadedOriginal,
        sources: sources,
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
        freeBytes: (_) async => 100,
      );
    });
    Future<Publication> get([SmbEntry? e]) => importer.acquire(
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
    test(
      'task retry reuses the task and rejects cancellation after commit begins',
      () async {
        final tasks = TransferTasks();
        addTearDown(tasks.close);
        final tracker = TrackedDownloads(
          tasks: tasks,
          smbImporter: () => importer,
          opdsImporter: () => throw UnimplementedError(),
          mansouImporter: () => throw UnimplementedError(),
          audioImporter: () => throw UnimplementedError(),
          urlImporter: () => throw UnimplementedError(),
        );
        share.failure = SmbFailure.unavailable;
        await expectLater(
          tracker.smb(source, item),
          throwsA(SmbFailure.unavailable),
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
      final other = SmbEntry(['B.txt'], size: 3);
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
        await expectLater(get(), throwsA(SmbFailure.changed));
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
        await expectLater(get(), throwsA(SmbFailure.changed));
        share.payload = [1, 2, 3];
        share.failure = SmbFailure.unavailable;
        await expectLater(get(), throwsA(SmbFailure.unavailable));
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
        share.failure = SmbFailure.credentials;
        await expectLater(get(), throwsA(SmbFailure.credentials));
        expect(await File(share.destination!).parent.exists(), isFalse);
        expect(await books.listPublications(), isEmpty);
        await sources.save(
          endpoint,
          SmbLogin('reader', 'corrected'),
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
        final next = SmbEntry(['next.txt'], size: 3);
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
        get(SmbEntry(['bad.cbz'], size: 3)),
        throwsFormatException,
      );
      expect(await dir.list().isEmpty, isTrue);
      expect(await books.listPublications(), isEmpty);
    });
    test('insufficient staging space stops before any request', () async {
      await expectLater(
        get(SmbEntry(['too-big.txt'], size: 51)),
        throwsA(SmbFailure.space),
      );
      expect(share.reads, 0);
    });
    test(
      'removed credentials invalidate a late transfer before publication',
      () async {
        share.afterWrite = () => sources.remove(source);
        await expectLater(get(), throwsA(SmbFailure.credentials));
        expect(await books.listPublications(), isEmpty);
      },
    );
  });
}
