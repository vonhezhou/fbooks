import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:fbooks/application/kavita/kavita_client.dart';
import 'package:fbooks/application/kavita/kavita_credentials.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/catalog_library.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/data/kavita/http_kavita_client.dart';
import 'package:fbooks/data/kavita/kavita_progress_target_resolver.dart';
import 'package:fbooks/data/reader/archive_comic_reader_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/comic_archive_file_name_encoding_repository.dart';
import 'package:fbooks/application/kavita/kavita_progress_sync.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/audio_metadata_fixture.dart';
import '../../support/mansou_fakes.dart';

class _Encoding implements ComicArchiveFileNameEncodingRepository {
  @override
  Future<String?> load(String id) async => null;
  @override
  Future<void> save(String id, String? value) async {}
  @override
  Future<void> delete(String id) async {}
}

void main() {
  final source = LibrarySource(
    id: 'kavita',
    kind: LibrarySourceKind.kavita,
    name: 'Server',
    endpoint: Uri.parse('https://example.com/prefix/'),
  );
  late MemoryMansouTokens tokens;
  late HttpKavitaClient client;
  late VerifiedKavitaProgressTargetResolver resolver;
  late Publication publication;
  late Directory temp;
  late List<int> archive;
  var reverse = false, multi = false, status = 200;
  var page = 0;
  Map<String, Object?>? posted;
  final images = [
    audioCoverFixture(),
    [...audioCoverFixture(), 0],
  ];
  final requests = <http.Request>[];
  const secret = 'test-secret';
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('sync-contract-');
    reverse = multi = false;
    status = 200;
    page = 0;
    posted = null;
    requests.clear();
    tokens = MemoryMansouTokens();
    await tokens.save(source.id, bindKavitaToken(source, secret));
    final zip = Archive();
    for (var i = 0; i < 2; i++) {
      zip.addFile(ArchiveFile('${i + 1}.png', images[i].length, images[i]));
    }
    archive = ZipEncoder().encode(zip);
    final transport = MockClient((request) async {
      requests.add(request);
      expect(request.followRedirects, isFalse);
      expect(request.headers['x-api-key'], secret);
      final route = request.url.path;
      if (route.endsWith('/Reader/get-progress')) {
        expect(request.url.queryParameters, {'chapterId': '4'});
        return http.Response(
          jsonEncode({
            'chapterId': 4,
            'seriesId': page == 0 ? 0 : 1,
            'libraryId': page == 0 ? 0 : 2,
            'volumeId': page == 0 ? 0 : 3,
            'pageNum': page,
            'lastModifiedUtc': '2026-12-11T10:00:00',
            'bookScrollId': null,
          }),
          status,
        );
      }
      if (route.endsWith('/Reader/progress')) {
        posted = Map<String, Object?>.from(jsonDecode(request.body) as Map);
        return http.Response('', status);
      }
      if (route.endsWith('/Download/chapter')) {
        return http.Response.bytes(archive, 200);
      }
      if (route.endsWith('/Reader/image')) {
        final index = int.parse(request.url.queryParameters['page']!);
        return http.Response.bytes(
          images[reverse ? 1 - index : index],
          200,
          headers: {'content-type': 'image/png'},
        );
      }
      if (route.contains('/opds/')) {
        return http.Response(
          '''<feed xmlns="http://www.w3.org/2005/Atom" xmlns:ps="http://vaemendis.net/opds-pse/ns"><entry><id>4</id><title>Book</title><link rel="http://vaemendis.net/opds-pse/stream" type="image/png" href="/prefix/api/opds/$secret/image?libraryId=2&amp;seriesId=1&amp;volumeId=3&amp;chapterId=4&amp;pageNumber={pageNumber}" ps:count="2"/></entry></feed>''',
          200,
        );
      }
      if (route.endsWith('/metadata')) {
        return http.Response('{"seriesId":1}', 200);
      }
      if (route.endsWith('/volumes')) {
        return http.Response(
          jsonEncode([
            {
              'id': 3,
              'seriesId': 1,
              'chapters': [
                {
                  'id': 4,
                  'volumeId': 3,
                  'pages': 2,
                  'files': [
                    {
                      'id': 5,
                      'filePath': '/one.cbz',
                      'bytes': archive.length,
                      'pages': 2,
                      'format': 1,
                    },
                    if (multi)
                      {
                        'id': 6,
                        'filePath': '/two.cbz',
                        'bytes': archive.length,
                        'pages': 2,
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
      return http.Response('{"id":1,"libraryId":2,"name":"Book"}', 200);
    });
    addTearDown(transport.close);
    client = HttpKavitaClient(transport, tokens);
    resolver = VerifiedKavitaProgressTargetResolver(
      client,
      ArchiveComicReaderSessionFactory(_Encoding()),
      tokens,
    );
    final books = MemoryMansouPublications();
    addTearDown(books.close);
    final book = await client.details(
      CatalogBook(
        source: source,
        key: '1:4:5',
        sourceKey: '2',
        title: 'Book',
        format: PublicationFormat.comicArchive,
      ),
      MansouImportCancellation(),
    );
    publication = await CatalogLibrary(books).add(book);
  });
  tearDown(() => temp.delete(recursive: true));

  test('生产解析和真实归档证明支持在线位置，输出不含密钥', () async {
    final target = await resolver.resolve(
      publication,
      MansouImportCancellation(),
    );
    expect(target.localOriginal, isFalse);
    expect(target.identity, hasLength(64));
    expect(target.identity, isNot(contains(secret)));
    expect(target.pages, 2);
    expect(target.volume, 3);
    for (var i = 0; i < 2; i++) {
      await resolver.verifyPage(target, i, MansouImportCancellation());
    }
    final remote = await client.readProgress(
      publication,
      target,
      MansouImportCancellation(),
    );
    expect(remote.page, 0);
    await client.writeProgress(
      publication,
      target,
      1,
      MansouImportCancellation(),
    );
    expect(posted, {
      'libraryId': 2,
      'seriesId': 1,
      'volumeId': 3,
      'chapterId': 4,
      'pageNum': 1,
      'bookScrollId': null,
    });
    expect(requests.where((r) => r.method == 'POST'), hasLength(1));
    expect(await temp.list().toList(), isEmpty);
  });
  test('服务器页序不一致时拒绝所选位置', () async {
    final target = await resolver.resolve(
      publication,
      MansouImportCancellation(),
    );
    reverse = true;
    await expectLater(
      resolver.verifyPage(target, 0, MansouImportCancellation()),
      throwsA(isA<KavitaSyncUnsupported>()),
    );
    expect(requests.where((r) => r.method == 'POST'), isEmpty);
  });
  test('同大小但内容变化的本地原件不允许同步', () async {
    final file = File('${temp.path}/book.cbz');
    await file.writeAsBytes(archive);
    publication = publication.withAssets([
      ...publication.assets,
      PublicationAsset(
        id: 'file',
        publicationId: publication.id,
        kind: PublicationAssetKind.managedFile,
        location: file.uri,
      ),
    ]);
    expect(
      (await resolver.resolve(
        publication,
        MansouImportCancellation(),
      )).localOriginal,
      isTrue,
    );
    final changed = [...archive];
    changed[changed.length - 1] ^= 1;
    await file.writeAsBytes(changed);
    await expectLater(
      resolver.resolve(publication, MansouImportCancellation()),
      throwsA(isA<KavitaOriginalChanged>()),
    );
  });
  test('多原件章不开放同步', () async {
    multi = true;
    await expectLater(
      resolver.resolve(publication, MansouImportCancellation()),
      throwsA(isA<KavitaSyncUnsupported>()),
    );
    expect(
      requests.where((r) => r.url.path.endsWith('/Download/chapter')),
      isEmpty,
    );
  });
  test('认证、重定向及服务端拒绝不消费或泄漏错误正文', () async {
    final target = await resolver.resolve(
      publication,
      MansouImportCancellation(),
    );
    for (final code in [401, 403, 302, 400]) {
      status = code;
      await expectLater(
        client.readProgress(publication, target, MansouImportCancellation()),
        throwsA(
          isA<KavitaRequestException>().having(
            (e) => e.statusCode,
            'status',
            code,
          ),
        ),
      );
      await expectLater(
        client.writeProgress(
          publication,
          target,
          1,
          MansouImportCancellation(),
        ),
        throwsA(
          isA<KavitaRequestException>().having(
            (e) => e.toString(),
            'safe',
            isNot(contains(secret)),
          ),
        ),
      );
    }
  });
  test('预览后切换认证身份在网络请求前拒绝', () async {
    final target = await resolver.resolve(
      publication,
      MansouImportCancellation(),
    );
    final before = requests.length;
    await tokens.save(source.id, bindKavitaToken(source, 'another-account'));
    await expectLater(
      client.readProgress(publication, target, MansouImportCancellation()),
      throwsA(isA<KavitaSyncChanged>()),
    );
    await expectLater(
      client.writeProgress(publication, target, 1, MansouImportCancellation()),
      throwsA(isA<KavitaSyncChanged>()),
    );
    expect(requests.length, before);
  });
  test('错误身份与越界页码响应拒绝', () async {
    final target = await resolver.resolve(
      publication,
      MansouImportCancellation(),
    );
    page = 3;
    await expectLater(
      client.readProgress(publication, target, MansouImportCancellation()),
      throwsFormatException,
    );
    await expectLater(
      client.writeProgress(publication, target, -1, MansouImportCancellation()),
      throwsRangeError,
    );
  });
}
