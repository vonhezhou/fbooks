import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/local_publication_repairer.dart';
import 'package:fbooks/application/library/publication_url_importer.dart';
import 'package:fbooks/application/library/system_file_open.dart';
import 'package:fbooks/data/import/desktop_publication_drop_importer.dart';
import 'package:fbooks/data/import/file_picker_document_folder_picker.dart';
import 'package:fbooks/data/import/file_shared_publication_identity.dart';
import 'package:fbooks/data/import/http_publication_url_importer.dart';
import 'package:fbooks/data/import/local_document_asset_writer.dart';
import 'package:fbooks/data/reader/local_document_publication_inspector.dart';
import 'package:fbooks/data/reader/local_document_bundle.dart';
import 'package:archive/archive.dart';
import 'package:image/image.dart' as image;
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/comic_archive_file_name_encoding_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as path;

import '../../support/opds_fakes.dart';
import '../../support/svg_fixture.dart';

class _Repository extends FakePublicationRepository {
  bool failIdentity = false;
  bool failAll = false;
  bool failRemoteSource = false;
  @override
  Future<void> save(Publication publication) async {
    if (failAll) throw StateError('Database write failed');
    if (failRemoteSource &&
        publication.assets.any(
          (asset) => asset.kind == PublicationAssetKind.remoteAcquisition,
        )) {
      throw StateError('Remote source write failed');
    }
    if (failIdentity &&
        publication.assets.any(
          (asset) => asset.location.scheme == 'fbooks-shared',
        )) {
      throw StateError('Source write failed');
    }
    items.removeWhere((book) => book.id == publication.id);
    items.add(publication);
  }

  @override
  Future<Publication?> findById(String id) async =>
      items.where((book) => book.id == id).firstOrNull;
  @override
  Future<Publication?> findByAssetLocation(Uri location) async => items
      .where((book) => book.assets.any((asset) => asset.location == location))
      .firstOrNull;
}

class _Store implements ManagedAssetStore {
  _Store(this.directory);
  final Directory directory;
  int saves = 0;
  @override
  Future<Uri> save({
    required String assetId,
    required String fileName,
    required Stream<Uint8List> bytes,
  }) async {
    saves++;
    final file = File('${directory.path}/$assetId${path.extension(fileName)}');
    final sink = file.openWrite();
    try {
      await sink.addStream(bytes);
    } finally {
      await sink.close();
    }
    return file.uri;
  }

  @override
  Future<void> delete(Uri location) async {
    final file = File.fromUri(location);
    if (await file.exists()) await file.delete();
  }
}

class _Encoding implements ComicArchiveFileNameEncodingRepository {
  @override
  Future<String?> load(String id) async => null;
  @override
  Future<void> save(String id, String? encoding) async {}
  @override
  Future<void> delete(String id) async {}
}

void main() {
  late Directory root;
  late Directory temporary;
  late _Repository repository;
  late _Store store;
  late OpenSystemPublications opener;
  late LocalPublicationRepairer repairer;
  late LocalPublicationImporter localImporter;
  final uri = Uri.parse('https://example.org/download');

  setUp(() async {
    root = await Directory.systemTemp.createTemp('fbooks-url-test-');
    temporary = await Directory('${root.path}/temporary').create();
    repository = _Repository();
    store = _Store(await Directory('${root.path}/managed').create());
    localImporter = LocalPublicationImporter(
      repository,
      store,
      assetWriter: LocalDocumentAssetWriter(store),
      publicationFormatInspector: LocalDocumentPublicationInspector(),
    );
    opener = OpenSystemPublications(
      DesktopPublicationDropImporter(
        localImporter,
        FilePickerDocumentFolderPicker(chooseDirectory: () async => null),
      ),
      repository,
      sharedIdentity: const FileSharedPublicationIdentity(),
    );
    repairer = LocalPublicationRepairer(
      repository,
      store,
      assetWriter: LocalDocumentAssetWriter(store),
      publicationFormatInspector: LocalDocumentPublicationInspector(),
      comicArchiveFileNameEncodingRepository: _Encoding(),
      sharedIdentity: const FileSharedPublicationIdentity(),
    );
  });
  tearDown(() => root.delete(recursive: true));

  HttpPublicationUrlImporter service({http.Client Function()? client}) =>
      HttpPublicationUrlImporter(
        opener: opener,
        repository: repository,
        repairer: repairer,
        documentImporter: localImporter,
        createClient:
            client ??
            () => MockClient(
              (request) async => http.Response(
                '正文',
                200,
                headers: {'content-type': 'text/plain; charset=utf-8'},
              ),
            ),
        temporary: () async => temporary,
      );

  test('downloads with UTF-8 response filename, reports progress and deduplicates URLs and contents', () async {
    var requests = 0;
    final importer = service(
      client: () => MockClient((request) async {
        requests++;
        return http.Response(
          '书籍正文',
          200,
          headers: {
            'content-type': 'text/plain; charset=utf-8',
            'content-disposition':
                "attachment; filename*=UTF-8''%E4%B9%A6%E7%B1%8D.txt",
          },
        );
      }),
    );
    final progress = <UrlImportProgress>[];
    final first = await importer.import(uri, onProgress: progress.add);
    expect(first.imported.single.title, '书籍');
    expect(progress.last.importing, true);
    expect(progress.last.receivedBytes, utf8.encode('书籍正文').length);
    final repeated = await importer.import(uri.replace(fragment: 'position'));
    expect(repeated.duplicates, hasLength(1));
    expect(requests, 1);
    final alias = Uri.parse('https://example.org/another');
    expect((await importer.import(alias)).duplicates, hasLength(1));
    expect(repository.items, hasLength(1));
    expect(store.saves, 1);
    expect(
      repository.items.single.assets
          .where(
            (asset) => asset.kind == PublicationAssetKind.remoteAcquisition,
          )
          .map((asset) => asset.location),
      containsAll([uri, alias]),
    );
    expect(await temporary.list().toList(), isEmpty);
  });

  test(
    'infers a missing extension from MIME and sanitizes path components',
    () async {
      final importer = service(
        client: () => MockClient(
          (request) async => http.Response(
            'Book',
            200,
            headers: {
              'content-type': 'text/plain',
              'content-disposition': 'attachment; filename="../../book;safe"',
            },
          ),
        ),
      );
      final result = await importer.import(uri);
      expect(result.imported.single.title, 'book;safe');
      expect(result.imported.single.format, PublicationFormat.text);
      expect(await temporary.list().toList(), isEmpty);
    },
  );

  test('Basic credentials are sent only in the request and excluded from stored URLs', () async {
    String? authorization;
    final importer = service(
      client: () => MockClient((request) async {
        authorization = request.headers['Authorization'];
        expect(request.url.userInfo, isEmpty);
        return http.Response(
          'Private book',
          200,
          headers: {'content-type': 'text/plain'},
        );
      }),
    );
    await importer.import(
      Uri.parse('https://reader:p%40ss@example.org/private'),
    );
    expect(authorization, 'Basic ${base64.encode(utf8.encode('reader:p@ss'))}');
    expect(
      repository.items.single.assets.every(
        (asset) => asset.location.userInfo.isEmpty,
      ),
      true,
    );
  });

  test(
    'different authenticated accounts keep separate cached source identities',
    () async {
      var requests = 0;
      final importer = service(
        client: () => MockClient((request) async {
          requests++;
          return http.Response(
            request.headers['Authorization']!,
            200,
            headers: {'content-type': 'text/plain'},
          );
        }),
      );
      final first = Uri.parse('https://first:password@example.org/account');
      final second = Uri.parse('https://second:password@example.org/account');
      await importer.import(first);
      await importer.import(second);
      expect(repository.items, hasLength(2));
      expect((await importer.import(first)).duplicates, hasLength(1));
      expect((await importer.import(second)).duplicates, hasLength(1));
      expect(requests, 2);
      expect(
        repository.items
            .expand((book) => book.assets)
            .every((asset) => asset.location.userInfo.isEmpty),
        true,
      );
    },
  );

  test('authenticated source survives identity failure without storing credentials or recopying', () async {
    var requests = 0;
    final importer = service(
      client: () => MockClient((request) async {
        requests++;
        return http.Response(
          'Private',
          200,
          headers: {'content-type': 'text/plain'},
        );
      }),
    );
    final authenticated = Uri.parse(
      'https://reader:private-password@example.org/private',
    );
    repository.failIdentity = true;
    await expectLater(importer.import(authenticated), throwsStateError);
    expect(repository.items, hasLength(1));
    expect(
      repository.items.single.assets.every(
        (asset) => asset.location.userInfo.isEmpty,
      ),
      true,
    );
    repository.failIdentity = false;
    expect((await importer.import(authenticated)).duplicates, hasLength(1));
    expect(repository.items, hasLength(1));
    expect(store.saves, 1);
    expect(requests, 1);
  });

  test('a missing managed file is repaired in the same publication', () async {
    final importer = service();
    final initial = (await importer.import(uri)).imported.single;
    await File.fromUri(
      initial.assets
          .singleWhere(
            (asset) => asset.kind == PublicationAssetKind.managedFile,
          )
          .location,
    ).delete();
    expect((await importer.import(uri)).duplicates, hasLength(1));
    expect(repository.items.single.id, initial.id);
    expect(
      await File.fromUri(
        repository.items.single.assets
            .singleWhere(
              (asset) => asset.kind == PublicationAssetKind.managedFile,
            )
            .location,
      ).exists(),
      true,
    );
    expect(
      repository.items.single.assets.where(
        (asset) => asset.location.scheme == 'fbooks-shared',
      ),
      hasLength(1),
    );
    expect(await temporary.list().toList(), isEmpty);
  });

  test('repairing changed URL content replaces its identity and old bytes import separately', () async {
    var body = 'Original body';
    final importer = service(
      client: () => MockClient(
        (request) async =>
            http.Response(body, 200, headers: {'content-type': 'text/plain'}),
      ),
    );
    final initial = (await importer.import(uri)).imported.single;
    await File.fromUri(
      initial.assets
          .singleWhere(
            (asset) => asset.kind == PublicationAssetKind.managedFile,
          )
          .location,
    ).delete();
    body = 'Changed body';
    await importer.import(uri);
    final old = await File('${root.path}/original.txt')
        .writeAsString('Original body');
    final oldResult = await opener.open(
      SystemFileOpenRequest(
        id: 'old-content',
        locations: [old.uri],
        persistent: true,
      ),
    );
    expect(oldResult!.publication!.id, isNot(initial.id));
    expect(repository.items, hasLength(2));
    final repaired = await repository.findById(initial.id);
    final local = repaired!.assets.singleWhere(
      (asset) => asset.kind == PublicationAssetKind.managedFile,
    );
    expect(await File.fromUri(local.location).readAsString(), 'Changed body');
  });

  test('identity write failure retains its source URL and retry avoids another managed copy', () async {
    final importer = service();
    repository.failIdentity = true;
    await expectLater(importer.import(uri), throwsStateError);
    expect(repository.items, hasLength(1));
    expect(store.saves, 1);
    expect(
      repository.items.single.assets.any((asset) => asset.location == uri),
      true,
    );
    repository.failIdentity = false;
    expect((await importer.import(uri)).duplicates, hasLength(1));
    expect(repository.items, hasLength(1));
    expect(store.saves, 1);
    expect(await temporary.list().toList(), isEmpty);
  });

  test('interrupted response bodies and failed library writes clean both temporary and managed files', () async {
    Stream<List<int>> incomplete() async* {
      yield utf8.encode('Partial body');
      throw const HttpException('Response interrupted');
    }

    final interrupted = service(
      client: () => MockClient.streaming(
        (request, body) async => http.StreamedResponse(
          incomplete(),
          200,
          headers: {'content-type': 'text/plain'},
        ),
      ),
    );
    await expectLater(interrupted.import(uri), throwsA(isA<HttpException>()));
    expect(repository.items, isEmpty);
    expect(await temporary.list().toList(), isEmpty);
    repository.failAll = true;
    await expectLater(service().import(uri), throwsStateError);
    expect(repository.items, isEmpty);
    expect(await temporary.list().toList(), isEmpty);
    expect(await store.directory.list().toList(), isEmpty);
    repository.failAll = false;
    expect((await service().import(uri)).imported, hasLength(1));
  });

  test('pages without readable articles and unsupported files do not enter the library', () async {
    final web = service(
      client: () => MockClient(
        (request) async => http.Response(
          '<html>Page</html>',
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        ),
      ),
    );
    await expectLater(
      web.import(Uri.parse('https://example.org/book.pdf')),
      throwsFormatException,
    );
    final unsupported = service(
      client: () => MockClient(
        (request) async => http.Response(
          'binary',
          200,
          headers: {'content-type': 'application/octet-stream'},
        ),
      ),
    );
    await expectLater(unsupported.import(uri), throwsFormatException);
    expect(repository.items, isEmpty);
    expect(await temporary.list().toList(), isEmpty);
  });

  test(
    'HTTP errors leave no book or temporary files and can be retried',
    () async {
      var failed = true;
      final importer = service(
        client: () => MockClient(
          (request) async => failed
              ? http.Response('Unavailable', 503)
              : http.Response(
                  'Book',
                  200,
                  headers: {'content-type': 'text/plain'},
                ),
        ),
      );
      await expectLater(
        importer.import(uri),
        throwsA(isA<http.ClientException>()),
      );
      expect(repository.items, isEmpty);
      expect(await temporary.list().toList(), isEmpty);
      failed = false;
      expect((await importer.import(uri)).imported, hasLength(1));
    },
  );

  for (final headersSent in [false, true]) {
    test(
      'cancellation aborts a real HTTP connection headersSent=$headersSent',
      () async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        final entered = Completer<void>();
        final release = Completer<void>();
        final subscription = server.listen((request) async {
          try {
            request.response.bufferOutput = false;
            request.response.headers.contentType = ContentType.text;
            if (headersSent) {
              request.response.write('First chunk');
              await request.response.flush();
            }
            entered.complete();
            await release.future;
            await request.response.close();
          } catch (_) {
            /* 对端主动取消连接。 */
          }
        });
        addTearDown(() async {
          if (!release.isCompleted) release.complete();
          await server.close(force: true);
          await subscription.cancel();
        });
        final token = UrlImportCancellation();
        final firstChunk = Completer<void>();
        final operation = service(client: http.Client.new).import(
          Uri.parse('http://127.0.0.1:${server.port}/stall.txt'),
          cancellation: token,
          onProgress: (_) {
            if (!firstChunk.isCompleted) firstChunk.complete();
          },
        );
        final expected = expectLater(
          operation.timeout(const Duration(seconds: 5)),
          throwsA(isA<UrlImportCancelled>()),
        );
        await entered.future;
        if (headersSent) await firstChunk.future;
        token.cancel();
        await expected;
        expect(repository.items, isEmpty);
        expect(await temporary.list().toList(), isEmpty);
      },
    );
  }

  final paragraph = List.filled(
    6,
    'Offline article text. 中文正文与图片应完整保存。',
  ).join();
  String article({String images = ''}) =>
      '<title>离线文章</title><meta name="author" content="作者">'
      '<nav><p>导航内容 $paragraph</p></nav><article><h1 id="top">离线文章</h1>'
      '<p>$paragraph</p>$images<h2 id="next">下一节</h2><p>另一段 $paragraph</p>'
      '<a href="#top">返回标题</a></article>';
  final png = image.encodePng(image.Image(width: 12, height: 8));

  test('clips article and deduplicated lazy images into a self-contained readable bundle', () async {
    final requests = <Uri>[];
    final importer = service(
      client: () => MockClient((request) async {
        requests.add(request.url);
        if (request.url.path == '/photo') return http.Response.bytes(png, 200);
        return http.Response(
          article(
            images: '<img src="placeholder.gif" data-src="/photo" alt="照片"><img src="/photo">',
          ),
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
      }),
    );
    final progress = <UrlImportProgress>[];
    final result = await importer.import(uri, onProgress: progress.add);
    final book = result.imported.single;
    expect(book.title, '离线文章');
    expect(book.authors, ['作者']);
    expect(book.format, PublicationFormat.html);
    expect(
      book.assets.any(
        (asset) => asset.location.toString().contains('fbooks-url-import-'),
      ),
      false,
    );
    final managed = book.assets
        .singleWhere((asset) => asset.kind.isReadableLocalFile)
        .location;
    final archive = ZipDecoder().decodeBytes(
      await File.fromUri(managed).readAsBytes(),
    );
    expect(
      archive.files.map((file) => file.name),
      containsAll(['content/article.html', 'content/image-0.png']),
    );
    expect(
      archive.files.where((file) => file.name.endsWith('.png')),
      hasLength(1),
    );
    archive.clear();
    final flow = await openLocalDocumentBundle(
      managed.toFilePath(),
      isMarkdown: false,
    );
    final chapter = await flow.chapter(0);
    expect(chapter.text, contains(paragraph));
    expect(chapter.text, isNot(contains('导航内容')));
    expect(chapter.text, (await flow.chapter(0, textOnly: true)).text);
    expect(
      chapter.blocks.where((block) => block.imageBytes?.isNotEmpty == true),
      hasLength(2),
    );
    expect(
      chapter.blocks
          .expand((block) => block.inlines)
          .any((run) => run.linkTarget?.anchor == 'top'),
      true,
    );
    expect(progress.last.importing, true);
    expect((await importer.import(uri)).duplicates, hasLength(1));
    expect(requests, [uri, Uri.parse('https://example.org/photo')]);
    expect(await temporary.list().toList(), isEmpty);
  });

  test('image failures roll back all files and a retry imports the complete article', () async {
    var failImage = true;
    final importer = service(
      client: () => MockClient((request) async {
        if (request.url.path == '/photo') {
          return http.Response.bytes(png, failImage ? 503 : 200);
        }
        return http.Response(
          article(images: '<img src="/photo">'),
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
      }),
    );
    await expectLater(
      importer.import(uri),
      throwsA(isA<http.ClientException>()),
    );
    expect(repository.items, isEmpty);
    expect(await store.directory.list().toList(), isEmpty);
    expect(await temporary.list().toList(), isEmpty);
    failImage = false;
    expect((await importer.import(uri)).imported, hasLength(1));
  });

  test('database failure cleans bundled files and retry preserves the original source atomically', () async {
    final importer = service(
      client: () => MockClient(
        (request) async => http.Response(
          article(),
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        ),
      ),
    );
    repository.failAll = true;
    await expectLater(importer.import(uri), throwsStateError);
    expect(await store.directory.list().toList(), isEmpty);
    expect(await temporary.list().toList(), isEmpty);
    repository.failAll = false;
    final book = (await importer.import(uri)).imported.single;
    expect(book.assets.any((asset) => asset.location == uri), true);
    expect(
      book.assets.where((asset) => asset.location.scheme == 'file'),
      hasLength(1),
    );
  });

  test('missing clipped file is repaired with the same book identity and no temporary source', () async {
    final importer = service(
      client: () => MockClient(
        (request) async => http.Response(
          article(),
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        ),
      ),
    );
    final book = (await importer.import(uri)).imported.single;
    await File.fromUri(
      book.assets
          .singleWhere((asset) => asset.kind.isReadableLocalFile)
          .location,
    ).delete();
    expect((await importer.import(uri)).duplicates, hasLength(1));
    final repaired = repository.items.single;
    expect(repaired.id, book.id);
    expect(
      repaired.assets.where((asset) => asset.location.scheme == 'file'),
      hasLength(1),
    );
    final managed = repaired.assets
        .singleWhere((asset) => asset.kind.isReadableLocalFile)
        .location;
    expect(
      (await (await openLocalDocumentBundle(
        managed.toFilePath(),
        isMarkdown: false,
      )).chapter(0)).text,
      contains(paragraph),
    );
  });

  test('inline raster images are saved and corrupt or unsupported images fail explicitly', () async {
    var imageSource = 'data:image/png;base64,${base64Encode(png)}';
    final importer = service(
      client: () => MockClient(
        (request) async => http.Response(
          article(images: '<img src="$imageSource">'),
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        ),
      ),
    );
    expect((await importer.import(uri)).imported, hasLength(1));
    imageSource =
        'data:image/svg+xml;base64,${base64Encode(utf8.encode('<svg><foreignObject/></svg>'))}';
    await expectLater(
      importer.import(uri.replace(path: '/svg')),
      throwsFormatException,
    );
    imageSource = 'data:image/png;base64,${base64Encode([1, 2, 3])}';
    await expectLater(
      importer.import(uri.replace(path: '/corrupt')),
      throwsFormatException,
    );
    expect(repository.items, hasLength(1));
    expect(await temporary.list().toList(), isEmpty);
  });

  test('account source completion failure retries the saved article without another download or folder picker', () async {
    var requests = 0;
    final importer = service(
      client: () => MockClient((request) async {
        requests++;
        return http.Response(
          article(),
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
      }),
    );
    repository.failRemoteSource = true;
    final account = uri.replace(userInfo: 'reader:secret');
    await expectLater(importer.import(account), throwsStateError);
    final id = repository.items.single.id;
    repository.failRemoteSource = false;
    expect((await importer.import(account)).duplicates, hasLength(1));
    expect(repository.items.single.id, id);
    expect(requests, 1);
    expect(store.saves, 1);
    expect(
      repository.items.single.assets.any((asset) => asset.location == uri),
      true,
    );
  });

  test(
    'too many article images fail before resource requests or library writes',
    () async {
      var requests = 0;
      final importer = service(
        client: () => MockClient((request) async {
          requests++;
          return http.Response(
            article(
              images: List.generate(
                101,
                (i) => '<img src="/image-$i.png">',
              ).join(),
            ),
            200,
            headers: {'content-type': 'application/xhtml+xml; charset=utf-8'},
          );
        }),
      );
      await expectLater(importer.import(uri), throwsFormatException);
      expect(requests, 1);
      expect(repository.items, isEmpty);
      expect(await temporary.list().toList(), isEmpty);
    },
  );

  test('article page memory limit is enforced before library writes', () async {
    final importer = service(
      client: () => MockClient(
        (request) async => http.Response(
          'x' * (8 * 1024 * 1024 + 1),
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        ),
      ),
    );
    await expectLater(importer.import(uri), throwsFormatException);
    expect(repository.items, isEmpty);
    expect(await temporary.list().toList(), isEmpty);
  });

  test(
    'image redirects never forward article credentials to another origin',
    () async {
      final authorizations = <String, String?>{};
      final importer = service(
        client: () => MockClient((request) async {
          authorizations[request.url.toString()] =
              request.headers['Authorization'];
          if (request.url.path == '/download') {
            return http.Response(
              article(
                images: '<img src="/photo"><img src="https://cdn.example.org/direct">',
              ),
              200,
              headers: {'content-type': 'text/html; charset=utf-8'},
            );
          }
          if (request.url.path == '/photo') {
            return http.Response(
              '',
              302,
              headers: {'location': 'https://cdn.example.org/image'},
            );
          }
          return http.Response.bytes(png, 200);
        }),
      );
      final result = await importer.import(
        uri.replace(userInfo: 'reader:secret'),
      );
      expect(authorizations['https://example.org/photo'], startsWith('Basic '));
      expect(authorizations['https://cdn.example.org/image'], isNull);
      expect(authorizations['https://cdn.example.org/direct'], isNull);
      expect(
        result.imported.single.assets.every(
          (asset) => !asset.location.toString().contains('secret'),
        ),
        true,
      );
    },
  );

  test('real redirected pages resolve images from the final response URL and remain readable offline', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final paths = <String>[];
    server.listen((request) async {
      paths.add(request.uri.path);
      if (request.uri.path == '/start') {
        request.response.statusCode = 302;
        request.response.headers.set('location', '/nested/intermediate');
      } else if (request.uri.path == '/nested/intermediate') {
        request.response.statusCode = 302;
        request.response.headers.set('location', 'article');
      } else if (request.uri.path == '/nested/photo.png') {
        request.response.add(png);
      } else {
        request.response.headers.contentType = ContentType.html;
        request.response.write(article(images: '<img src="photo.png">'));
      }
      await request.response.close();
    });
    final source = Uri.parse('http://127.0.0.1:${server.port}/start');
    final book = (await service(client: http.Client.new).import(source))
        .imported
        .single;
    await server.close(force: true);
    expect(paths, [
      '/start',
      '/nested/intermediate',
      '/nested/article',
      '/nested/photo.png',
    ]);
    final managed = book.assets
        .singleWhere((asset) => asset.kind.isReadableLocalFile)
        .location;
    final flow = await openLocalDocumentBundle(
      managed.toFilePath(),
      isMarkdown: false,
    );
    expect(
      (await flow.chapter(0)).blocks
          .any((block) => block.imageBytes?.isNotEmpty == true),
      true,
    );
  });

  test(
    'cancelling during a real image response leaves no partial article',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final imageStarted = Completer<void>();
      server.listen((request) async {
        if (request.uri.path == '/photo') {
          request.response.bufferOutput = false;
          request.response.add(png.take(8).toList());
          await request.response.flush();
          imageStarted.complete();
        } else {
          request.response.headers.contentType = ContentType.html;
          request.response.write(article(images: '<img src="/photo">'));
          await request.response.close();
        }
      });
      final token = UrlImportCancellation();
      final result = service(client: http.Client.new).import(
        Uri.parse('http://127.0.0.1:${server.port}/article'),
        cancellation: token,
      );
      final assertion = expectLater(result, throwsA(isA<UrlImportCancelled>()));
      await imageStarted.future;
      token.cancel();
      await assertion;
      expect(repository.items, isEmpty);
      expect(await temporary.list().toList(), isEmpty);
    },
  );

  test('clips inline SVG and redirected SVG with nested raster resources into one offline snapshot', () async {
    final requests = <Uri>[];
    final importer = service(
      client: () => MockClient((request) async {
        requests.add(request.url);
        if (request.url.path == '/figure') {
          return http.Response(
            '',
            302,
            headers: {'location': '/assets/figure.svg'},
          );
        }
        if (request.url.path == '/assets/figure.svg') {
          return http.Response(
            '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 12 8"><image href="photo.png" width="12" height="8"/></svg>',
            200,
          );
        }
        if (request.url.path == '/assets/photo.png') {
          return http.Response.bytes(png, 200);
        }
        return http.Response(
          article(images: '$svgFixture<img src="/figure">'),
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
      }),
    );
    final book = (await importer.import(uri)).imported.single;
    final managed = book.assets
        .singleWhere((asset) => asset.kind.isReadableLocalFile)
        .location;
    final flow = await openLocalDocumentBundle(
      managed.toFilePath(),
      isMarkdown: false,
    );
    final chapter = await flow.chapter(0);
    final images = chapter.blocks
        .where((block) => block.imageMediaType == 'image/svg+xml')
        .toList();
    expect(images, hasLength(2));
    expect(
      utf8.decode(images.last.imageBytes!),
      contains('data:image/png;base64,'),
    );
    expect(requests.map((uri) => uri.path), [
      '/download',
      '/figure',
      '/assets/figure.svg',
      '/assets/photo.png',
    ]);
    expect(chapter.text, isNot(contains('SVG 123')));
    expect(chapter.text, (await flow.chapter(0, textOnly: true)).text);
    expect(await temporary.list().toList(), isEmpty);
  });

  test(
    'invalid protocols and pre-cancelled operations never start a download',
    () async {
      final importer = service(
        client: () => throw StateError('must not create a client'),
      );
      await expectLater(
        importer.import(Uri.file('/tmp/book.txt')),
        throwsFormatException,
      );
      final token = UrlImportCancellation()..cancel();
      await expectLater(
        importer.import(uri, cancellation: token),
        throwsA(isA<UrlImportCancelled>()),
      );
      expect(
        parsePublicationUrl(' https://example.org/a/../book.txt#fragment ')
            .toString(),
        'https://example.org/book.txt',
      );
    },
  );
}
