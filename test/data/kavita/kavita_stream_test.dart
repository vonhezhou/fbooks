import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:fbooks/application/kavita/kavita_client.dart';
import 'package:fbooks/application/kavita/kavita_credentials.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/reader/comic_reader_session.dart';
import 'package:fbooks/application/sources/catalog_library.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/data/kavita/http_kavita_client.dart';
import 'package:fbooks/data/kavita/kavita_comic_session.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_metadata_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/drift_library_source_repository.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_metadata.dart';
import 'package:fbooks/domain/reading/comic_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/audio_metadata_fixture.dart';
import '../../support/mansou_fakes.dart';

class _LocalFiles implements ComicReaderSessionFactory {
  int calls = 0;
  @override
  Future<ComicReaderSession> open(Publication publication) async {
    calls++;
    throw const FileSystemException('Missing local original');
  }
}

void main() {
  final source = LibrarySource(
    id: 'kavita-stream',
    kind: LibrarySourceKind.kavita,
    name: 'Server',
    endpoint: Uri.parse('https://example.com/prefix/'),
  );
  const key = 'fixture-secret-key';
  CatalogBook seed({bool online = false}) => CatalogBook(
    source: source,
    key: '1:4:5',
    sourceKey: '2',
    title: 'Volume',
    format: PublicationFormat.comicArchive,
    onlinePages: online,
  );
  late MemoryMansouTokens tokens;
  late MockClient transport;
  late HttpKavitaClient client;
  late List<http.Request> requests;
  late String template;
  late int imageStatus;
  late bool imageFailure;
  late bool htmlResponse;
  late bool multiFile;
  late int opdsStatus;
  late int count;
  Completer<void>? imageStarted;
  Completer<void>? imageRelease;
  setUp(() async {
    tokens = MemoryMansouTokens();
    await tokens.save(source.id, bindKavitaToken(source, key));
    requests = [];
    imageStatus = 200;
    imageFailure = false;
    htmlResponse = false;
    multiFile = false;
    opdsStatus = 200;
    count = 2;
    imageStarted = null;
    imageRelease = null;
    template =
        'https://example.com/prefix/api/opds/$key/image?libraryId=2&amp;seriesId=1&amp;volumeId=3&amp;chapterId=4&amp;pageNumber={pageNumber}';
    transport = MockClient((request) async {
      requests.add(request);
      expect(request.followRedirects, isFalse);
      expect(request.headers['x-api-key'], key);
      final uri = request.url;
      if (uri.path.endsWith('/Reader/image')) {
        expect(uri.queryParameters['apiKey'], key);
        expect(uri.queryParameters.keys.toSet(), {
          'apiKey',
          'chapterId',
          'page',
        });
        imageStarted?.complete();
        await imageRelease?.future;
        if (imageFailure) {
          throw http.ClientException('Secret URL ${request.url}');
        }
        return http.Response.bytes(
          htmlResponse
              ? utf8.encode('<html>login</html>')
              : audioCoverFixture(),
          imageStatus,
          headers: {
            'content-type': 'image/png',
            'location': 'https://elsewhere.invalid/$key',
          },
        );
      }
      if (uri.path.contains('/opds/')) {
        expect(uri.path, '/prefix/api/opds/$key/series/1/volume/3/chapter/4');
        return http.Response(
          '''<feed xmlns="http://www.w3.org/2005/Atom" xmlns:ps="http://vaemendis.net/opds-pse/ns"><entry><id>4</id><title>◑ Volume</title><link rel="http://vaemendis.net/opds-pse/stream" type="image/jpeg" href="$template" ps:count="$count" ps:lastRead="1"/></entry></feed>''',
          opdsStatus,
          headers: {'content-type': 'application/atom+xml; charset=utf-8'},
        );
      }
      if (uri.path.endsWith('/metadata')) {
        return http.Response('{"seriesId":1,"summary":"Summary"}', 200);
      }
      if (uri.path.endsWith('/volumes')) {
        return http.Response(
          jsonEncode([
            {
              'id': 3,
              'seriesId': 1,
              'name': '1',
              'chapters': [
                {
                  'id': 4,
                  'volumeId': 3,
                  'titleName': 'Volume',
                  'pages': 2,
                  'files': [
                    {
                      'id': 5,
                      'filePath': '/books/one.cbz',
                      'bytes': 123,
                      'pages': 2,
                      'format': 1,
                    },
                    if (multiFile)
                      {
                        'id': 6,
                        'filePath': '/books/two.cbz',
                        'bytes': 124,
                        'format': 1,
                      },
                  ],
                },
              ],
            },
          ]),
          200,
        );
      }
      return http.Response(
        '{"id":1,"libraryId":2,"name":"Series","format":1}',
        200,
      );
    });
    client = HttpKavitaClient(transport, tokens);
  });
  tearDown(() => transport.close());

  test('OPDS-PS 模板解析不保留密钥，取图只走无进度写入入口', () async {
    final book = await client.details(seed(), MansouImportCancellation());
    expect(book.canReadOnline, isTrue);
    expect(book.identity, seed().identity);
    expect(book.pageStream!.pageCount, 2);
    expect(book.pageStream!.lastRead, 1);
    expect(book.pageStream!.progressIcon, '◑');
    final books = MemoryMansouPublications();
    addTearDown(books.close);
    final publication = await CatalogLibrary(books).add(book);
    expect(
      publication.assets.any(
        (a) => a.kind == PublicationAssetKind.remoteContent,
      ),
      isTrue,
    );
    expect(
      publication.assets.every((a) => !a.location.toString().contains(key)),
      isTrue,
    );
    final session = await KavitaComicSessionFactory(
      _LocalFiles(),
      client,
    ).open(publication);
    expect(session.document.initialPageIndex, 1);
    final before = requests.length;
    final results = await Future.wait([
      session.readPage(0),
      session.readPage(0),
      session.readPage(1),
    ]);
    expect(results.first, audioCoverFixture());
    expect(requests.length - before, 2);
    expect(requests.where((r) => r.method != 'GET'), isEmpty);
    expect(
      requests.where(
        (r) =>
            r.url.path.endsWith('/image') &&
            !r.url.path.endsWith('/Reader/image'),
      ),
      isEmpty,
    );
    await session.close();
    await expectLater(
      session.readPage(0),
      throwsA(isA<MansouImportCancelled>()),
    );
  });

  test('越界、跨源模板、错误页数与额外参数在取图前拒绝且错误无密钥', () async {
    final original = template;
    for (final bad in [
      original.replaceFirst('example.com', 'evil.invalid'),
      original.replaceFirst('chapterId=4', 'chapterId=9'),
      '$original&amp;saveProgress=false',
      original.replaceFirst('{pageNumber}', '0'),
      original.replaceFirst('/image', '/download'),
    ]) {
      template = bad;
      await expectLater(
        client.details(seed(), MansouImportCancellation()),
        throwsA(
          isA<FormatException>().having(
            (e) => e.toString(),
            'safe error',
            isNot(contains(key)),
          ),
        ),
      );
    }
    template = original;
    count = 3;
    await expectLater(
      client.details(seed(), MansouImportCancellation()),
      throwsFormatException,
    );
    count = 2;
    final book = await client.details(seed(), MansouImportCancellation());
    final before = requests.length;
    await expectLater(
      client.readPage(book, 2, MansouImportCancellation()),
      throwsRangeError,
    );
    expect(requests.length, before);
  });

  test('多文件章及未开放 OPDS 的账号保留原件下载，不开放页流', () async {
    multiFile = true;
    final book = await client.details(seed(), MansouImportCancellation());
    expect(book.canReadOnline, isFalse);
    expect(book.acquisitions, hasLength(1));
    expect(requests.where((r) => r.url.path.contains('/opds/')), isEmpty);
    multiFile = false;
    opdsStatus = 403;
    final denied = await client.details(seed(), MansouImportCancellation());
    expect(denied.canReadOnline, isFalse);
    expect(denied.acquisitions, hasLength(1));
  });

  test('取图重定向与伪图片拒绝，失败可重试且异常不含密钥', () async {
    final book = await client.details(seed(), MansouImportCancellation());
    final session = KavitaComicSession(
      book,
      client,
      MansouImportCancellation(),
      const ComicDocument(
        publicationId: 'test',
        pages: [ComicPageDescriptor(index: 0, name: 'one')],
      ),
    );
    imageStatus = 302;
    await expectLater(
      session.readPage(0),
      throwsA(
        isA<KavitaRequestException>().having(
          (e) => e.statusCode,
          'status',
          302,
        ),
      ),
    );
    imageFailure = true;
    await expectLater(
      session.readPage(0),
      throwsA(
        isA<KavitaConnectionException>().having(
          (e) => e.toString(),
          'safe',
          isNot(contains(key)),
        ),
      ),
    );
    imageFailure = false;
    imageStatus = 200;
    htmlResponse = true;
    await expectLater(session.readPage(0), throwsFormatException);
    htmlResponse = false;
    expect(await session.readPage(0), audioCoverFixture());
    await session.close();
  });

  test('关闭会话取消未完成的取图，晚到图片不进入可读缓存', () async {
    final book = await client.details(seed(), MansouImportCancellation());
    final session = KavitaComicSession(
      book,
      client,
      MansouImportCancellation(),
      const ComicDocument(
        publicationId: 'test',
        pages: [ComicPageDescriptor(index: 0, name: 'one')],
      ),
    );
    imageStarted = Completer<void>();
    imageRelease = Completer<void>();
    final pending = session.readPage(0);
    final failure = expectLater(pending, throwsA(isA<MansouImportCancelled>()));
    await imageStarted!.future;
    await session.close();
    imageRelease!.complete();
    await failure;
  });

  test('本地原件优先，文件缺失不静默回退并覆盖已有内容指纹位置', () async {
    final books = MemoryMansouPublications();
    addTearDown(books.close);
    final book = await client.details(seed(), MansouImportCancellation());
    final added = await CatalogLibrary(books).add(book);
    final local = added.withAssets([
      ...added.assets,
      PublicationAsset(
        id: 'file',
        publicationId: added.id,
        kind: PublicationAssetKind.managedFile,
        location: Uri.file('/missing.cbz'),
      ),
    ]);
    final storage = _LocalFiles();
    final before = requests.length;
    await expectLater(
      KavitaComicSessionFactory(storage, client).open(local),
      throwsA(isA<FileSystemException>()),
    );
    expect(storage.calls, 1);
    expect(requests.length, before);
  });

  test('目录晚到的在线加入不能复活已移除来源', () async {
    final db = LocalDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final sources = DriftLibrarySourceRepository(db);
    await sources.save(source);
    final details = await client.details(seed(), MansouImportCancellation());
    await sources.delete(source.id);
    final books = DriftPublicationRepository(db);
    final library = CatalogLibrary(
      books,
      sources: sources,
      transaction: (action) => db.transaction(action),
    );
    await expectLater(library.add(details), throwsStateError);
    expect(await books.listPublications(), isEmpty);
    expect(await sources.listSources(), isEmpty);
  });

  test('旧 SQLite 条目补在线资产时保留覆盖元数据、原件与进度，身份不换', () async {
    final db = LocalDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final books = DriftPublicationRepository(db);
    final progress = DriftReadingProgressRepository(db);
    final before = await CatalogLibrary(books).add(seed());
    await books.save(
      Publication(
        id: before.id,
        source: source,
        title: 'Original',
        format: before.format,
        userMetadata: PublicationMetadataOverrides(
          values: {PublicationMetadataField.title: 'My title'},
        ),
        assets: before.assets,
      ),
    );
    await DriftPublicationMetadataRepository(db).save(
      publicationId: before.id,
      expected: const PublicationMetadataOverrides.empty(),
      updated: PublicationMetadataOverrides(
        values: {PublicationMetadataField.title: 'My title'},
      ),
    );
    await progress.save(
      ReadingProgress(
        publicationId: before.id,
        locator: const ComicPageLocator(1),
        updatedAt: DateTime.utc(2026, 12, 11),
      ),
    );
    final rows = await db
        .customSelect('SELECT * FROM stored_reading_progresses')
        .get();
    final details = await client.details(seed(), MansouImportCancellation());
    final saved = await CatalogLibrary(
      books,
      transaction: (action) => db.transaction(action),
    ).add(details);
    expect(saved.id, before.id);
    expect(saved.title, 'My title');
    expect(saved.withoutMetadataOverrides().title, 'Original');
    expect(
      saved.assets.where((a) => a.kind == PublicationAssetKind.remoteContent),
      hasLength(1),
    );
    expect(catalogBookFromPublication(saved)!.canReadOnline, isTrue);
    expect(
      (await db.customSelect('SELECT * FROM stored_reading_progresses').get())
          .single
          .data,
      rows.single.data,
    );
    expect((await books.listPublications()), hasLength(1));
  });
}
