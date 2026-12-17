import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/application/webdav/bookmark_sync.dart';
import 'package:fbooks/application/webdav/epub_progress_sync.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_bookmark_repository.dart';
import 'package:fbooks/data/persistence/epub_progress_store.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/webdav_bookmark_store.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/data/webdav/webdav_progress.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/reading_bookmark.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final target = ProgressTarget(
    'https://example.invalid/sync/',
    RemoteFileLogin('test', 'pass'),
  );
  late MansouImportCancellation cancel;
  late BookmarkSync sync;
  late DriftReadingBookmarkRepository repo;
  late FlowTextIndex index;
  String? body;
  int writes = 0;
  bool reject = false, lost = false;
  Future<void> Function()? duringPut;
  Future<void> add(String id, int start, String name) => repo.add(
    ReadingBookmark(
      id: '$id-$start-$name',
      publicationId: id,
      name: name,
      createdAt: DateTime.now(),
      locator: TextOffsetLocator(
        chapterIndex: 0,
        chapterId: index.chapterKey,
        offset: 0,
        textRange: index.range(start, start),
      ),
    ),
  );
  Future<BookmarkPreview> inspect(String id) =>
      sync.inspect(id, target, cancel);
  Future<void> merge(String id, BookmarkPreview plan) => sync.merge(
    id,
    target,
    cancel,
    plan,
    (p) => 'local ${(p as TextProgressPoint).start}',
  );
  setUp(() async {
    cancel = MansouImportCancellation();
    final tmp = await Directory.systemTemp.createTemp('marks-');
    addTearDown(() => tmp.delete(recursive: true));
    final file = await File('${tmp.path}/secret.txt')
        .writeAsString('private source text for positions');
    final db = LocalDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    repo = DriftReadingBookmarkRepository(db);
    final flow = LocalFlowReadingSessionFactory();
    for (final id in ['a', 'b']) {
      final book = Publication(
        id: id,
        title: 'private title',
        format: PublicationFormat.text,
        source: const LibrarySource(
          id: 'local',
          name: 'local',
          kind: LibrarySourceKind.local,
        ),
        assets: [
          PublicationAsset(
            id: 'asset-$id',
            publicationId: id,
            kind: PublicationAssetKind.localFile,
            location: file.uri,
          ),
        ],
      );
      await DriftPublicationRepository(db).save(book);
      final session = await flow.open(book);
      index = FlowTextIndex(await session.loadChapter(0));
      await session.close();
    }
    final store = EpubProgressStore(db, (_) => false);
    body = null;
    writes = 0;
    reject = false;
    lost = false;
    duringPut = null;
    final dav = WebdavProgress(
      MockClient((r) async {
        expect(
          r.url.path,
          matches(
            RegExp(r'^/sync/fbooks-bookmarks-txt-v1-[0-9a-f]{64}\.json$'),
          ),
        );
        expect(r.followRedirects, isFalse);
        final tag = '"v$writes"';
        if (r.method == 'GET') {
          return body == null
              ? http.Response('', 404)
              : http.Response(body!, 200, headers: {'etag': tag});
        }
        expect(r.method, 'PUT');
        expect(r.headers['If-None-Match'], body == null ? '*' : null);
        expect(r.headers['If-Match'], body == null ? null : tag);
        expect(r.body, isNot(contains('private')));
        expect(r.body, isNot(contains('secret')));
        final data = jsonDecode(r.body);
        expect(
          data.keys,
          unorderedEquals(['version', 'format', 'sha256', 'positions']),
        );
        for (final item in data['positions']) {
          expect(
            item.keys,
            unorderedEquals([
              'version',
              'format',
              'sha256',
              'chapter',
              'revision',
              'start',
            ]),
          );
        }
        if (reject) return http.Response('', 412);
        body = r.body;
        writes++;
        await duringPut?.call();
        if (lost) throw http.ClientException('lost');
        return http.Response('', 204);
      }),
    );
    sync = BookmarkSync(
      EpubProgressSync(store, dav, flow),
      WebdavBookmarkStore(db, store),
      dav,
    );
  });
  test(
    'merge by position preserves names and does not propagate deletion',
    () async {
      await add('a', 1, 'private A');
      await add('a', 1, 'private alias');
      await add('a', 3, 'private B');
      final first = await inspect('a');
      expect(first.upload, 2);
      expect(writes, 0);
      await merge('a', first);
      await add('b', 1, 'private C');
      await add('b', 5, 'private D');
      final both = await inspect('b');
      expect((both.upload, both.download), (1, 1));
      lost = true;
      await merge('b', both);
      expect(writes, 2);
      expect(
        (await repo.list('b')).map((b) => b.name),
        unorderedEquals(['private C', 'private D', 'local 3']),
      );
      await merge('a', await inspect('a'));
      expect((await repo.list('a')).length, 4);
      await repo.delete('b', 'b-5-private D');
      final restore = await inspect('b');
      expect((restore.upload, restore.download), (0, 1));
      await merge('b', restore);
      expect((await repo.list('b')).map((b) => b.name), contains('local 5'));
      expect(writes, 2);
      expect((await inspect('a')).download, 0);
    },
  );
  test(
    'stale plan and failed condition leave local bookmarks unchanged',
    () async {
      await add('a', 1, 'private');
      final first = await inspect('a');
      await add('a', 2, 'private');
      await expectLater(merge('a', first), throwsA(ProgressFailure.changed));
      expect(writes, 0);
      await merge('a', await inspect('a'));
      await add('b', 4, 'private');
      final both = await inspect('b');
      reject = true;
      await expectLater(merge('b', both), throwsA(ProgressFailure.changed));
      expect(await repo.list('b'), hasLength(1));
      reject = false;
      duringPut = () => add('b', 6, 'private');
      await expectLater(merge('b', both), throwsA(ProgressFailure.changed));
      expect(await repo.list('b'), hasLength(2));
      expect((await inspect('b')).download, 2);
    },
  );
  test(
    'invalid remote records never partially import or overwrite the set',
    () async {
      await add('a', 2, 'private');
      await merge('a', await inspect('a'));
      final valid = body!;
      for (final bad in [
        valid.replaceFirst('"start":2', '"start":999'),
        valid.replaceFirst('"start":2', '"start":2,"name":"unexpected"'),
        valid.replaceFirst('"version":1', '"version":2'),
        ' ' * 262145,
      ]) {
        body = bad;
        await expectLater(inspect('b'), throwsA(ProgressFailure.invalid));
      }
      expect(await repo.list('b'), isEmpty);
      expect(writes, 1);
    },
  );
  test('failed second insert rolls back all local additions', () async {
    await add('a', 1, 'private');
    await add('a', 3, 'private');
    await merge('a', await inspect('a'));
    final plan = await inspect('b');
    var count = 0;
    await expectLater(
      sync.merge('b', target, cancel, plan, (_) => ++count == 1 ? 'first' : ''),
      throwsArgumentError,
    );
    expect(await repo.list('b'), isEmpty);
    await merge('b', plan);
    expect(await repo.list('b'), hasLength(2));
  });

  test(
    'upload alone detects a concurrent addition without resending',
    () async {
      await add('a', 2, 'private');
      duringPut = () => add('a', 4, 'private new');
      await expectLater(
        merge('a', await inspect('a')),
        throwsA(ProgressFailure.changed),
      );
      expect(writes, 1);
      expect((await inspect('a')).upload, 1);
    },
  );
}
