import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/application/webdav/epub_progress_sync.dart';
import 'package:fbooks/data/persistence/drift_library_source_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:fbooks/data/persistence/epub_progress_store.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_reading_migration.dart';
import 'package:fbooks/data/reader/converting_flow_reading_session.dart';
import 'package:fbooks/data/reader/local_epub_flow_conversion.dart';
import 'package:fbooks/data/reader/local_flow_conversion_artifacts.dart';
import 'package:fbooks/data/webdav/webdav_progress.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fbooks/application/webdav/progress_profile.dart';

import '../../support/mansou_fakes.dart';
import '../../support/layout_fixture.dart';
import '../../support/peer_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final target = ProgressTarget(
    'https://example.invalid/sync',
    RemoteFileLogin('reader', 'private'),
  );
  late FlowReadingSessionFactory sessions;
  late LocalDatabase a, b;
  late FlowTextIndex index;
  late File file;
  late MansouImportCancellation cancel;
  late WebdavProgress remote;
  late int writes;
  late String? body;
  late String tag;
  late bool lost, race, reading, rejectWrite;
  Future<void> Function()? afterPut;
  Future<void> Function()? duringGet;
  Exception? putError;
  final methods = <String>[];

  String id(LocalDatabase db) => db == a ? 'a' : 'b';
  EpubProgressSync service(LocalDatabase db) =>
      EpubProgressSync(EpubProgressStore(db, (_) => reading), remote, sessions);
  Future<ProgressPreview> inspect(LocalDatabase db) =>
      service(db).inspect(id(db), target, cancel);
  Future<void> apply(
    LocalDatabase db,
    ProgressPreview preview, [
    ProgressAction? choice,
  ]) =>
      service(db)
          .apply(id(db), target, cancel, preview, choice ?? preview.action);
  Future<void> save(LocalDatabase db, int start) =>
      DriftReadingProgressRepository(db).save(
        ReadingProgress(
          publicationId: id(db),
          locator: TextOffsetLocator(
            chapterIndex: 0,
            chapterId: index.chapterKey,
            offset: 0,
            textRange: index.range(start, start),
          ),
          updatedAt: DateTime.now(),
        ),
      );
  Future<int?> position(LocalDatabase db) async =>
      ((await DriftReadingProgressRepository(db).load(id(db)))?.locator
              as TextOffsetLocator?)
          ?.textRange
          ?.start;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    cancel = MansouImportCancellation();
    writes = 0;
    body = null;
    tag = '"v0"';
    lost = race = reading = rejectWrite = false;
    afterPut = null;
    duringGet = null;
    putError = null;
    methods.clear();
    remote = WebdavProgress(
      MockClient((r) async {
        methods.add(r.method);
        expect(
          r.url.toString(),
          matches(
            RegExp(
              r'^https://example\.invalid/sync/fbooks-epub-v1-[0-9a-f]{64}\.json$',
            ),
          ),
        );
        expect(r.followRedirects, isFalse);
        expect(
          r.headers['authorization'],
          'Basic ${base64Encode(utf8.encode("reader:private"))}',
        );
        if (r.method == 'GET') {
          await duringGet?.call();
          return body == null
              ? http.Response('', 404)
              : http.Response(body!, 200, headers: {'etag': tag});
        }
        expect(r.method, 'PUT');
        expect(r.headers['If-None-Match'], body == null ? '*' : null);
        expect(r.headers['If-Match'], body == null ? null : tag);
        expect(
          jsonDecode(r.body).keys,
          unorderedEquals([
            'version',
            'format',
            'sha256',
            'chapter',
            'revision',
            'start',
          ]),
        );
        if (race) return http.Response('', 412);
        if (putError case final error?) throw error;
        if (rejectWrite) return http.Response('', 500);
        tag = '"v${++writes}"';
        body = r.body;
        await afterPut?.call();
        if (lost) throw http.ClientException('lost');
        return http.Response('', 204);
      }),
    );
    final directory = await Directory.systemTemp.createTemp(
      'fbooks-epub-sync-',
    );
    addTearDown(() => directory.delete(recursive: true));
    sessions = ConvertingFlowReadingSessionFactory(
      legacy: LocalFlowReadingSessionFactory(),
      converter: () async => LocalEpubFlowConversion(
        LocalFlowConversionArtifacts(Directory('${directory.path}/cache')),
      ),
      loadRecords: (_) async => const FlowReadingCompatibilityRecords(),
    );
    file = await File('${directory.path}/private.epub')
        .writeAsBytes(epubLayoutFixture());
    a = LocalDatabase.forTesting(NativeDatabase.memory());
    b = PeerDatabase.memory();
    for (final db in [a, b]) {
      addTearDown(db.close);
      final book = Publication(
        id: id(db),
        title: 'Private',
        format: PublicationFormat.epub,
        source: const LibrarySource(
          id: 'local',
          kind: LibrarySourceKind.local,
          name: 'Local',
        ),
        assets: [
          PublicationAsset(
            id: 'file',
            publicationId: id(db),
            kind: PublicationAssetKind.localFile,
            location: file.uri,
          ),
        ],
      );
      await DriftPublicationRepository(db).save(book);
      if (db == a) {
        final session = await sessions.open(book);
        index = FlowTextIndex(await session.loadChapter(0));
        await session.close();
      }
    }
    await save(a, 2);
  });

  test(
    'automatic authorization stays with one book and saved connection',
    () async {
      final storage = MemoryMansouTokens();
      final profile = ProgressProfile(storage);
      await profile.save(target);
      expect(await profile.attach('a', cancel), isNull);
      profile.detach(cancel);
      await profile.setAutomatic('a', target, true);
      final other = MansouImportCancellation();
      expect(await profile.attach('b', other), isNull);
      expect((await profile.attach('a', cancel))!.root, target.root);
      await profile.setAutomatic('a', target, false);
      expect(cancel.isCancelled, isTrue);
      expect(other.isCancelled, isFalse);
      await profile.setAutomatic('a', target, true);
      final active = MansouImportCancellation();
      await profile.attach('a', active);
      await profile.save(
        ProgressTarget('https://example.invalid/new', target.login),
      );
      expect(active.isCancelled, isTrue);
      expect((await profile.read())!.automatic, isEmpty);
      await expectLater(
        profile.setAutomatic('a', target, true),
        throwsA(ProgressFailure.changed),
      );
      await profile.forget();
      expect(await profile.load(), isNull);
    },
  );

  test(
    'open pulls only, close pushes only, and new books wait for first save',
    () async {
      final sync = service(b);
      final empty = await sync.openReader('b', target, cancel);
      expect(methods, ['GET']);
      await save(b, 4);
      await sync.closeReader('b', target, cancel, empty.key);
      expect(methods, ['GET', 'GET', 'PUT', 'GET']);
      await apply(a, await inspect(a), ProgressAction.upload);
      final pulled = await sync.openReader('b', target, cancel);
      expect(await position(b), 2);
      expect(writes, 2);
      await save(b, 8);
      final pending = await sync.openReader('b', target, cancel);
      expect(pending.action, ProgressAction.upload);
      expect(writes, 2);
      await sync.closeReader('b', target, cancel, pulled.key);
      expect(writes, 3);
      expect((decodeProgressPoint(body!) as TextProgressPoint).start, 8);
    },
  );

  test(
    'remote edits during reading are not pulled on exit or overwritten',
    () async {
      final sync = service(a);
      final opened = await sync.openReader('a', target, cancel);
      await sync.closeReader('a', target, cancel, opened.key);
      await save(b, 7);
      await apply(b, await inspect(b), ProgressAction.upload);
      final remoteOnly = await sync.closeReader(
        'a',
        target,
        cancel,
        opened.key,
      );
      expect(remoteOnly.action, ProgressAction.download);
      expect(await position(a), 2);
      await save(a, 4);
      final conflict = await sync.closeReader('a', target, cancel, opened.key);
      expect(conflict.action, ProgressAction.conflict);
      final again = await sync.openReader('a', target, cancel);
      expect(again.action, ProgressAction.conflict);
      expect(writes, 2);
      expect(await position(a), 4);
      await sync.apply('a', target, cancel, again, ProgressAction.download);
      expect(await position(a), 7);
    },
  );

  test(
    'changed original or revoked authorization blocks automatic upload',
    () async {
      final sync = service(a);
      final opened = await sync.openReader('a', target, cancel);
      duringGet = () async {
        cancel.isCancelled = true;
      };
      await expectLater(
        sync.closeReader('a', target, cancel, opened.key),
        throwsA(isA<MansouImportCancelled>()),
      );
      await file.writeAsBytes(
        epubLayoutFixture(head: '<title>Changed</title>'),
      );
      await expectLater(
        sync.closeReader('a', target, MansouImportCancellation(), opened.key),
        throwsA(ProgressFailure.changed),
      );
      expect(methods, ['GET', 'GET']);
    },
  );

  test(
    'unverified file replacement cannot publish under a new digest',
    () async {
      final before = await inspect(a);
      await file.writeAsBytes(
        epubLayoutFixture(head: '<title>Updated</title>'),
      );
      await expectLater(apply(a, before), throwsA(ProgressFailure.changed));
      await a
          .into(a.storedPublicationVersions)
          .insert(
            StoredPublicationVersionsCompanion.insert(
              id: 'v',
              publicationId: 'a',
              format: 'epub',
              sourceSha256: before.local!.digest,
              fileName: 'private.epub',
              byteLength: await file.length(),
              createdAt: DateTime.now(),
            ),
          );
      await a
          .into(a.storedPublicationVersionHeads)
          .insert(
            StoredPublicationVersionHeadsCompanion.insert(
              publicationId: 'a',
              versionId: 'v',
              generation: 1,
            ),
          );
      await expectLater(inspect(a), throwsA(ProgressFailure.changed));
      expect(writes, 0);
    },
  );

  test(
    'separate directory and reader guard run before network access',
    () async {
      expect(
        () => ProgressTarget('https://example.invalid/', target.login),
        throwsA(ProgressFailure.directory),
      );
      expect(
        () => ProgressTarget('http://example.invalid/sync', target.login),
        throwsFormatException,
      );
      reading = true;
      await expectLater(inspect(a), throwsA(ProgressFailure.busy));
      reading = false;
      await DriftLibrarySourceRepository(a).save(
        LibrarySource(
          id: 'dav',
          kind: LibrarySourceKind.webdav,
          name: 'Books',
          endpoint: Uri.parse('https://example.invalid/sync/books/'),
        ),
      );
      await expectLater(inspect(a), throwsA(ProgressFailure.directory));
      expect(writes, 0);
    },
  );

  test(
    'TLS setup failure stops upload, lost connection only reads back',
    () async {
      final preview = await inspect(a);
      methods.clear();
      putError = const HandshakeException();
      await expectLater(
        apply(a, preview),
        throwsA(ProgressFailure.secureConnection),
      );
      expect(methods, ['GET', 'PUT']);
      methods.clear();
      putError = const SocketException('offline');
      await expectLater(apply(a, preview), throwsA(ProgressFailure.network));
      expect(methods, ['GET', 'PUT', 'GET']);
      expect((await inspect(a)).base, isNull);
      expect(await position(a), 2);
    },
  );

  test(
    'failed PUT with unchanged readback preserves baseline and allows retry',
    () async {
      rejectWrite = true;
      await expectLater(
        apply(a, await inspect(a)),
        throwsA(ProgressFailure.unavailable),
      );
      expect((await inspect(a)).base, isNull);
      rejectWrite = false;
      await apply(a, await inspect(a));
      await save(a, 5);
      rejectWrite = true;
      await expectLater(
        apply(a, await inspect(a)),
        throwsA(ProgressFailure.unavailable),
      );
      final pending = await inspect(a);
      expect((pending.base! as TextProgressPoint).start, 2);
      expect((pending.local! as TextProgressPoint).start, 5);
      expect(pending.action, ProgressAction.upload);
      expect(writes, 1);
    },
  );

  for (final choice in [ProgressAction.upload, ProgressAction.download]) {
    test(
      'two libraries offline, restore baseline and resolve with $choice',
      () async {
        await apply(a, await inspect(a));
        final first = await inspect(b);
        expect(first.action, ProgressAction.download);
        await apply(b, first);
        expect(await position(b), 2);
        final prefs = await SharedPreferences.getInstance();
        final persisted = {
          for (final key in prefs.getKeys()) key: prefs.getString(key)!,
        };
        expect(persisted.length, 2);
        expect(jsonEncode(persisted), isNot(contains('private')));
        SharedPreferences.setMockInitialValues(persisted);
        await save(a, 9);
        await save(b, 1);
        final changed = await inspect(a);
        expect(changed.action, ProgressAction.upload);
        await apply(a, changed);
        final conflict = await inspect(b);
        expect(conflict.action, ProgressAction.conflict);
        expect((conflict.local! as TextProgressPoint).start, 1);
        expect((conflict.remote!.point as TextProgressPoint).start, 9);
        await apply(b, conflict, choice);
        final expected = choice == ProgressAction.upload ? 1 : 9;
        expect(await position(b), expected);
        expect(
          (decodeProgressPoint(body!) as TextProgressPoint).start,
          expected,
        );
        expect((await inspect(b)).action, ProgressAction.equal);
      },
    );
  }

  Future<ProgressPreview> recover() =>
      service(a).inspect(id(a), target, cancel, recover: true);

  test(
    'recovery without a local position waits for explicit download',
    () async {
      await apply(a, await inspect(a));
      final first = await inspect(b);
      final prefs = await SharedPreferences.getInstance();
      final key = 'epub.sync.v1.${first.key}';
      await prefs.setString(key, '{');
      final preview = await service(b)
          .inspect(id(b), target, cancel, recover: true);
      expect(preview.action, ProgressAction.download);
      await expectLater(
        apply(b, preview, ProgressAction.upload),
        throwsA(ProgressFailure.changed),
      );
      expect(await position(b), isNull);
      expect(prefs.getString(key), '{');
      await apply(b, preview, ProgressAction.download);
      expect(await position(b), 2);
      expect(((await inspect(b)).base! as TextProgressPoint).start, 2);
      expect(writes, 1);
    },
  );

  test(
    'recovery stops if the record is repaired or cancelled during GET',
    () async {
      final initial = await inspect(a);
      await apply(a, initial);
      final prefs = await SharedPreferences.getInstance();
      final key = 'epub.sync.v1.${initial.key}';
      final saved = prefs.getString(key)!;
      await prefs.setString(key, '{');
      duringGet = () async {
        await prefs.setString(key, saved);
      };
      await expectLater(recover(), throwsA(ProgressFailure.changed));
      await prefs.setString(key, '{');
      duringGet = () async {
        cancel.isCancelled = true;
      };
      await expectLater(recover(), throwsA(isA<MansouImportCancelled>()));
      expect(prefs.getString(key), '{');
      expect(writes, 1);
      expect(await position(a), 2);
    },
  );

  for (final choice in [ProgressAction.upload, ProgressAction.download]) {
    test(
      'recovery requires an explicit choice and revalidates $choice',
      () async {
        final first = await inspect(a);
        await apply(a, first);
        await save(a, 7);
        final prefs = await SharedPreferences.getInstance();
        final key = 'epub.sync.v1.${first.key}';
        final saved = prefs.getString(key)!;
        await prefs.setString(key, '{');
        await expectLater(inspect(a), throwsA(ProgressFailure.corruptBaseline));
        final preview = await recover();
        expect(preview.action, ProgressAction.conflict);
        expect(prefs.getString(key), '{');
        expect(await position(a), 7);
        expect(writes, 1);
        await prefs.setString(key, saved);
        await expectLater(
          apply(a, preview, choice),
          throwsA(ProgressFailure.changed),
        );
        expect(writes, 1);
        expect(await position(a), 7);
        await prefs.setString(key, '{');
        final retry = await recover();
        tag = '"new"';
        await expectLater(
          apply(a, retry, choice),
          throwsA(ProgressFailure.changed),
        );
        expect(prefs.getString(key), '{');
        await apply(a, await recover(), choice);
        final expected = choice == ProgressAction.upload ? 7 : 2;
        expect(await position(a), expected);
        expect(
          (decodeProgressPoint(body!) as TextProgressPoint).start,
          expected,
        );
        expect(((await inspect(a)).base! as TextProgressPoint).start, expected);
        expect(writes, choice == ProgressAction.upload ? 2 : 1);
      },
    );
  }

  test(
    'recovery never creates a missing file or overwrites a newer schema',
    () async {
      final first = await inspect(a);
      final prefs = await SharedPreferences.getInstance();
      final key = 'epub.sync.v1.${first.key}';
      await expectLater(recover(), throwsA(ProgressFailure.changed));
      await prefs.setString(key, '{"version":2}');
      await expectLater(recover(), throwsA(ProgressFailure.invalid));
      await prefs.setString(key, '{');
      await expectLater(recover(), throwsA(ProgressFailure.missing));
      body = encodeProgressPoint(first.local!)
          .replaceFirst(index.revision, 'old');
      await expectLater(recover(), throwsA(ProgressFailure.invalid));
      expect(prefs.getString(key), '{');
      expect(writes, 0);
      expect(await position(a), 2);
    },
  );

  test(
    'first mismatch, stale local and remote choices cannot overwrite',
    () async {
      await apply(a, await inspect(a));
      await save(b, 4);
      final first = await inspect(b);
      expect(first.action, ProgressAction.conflict);
      await save(b, 5);
      await expectLater(
        apply(b, first, ProgressAction.download),
        throwsA(ProgressFailure.changed),
      );
      final second = await inspect(b);
      tag = '"changed"';
      await expectLater(
        apply(b, second, ProgressAction.upload),
        throwsA(ProgressFailure.changed),
      );
      expect(await position(b), 5);
      expect(writes, 1);
    },
  );

  test(
    'lost PUT response reads back once and newer local edits remain pending',
    () async {
      lost = true;
      await apply(a, await inspect(a));
      expect(writes, 1);
      await save(a, 4);
      afterPut = () => save(a, 7);
      await expectLater(
        apply(a, await inspect(a)),
        throwsA(ProgressFailure.changed),
      );
      final pending = await inspect(a);
      expect((pending.base! as TextProgressPoint).start, 4);
      expect(pending.action, ProgressAction.upload);
      expect((pending.local! as TextProgressPoint).start, 7);
      expect(writes, 2);
    },
  );

  test(
    'failed precondition and unconfirmed PUT keep the last acknowledged base',
    () async {
      race = true;
      await expectLater(
        apply(a, await inspect(a)),
        throwsA(ProgressFailure.changed),
      );
      race = false;
      await apply(a, await inspect(a));
      await save(a, 4);
      race = true;
      await expectLater(
        apply(a, await inspect(a)),
        throwsA(ProgressFailure.changed),
      );
      race = false;
      afterPut = () async {
        body = jsonEncode({...jsonDecode(body!) as Map, 'start': 6});
      };
      await expectLater(
        apply(a, await inspect(a)),
        throwsA(ProgressFailure.changed),
      );
      final current = await inspect(a);
      expect((current.base! as TextProgressPoint).start, 2);
      expect(current.action, ProgressAction.conflict);
    },
  );

  test(
    'deleted, malformed or incompatible remote data never overwrites local',
    () async {
      await apply(a, await inspect(a));
      final saved = body!;
      tag = 'W/"v1"';
      await expectLater(inspect(a), throwsA(ProgressFailure.invalid));
      tag = '"v2"';
      for (final patch in [
        {'version': 2},
        {'sha256': 'b' * 64},
        {'revision': 'old'},
        {'start': 9999},
        {'chapter': -1},
      ]) {
        body = jsonEncode({...jsonDecode(saved) as Map, ...patch});
        await expectLater(inspect(a), throwsA(ProgressFailure.invalid));
      }
      body = 'x' * 4097;
      await expectLater(inspect(a), throwsA(ProgressFailure.invalid));
      body = null;
      await expectLater(inspect(a), throwsA(ProgressFailure.missing));
      expect(await position(a), 2);
      expect(writes, 1);
    },
  );

  test('progress changed during local commit is preserved and cancellation prevents upload', () async {
    final store = EpubProgressStore(a, (_) => false);
    final state = await store.load('a', target.root);
    await save(a, 8);
    final session = await sessions.open(state.book);
    final source = (session as FlowAnnotationEvidenceReadingSession)
        .annotationSourceIdentity!;
    await session.close();
    await expectLater(
      store.save(state, target.root, source, state.progress!),
      throwsA(ProgressFailure.changed),
    );
    expect(await position(a), 8);
    final preview = await inspect(a);
    cancel.isCancelled = true;
    await expectLater(apply(a, preview), throwsA(isA<MansouImportCancelled>()));
    expect(writes, 0);
  });
}
