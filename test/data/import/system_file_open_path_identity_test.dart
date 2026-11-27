import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:fbooks/application/library/local_publication_drop_importer.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/system_file_open.dart';
import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/data/import/desktop_publication_drop_importer.dart';
import 'package:fbooks/data/import/android_document_folder_picker.dart';
import 'package:fbooks/data/import/local_document_asset_writer.dart';
import 'package:fbooks/data/reader/local_document_bundle.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';

// 仅替换存储目录边界，实际写入字节；被测导入、去重及仓储均使用正式实现。
class _AssetStore implements ManagedAssetStore {
  _AssetStore(this.directory);
  final Directory directory;

  @override
  Future<Uri> save({
    required String assetId,
    required String fileName,
    required Stream<Uint8List> bytes,
  }) async {
    await directory.create(recursive: true);
    final target = File('${directory.path}/$assetId.txt');
    await target.writeAsBytes(await bytes.expand((chunk) => chunk).toList());
    return target.uri;
  }

  @override
  Future<void> delete(Uri location) => File.fromUri(location).delete();
}

class _NoFolderPicker implements LocalDocumentFolderPicker {
  @override
  Future<LocalPublicationCandidate?> pick({
    PublicationFormat? format,
    Uri? directory,
    Uri? entry,
  }) => throw StateError('Ordinary file must not require a resource folder');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late LocalDatabase database;
  late DriftPublicationRepository repository;
  late _AssetStore store;
  late DesktopPublicationDropImporter drop;
  late OpenSystemPublications open;
  setUp(() async {
    final created = await Directory.systemTemp.createTemp(
      'fbooks-path-identity-',
    );
    root = Directory(await created.resolveSymbolicLinks());
    database = LocalDatabase.forTesting(NativeDatabase.memory());
    repository = DriftPublicationRepository(database);
    store = _AssetStore(Directory('${root.path}/managed'));
    drop = DesktopPublicationDropImporter(
      LocalPublicationImporter(repository, store),
      _NoFolderPicker(),
    );
    open = OpenSystemPublications(drop, repository);
  });
  tearDown(() async {
    await database.close();
    await root.delete(recursive: true);
  });

  for (final aliasFirst in [false, true]) {
    test(
      'drop and system open share one identity when aliasFirst=$aliasFirst',
      () async {
        final original = await File('${root.path}/book.txt')
            .writeAsString('Original');
        final alias = await Link('${root.path}/alias').create(root.path);
        final aliased = File('${alias.path}/book.txt');
        final imported = (await drop.import([
          LocalPublicationDrop(
            location: aliasFirst ? aliased.uri : original.uri,
          ),
        ]))!.imported.single;
        final reopened = (await open.open(
          SystemFileOpenRequest(
            id: 'system-open',
            locations: [aliasFirst ? original.uri : aliased.uri],
          ),
        ))!;
        expect(reopened.publication?.id, imported.id);
        expect(reopened.summary.imported, isEmpty);
        expect(reopened.summary.duplicates, hasLength(1));
        expect(await repository.listPublications(), hasLength(1));
        final files = await store.directory
            .list()
            .where((item) => item is File)
            .toList();
        expect(files, hasLength(1));
        expect(await File(files.single.path).readAsString(), 'Original');
        expect(await original.readAsString(), 'Original');
      },
    );
  }

  test(
    'symlink keeps selected extension while storing the physical source',
    () async {
      final original = await File('${root.path}/payload.data')
          .writeAsString('Text');
      final selected = await Link('${root.path}/selected.txt')
          .create(original.path);
      final result = (await drop.import([
        LocalPublicationDrop(location: Uri.file(selected.path)),
      ]))!;
      expect(result.imported.single.format, PublicationFormat.text);
      expect(await repository.findByAssetLocation(original.uri), isNotNull);
      expect(await original.readAsString(), 'Text');
    },
  );

  test(
    'unavailable symlink leaves no copy and can recover once its target exists',
    () async {
      final original = File('${root.path}/missing.txt');
      final selected = await Link('${root.path}/selected.txt')
          .create(original.path);
      await expectLater(
        drop.import([LocalPublicationDrop(location: Uri.file(selected.path))]),
        throwsA(isA<FileSystemException>()),
      );
      expect(await repository.listPublications(), isEmpty);
      expect(await store.directory.exists(), isFalse);
      await original.writeAsString('Recovered');
      final result = (await drop.import([
        LocalPublicationDrop(location: Uri.file(selected.path)),
      ]))!;
      final reopened = (await open.open(
        SystemFileOpenRequest(id: 'recovered', locations: [original.uri]),
      ))!;
      expect(reopened.publication?.id, result.imported.single.id);
      expect(await repository.listPublications(), hasLength(1));
      expect(await original.readAsString(), 'Recovered');
    },
  );

  for (final extension in ['md', 'html']) {
    for (final initiallyMatches in [true, false]) {
      test(
        'shared $extension snapshot identity with initialMatch=$initiallyMatches',
        () async {
          final format = extension == 'md'
              ? PublicationFormat.markdown
              : PublicationFormat.html;
          final source = extension == 'md'
              ? '# Authorized SAF entry\n\nSnapshot body.'
              : '<h1>Authorized SAF entry</h1><p>Snapshot body.</p>';
          final queued = await File('${root.path}/queued.$extension')
              .writeAsString(source);
          final selection = await Directory('${root.path}/saf').create();
          var selectedSource = initiallyMatches ? source : 'Different document';
          var releases = 0;
          const channel = MethodChannel('fbooks/document_folder');
          final messenger =
              TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
          messenger.setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'pick') {
              return {
                'token': 'lease',
                'entry': 'docs/entry.$extension',
                'source': 'content://documents/entry.$extension',
              };
            }
            if (call.method == 'release') {
              releases++;
              return null;
            }
            expect(call.method, 'read');
            final name = (call.arguments as Map)['path'];
            return name == 'docs/entry.$extension'
                ? Uint8List.fromList(utf8.encode(selectedSource))
                : null;
          });
          addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
          final sharedDrop = DesktopPublicationDropImporter(
            LocalPublicationImporter(
              repository,
              store,
              assetWriter: LocalDocumentAssetWriter(store),
            ),
            AndroidDocumentFolderPicker(temporary: () async => selection),
          );
          Future<LocalPublicationImportResult?> import() => sharedDrop.import([
            LocalPublicationDrop(location: queued.uri, fromShare: true),
          ]);
          if (!initiallyMatches) {
            await expectLater(import(), throwsFormatException);
            expect(await repository.listPublications(), isEmpty);
            expect(await store.directory.exists(), isFalse);
            expect(releases, 1);
            expect(await selection.list().toList(), isEmpty);
            selectedSource = source;
          }
          final result = (await import())!;
          expect(result.imported.single.format, format);
          expect(await repository.listPublications(), hasLength(1));
          final location = result.imported.single.assets
              .singleWhere((asset) => asset.location.scheme == 'file')
              .location;
          final book = await openLocalDocumentBundle(
            location.toFilePath(),
            isMarkdown: extension == 'md',
          );
          expect(
            (await book.chapter(0)).text,
            contains('Authorized SAF entry'),
          );
          final reopened = (await OpenSystemPublications(sharedDrop, repository)
              .open(
                SystemFileOpenRequest(
                  id: 'shared-again',
                  locations: [queued.uri],
                  persistent: true,
                ),
              ))!;
          expect(reopened.publication?.id, result.imported.single.id);
          expect(reopened.summary.imported, isEmpty);
          expect(reopened.summary.duplicates, hasLength(1));
          expect(await repository.listPublications(), hasLength(1));
          expect(await store.directory.list().toList(), hasLength(1));
          expect(await queued.readAsString(), source);
          expect(releases, initiallyMatches ? 2 : 3);
          expect(await selection.list().toList(), isEmpty);
        },
      );
    }
  }

  test('explicit content revisions remain distinct for the same original source', () async {
    final file = File('${root.path}/revision.txt');
    final importer = LocalPublicationImporter(repository, store);
    final books = <Publication>[];
    for (final text in ['Version one', 'Version two']) {
      await file.writeAsString(text);
      final result = await importer.importCandidates([
        LocalPublicationCandidate(
          fileName: 'revision.txt',
          location: file.uri,
          sourceLocation: Uri.parse('content://documents/revision'),
          contentIdentity: Uri.parse(
            'fbooks-shared://sha256/text/${sha256.convert(utf8.encode(text))}',
          ),
        ),
      ]);
      books.add(result.imported.single);
    }
    expect(books[0].id, isNot(books[1].id));
    expect(await repository.listPublications(), hasLength(2));
    final contents = await Future.wait(
      books.map(
        (book) => File.fromUri(
          book.assets
              .singleWhere((asset) => asset.location.scheme == 'file')
              .location,
        ).readAsString(),
      ),
    );
    expect(contents, ['Version one', 'Version two']);
  });
}
