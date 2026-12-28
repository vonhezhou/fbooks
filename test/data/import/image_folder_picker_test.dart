import 'package:fbooks/data/backup/local_library_backup.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fbooks/application/library/local_publication_repairer.dart';

import 'dart:io';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/data/import/image_folder_picker.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/reader/archive_comic_reader_session.dart';
import 'package:fbooks/domain/reading/comic_archive_file_name_encoding_repository.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;

import '../../support/peer_database.dart';

class Store implements ManagedAssetStore {
  Store(this.root);
  final Directory root;
  @override
  Future<Uri> save({
    required String assetId,
    required String fileName,
    required Stream<Uint8List> bytes,
  }) async {
    await root.create(recursive: true);
    final file = File('${root.path}/$assetId.cbz');
    final sink = file.openWrite();
    try {
      await sink.addStream(bytes);
    } finally {
      await sink.close();
    }
    return file.uri;
  }

  @override
  Future<void> delete(Uri uri) async {
    final file = File.fromUri(uri);
    if (await file.exists()) await file.delete();
  }
}

class Encoding implements ComicArchiveFileNameEncodingRepository {
  @override
  Future<String?> load(String id) async => null;
  @override
  Future<void> save(String id, String? value) async {}
  @override
  Future<void> delete(String id) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('fbooks/document_folder');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory root, folder, temp;
  late Uint8List png;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('fbooks-image-folder-test-');
    folder = await Directory('${root.path}/Pictures').create();
    temp = await Directory('${root.path}/temporary').create();
    png = image.encodePng(
      image.Image(width: 2, height: 2)..setPixelRgba(0, 0, 255, 0, 0, 255),
    );
    for (final name in [
      '1.png',
      'Chapter 1/10.png',
      'Chapter 1/2.png',
      '.hidden.png',
    ]) {
      final file = File('${folder.path}/$name');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(png);
    }
    await File('${folder.path}/notes.txt').writeAsString('Keep original');
  });
  tearDown(() async {
    messenger.setMockMethodCallHandler(channel, null);
    await root.delete(recursive: true);
  });
  ImageFolderPicker picker() => ImageFolderPicker(
    operatingSystem: 'linux',
    chooseDirectory: () async => folder.path,
    temporary: () async => temp,
  );
  test('snapshots supported images and relative paths, ignores symlinks and metadata, and content identity ignores file times', () async {
    final outside = await File('${root.path}/outside.png').writeAsBytes(png);
    await Link('${folder.path}/linked.png').create(outside.path);
    await Link('${folder.path}/loop').create(folder.path);
    final first = (await picker().pick())!;
    final archive = ZipDecoder().decodeBytes(
      await File.fromUri(first.location).readAsBytes(),
    );
    expect(archive.files.map((file) => file.name), [
      '1.png',
      'Chapter 1/2.png',
      'Chapter 1/10.png',
    ]);
    expect(first.fileName, 'Pictures.cbz');
    expect(first.contentIdentity, isNotNull);
    archive.clear();
    await File('${folder.path}/1.png').setLastModified(DateTime(2020));
    final second = (await picker().pick())!;
    expect(second.contentIdentity, first.contentIdentity);
    await first.access!.release();
    await second.access!.release();
    expect(await temp.list().toList(), isEmpty);
    expect(await outside.exists(), true);
    expect(
      await File('${folder.path}/notes.txt').readAsString(),
      'Keep original',
    );
  });
  test('ordinary CBZ pipeline preserves existing progress on repeated snapshots and reads after source removal', () async {
    final db = LocalDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final books = DriftPublicationRepository(db);
    final store = Store(Directory('${root.path}/managed'));
    final importer = LocalPublicationImporter(books, store);
    final first = (await importer.importCandidates([(await picker().pick())!]))
        .imported
        .single;
    final progress = DriftReadingProgressRepository(db);
    await progress.save(
      ReadingProgress(
        publicationId: first.id,
        locator: const ComicPageLocator(1),
        updatedAt: DateTime(2026),
      ),
    );
    final duplicate = await importer.importCandidates([
      (await picker().pick())!,
    ]);
    expect(duplicate.imported, isEmpty);
    expect(duplicate.duplicates, hasLength(1));
    expect((await books.listPublications()).single.id, first.id);
    expect(
      ((await progress.load(first.id))!.locator as ComicPageLocator).pageIndex,
      1,
    );
    expect(await temp.list().toList(), isEmpty);
    await folder.delete(recursive: true);
    final reader = await ArchiveComicReaderSessionFactory(Encoding())
        .open(first);
    expect(reader.document.pages.map((page) => page.name), [
      '1.png',
      'Chapter 1/2.png',
      'Chapter 1/10.png',
    ]);
    expect(await reader.readPage(1), png);
    await reader.close();
  });
  test('repair replaces image content identity instead of retaining a stale deduplication alias', () async {
    final db = LocalDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final books = DriftPublicationRepository(db);
    final store = Store(Directory('${root.path}/managed'));
    final importer = LocalPublicationImporter(books, store);
    final old = (await picker().pick())!;
    final oldIdentity = old.contentIdentity!;
    final first = (await importer.importCandidates([old])).imported.single;
    await File('${folder.path}/1.png').writeAsBytes(
      image.encodePng(
        image.Image(width: 3, height: 3)..setPixelRgba(0, 0, 0, 0, 255, 255),
      ),
    );
    final next = (await picker().pick())!;
    final nextIdentity = next.contentIdentity!;
    expect(nextIdentity, isNot(oldIdentity));
    await LocalPublicationRepairer(
      books,
      store,
      comicArchiveFileNameEncodingRepository: Encoding(),
    ).repair(publicationId: first.id, replacement: next);
    expect(await books.findByAssetLocation(oldIdentity), isNull);
    expect((await books.findByAssetLocation(nextIdentity))!.id, first.id);
    expect(await books.listPublications(), hasLength(1));
    expect(await temp.list().toList(), isEmpty);
  });

  test('snapshot and its stable progress survive a real backup after the original directory disappears', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final db = LocalDatabase.forTesting(NativeDatabase.memory());
    final restored = PeerDatabase.memory();
    addTearDown(db.close);
    addTearDown(restored.close);
    final books = DriftPublicationRepository(db);
    final store = Store(Directory('${root.path}/managed'));
    final imported = (await LocalPublicationImporter(
      books,
      store,
    ).importCandidates([(await picker().pick())!])).imported.single;
    await DriftReadingProgressRepository(db).save(
      ReadingProgress(
        publicationId: imported.id,
        locator: const ComicPageLocator(1),
        updatedAt: DateTime(2026),
      ),
    );
    final backup = LocalLibraryBackup(
      db,
      root: () async => store.root,
      temporary: () async => temp,
      preferences: () async => preferences,
    );
    final archive = await backup.create(includeBooks: true);
    await folder.delete(recursive: true);
    final restore = LocalLibraryBackup(
      restored,
      root: () async => Directory('${root.path}/restored'),
      temporary: () async => temp,
      preferences: () async => preferences,
    );
    final plan = await restore.inspect(archive);
    await restore.restore(plan.id);
    final book = (await DriftPublicationRepository(restored)
        .findById(imported.id))!;
    final reader = await ArchiveComicReaderSessionFactory(Encoding())
        .open(book);
    expect(reader.document.pages, hasLength(3));
    expect(await reader.readPage(1), png);
    expect(
      ((await DriftReadingProgressRepository(restored).load(imported.id))!
                  .locator
              as ComicPageLocator)
          .pageIndex,
      1,
    );
    await reader.close();
  });

  test('empty folder, cancellation and failed database import leave source intact and remove temporary output', () async {
    expect(
      await ImageFolderPicker(
        operatingSystem: 'linux',
        chooseDirectory: () async => null,
        temporary: () async => temp,
      ).pick(),
      isNull,
    );
    final empty = await Directory('${root.path}/empty').create();
    await expectLater(
      ImageFolderPicker(
        operatingSystem: 'linux',
        chooseDirectory: () async => empty.path,
        temporary: () async => temp,
      ).pick(),
      throwsFormatException,
    );
    expect(await temp.list().toList(), isEmpty);
    final db = LocalDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await db.customSelect('SELECT 1').get();
    await db.customStatement('PRAGMA query_only=ON');
    final store = Store(Directory('${root.path}/managed'));
    await expectLater(
      LocalPublicationImporter(
        DriftPublicationRepository(db),
        store,
      ).importCandidates([(await picker().pick())!]),
      throwsA(anything),
    );
    expect(await temp.list().toList(), isEmpty);
    expect(await store.root.list().toList(), isEmpty);
    expect(await File('${folder.path}/1.png').readAsBytes(), png);
  });
  test('Android uses an authorized tree and releases it for successful, failed and malformed listings', () async {
    var releases = 0, fail = false, bad = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      final args = call.arguments;
      switch (call.method) {
        case 'pick':
          expect((args as Map)['mode'], 'imageFolder');
          return {
            'token': 'tree',
            'directory': 'content://documents/tree/selected',
            'name': 'Android Images',
          };
        case 'list':
          return [
            {'name': bad ? '../escape.png' : '1.png', 'directory': false},
          ];
        case 'read':
          if (fail) throw PlatformException(code: 'unavailable');
          return png;
        case 'release':
          expect(args, 'tree');
          releases++;
          return null;
      }
      throw StateError('Unexpected method');
    });
    final android = ImageFolderPicker(
      operatingSystem: 'android',
      temporary: () async => temp,
    );
    final result = (await android.pick())!;
    expect(releases, 1);
    expect(result.fileName, 'Android Images.cbz');
    await result.access!.release();
    fail = true;
    await expectLater(android.pick(), throwsA(isA<PlatformException>()));
    expect(releases, 2);
    expect(await temp.list().toList(), isEmpty);
    fail = false;
    bad = true;
    await expectLater(android.pick(), throwsFormatException);
    expect(releases, 3);
  });
  test('iOS holds directory access until snapshot is complete and returns a self-owned CBZ', () async {
    var releases = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'release') {
        releases++;
        return null;
      }
      return {
        'token': 'scope',
        'directory': folder.uri.toString(),
        'name': 'iOS Images',
      };
    });
    final result = (await ImageFolderPicker(
      operatingSystem: 'ios',
      temporary: () async => temp,
    ).pick())!;
    expect(releases, 1);
    expect(result.fileName, 'iOS Images.cbz');
    expect(await File.fromUri(result.location).exists(), true);
    await result.access!.release();
    expect(await temp.list().toList(), isEmpty);
  });
}
