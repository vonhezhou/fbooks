import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/reader/annotation_resolver.dart';
import 'package:fbooks/application/reader/flow_annotation_evidence_reader.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/persistence/annotation_anchor_proof_codec.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/application/webdav/highlight_sync.dart';
import 'package:fbooks/application/webdav/epub_progress_sync.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_annotation_repository.dart';
import 'package:fbooks/data/persistence/epub_progress_store.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/webdav_highlight_store.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/data/webdav/webdav_progress.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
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
  late HighlightSync sync;
  late DriftReadingAnnotationRepository repo;
  late FlowTextIndex index;
  String? body;
  int writes = 0;
  bool reject = false, lost = false;
  Future<void> Function()? duringPut;
  const codec = JsonAnnotationAnchorProofCodec();
  final readers = <String, AnnotationResolver>{};
  Future<void> add(
    String id,
    int start,
    AnnotationColor color, {
    String note = 'private note',
    bool legacy = false,
    bool stale = false,
  }) async {
    final locator = TextOffsetLocator(
      chapterIndex: 0,
      chapterId: index.chapterKey,
      offset: 0,
      textRange: index.range(start, start + 3),
    );
    final proof = (await readers[id]!.capture(
      publicationId: id,
      locator: locator,
    ))!;
    final now = DateTime.now();
    await repo.save(
      ReadingAnnotation(
        id: 'private-$id-$start-$note',
        publicationId: id,
        locator: locator,
        quote: stale ? 'wrong' : proof.quote,
        anchorProof: legacy ? null : proof.anchorProof,
        note: note,
        color: color,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<HighlightPreview> inspect(String id) =>
      sync.inspect(id, target, cancel);
  Future<void> merge(
    String id,
    HighlightPreview plan, [
    HighlightChoice? choice,
  ]) => sync.merge(id, target, cancel, plan, choice: choice);
  setUp(() async {
    cancel = MansouImportCancellation();
    final tmp = await Directory.systemTemp.createTemp('highlights-');
    addTearDown(() => tmp.delete(recursive: true));
    final file = await File('${tmp.path}/secret.txt')
        .writeAsString('private source text for positions');
    final db = LocalDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    repo = DriftReadingAnnotationRepository(db);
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
      addTearDown(session.close);
      readers[id] = AnnotationResolver(
        reader: FlowAnnotationEvidenceReader(session),
        codec: codec,
      );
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
            RegExp(r'^/sync/fbooks-highlights-txt-v1-[0-9a-f]{64}\.json$'),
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
          unorderedEquals(['version', 'format', 'sha256', 'highlights']),
        );
        for (final item in data['highlights']) {
          expect(item.keys, unorderedEquals(['color', 'ranges']));
          expect(item['ranges'].single, [
            0,
            index.revision,
            isA<int>(),
            isA<int>(),
          ]);
        }
        if (reject) return http.Response('', 412);
        body = r.body;
        writes++;
        await duringPut?.call();
        if (lost) throw http.ClientException('lost');
        return http.Response('', 204);
      }),
    );
    sync = HighlightSync(
      EpubProgressSync(store, dav, flow),
      WebdavHighlightStore(db, store),
      dav,
      codec,
    );
  });
  const blue = AnnotationColor.blue, pink = AnnotationColor.pink;
  test('union only shares ranges and colors and restores deleted highlights without notes', () async {
    await add('a', 0, blue);
    await add('a', 0, blue, note: 'private alias');
    final first = await inspect('a');
    expect(first.upload, 1);
    expect(writes, 0);
    await merge('a', first);
    await add('b', 5, pink);
    final both = await inspect('b');
    expect((both.upload, both.download), (1, 1));
    expect(await repo.list('b'), hasLength(1));
    lost = true;
    await merge('b', both);
    final row = (await repo.list('b')).singleWhere((r) => r.color == blue);
    expect((row.quote, row.note), ('pri', ''));
    expect((await readers['b']!.resolve(row)).isValid, isTrue);
    await merge('a', await inspect('a'));
    expect(await repo.list('a'), hasLength(3));
    await repo.delete('b', 'private-b-5-private note');
    await merge('b', await inspect('b'));
    expect((await repo.list('b')).every((r) => r.note.isEmpty), isTrue);
    expect(writes, 2);
  });
  for (final choice in HighlightChoice.values) {
    test(
      'color conflict requires explicit $choice and preserves notes',
      () async {
        await add('a', 0, blue);
        await merge('a', await inspect('a'));
        await add('b', 0, pink);
        final plan = await inspect('b');
        expect(plan.conflicts, 1);
        await expectLater(merge('b', plan), throwsA(ProgressFailure.changed));
        expect(writes, 1);
        await merge('b', plan, choice);
        final row = (await repo.list('b')).single;
        expect(row.note, 'private note');
        expect(row.color, choice == HighlightChoice.keepLocal ? pink : blue);
        expect((await inspect('b')).conflicts, 0);
      },
    );
  }
  test(
    'rejects invalid evidence and ambiguous local colors before upload',
    () async {
      await add('a', 0, blue, legacy: true);
      await expectLater(inspect('a'), throwsA(ProgressFailure.unsupported));
      await add('b', 0, pink, stale: true);
      await expectLater(inspect('b'), throwsA(ProgressFailure.unsupported));
      await repo.delete('b', 'private-b-0-private note');
      await add('b', 0, pink);
      await add('b', 0, blue, note: 'other');
      await expectLater(inspect('b'), throwsA(ProgressFailure.unsupported));
      expect(writes, 0);
    },
  );
  test(
    'rejects unknown fields, duplicate ranges, invalid bounds and revisions',
    () async {
      await add('a', 0, blue);
      await merge('a', await inspect('a'));
      final valid = body!;
      final item = jsonDecode(valid)['highlights'].single;
      for (final invalid in [
        valid.replaceFirst('"color"', '"note":"unexpected","color"'),
        valid.replaceFirst(',0,3]', ',0,999]'),
        valid.replaceFirst(index.revision, 'wrong'),
        valid.replaceFirst('"blue"', '"unknown"'),
        valid.replaceFirst(
          jsonEncode(item),
          '${jsonEncode(item)},${jsonEncode(item)}',
        ),
      ]) {
        body = invalid;
        await expectLater(inspect('b'), throwsA(ProgressFailure.invalid));
      }
      expect(await repo.list('b'), isEmpty);
      expect(writes, 1);
    },
  );
  test('rejected PUT or concurrent note change prevents local import and recoloring', () async {
    await add('a', 0, blue);
    await add('a', 4, blue);
    await merge('a', await inspect('a'));
    await add('b', 0, pink);
    await add('b', 7, pink);
    final plan = await inspect('b');
    reject = true;
    await expectLater(
      merge('b', plan, HighlightChoice.keepRemote),
      throwsA(ProgressFailure.changed),
    );
    reject = false;
    final row = (await repo.list('b'))
        .singleWhere((r) => r.id.startsWith('private-b-0'));
    duringPut = () => repo.save(
      row.edit(color: pink, note: 'updated', updatedAt: DateTime.now()),
    );
    await expectLater(
      merge('b', plan, HighlightChoice.keepRemote),
      throwsA(ProgressFailure.changed),
    );
    final rows = await repo.list('b');
    expect(rows, hasLength(2));
    expect(rows.singleWhere((r) => r.note == 'updated').color, pink);
  });
}
