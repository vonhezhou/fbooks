import 'dart:async';
import 'dart:convert';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/data/mansou/http_mansou_client.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final source = LibrarySource(
    id: 'server',
    kind: LibrarySourceKind.mansou,
    name: 'Mansou',
    endpoint: Uri.parse('https://books.example/prefix/'),
  );
  const comic = MansouDownload(
    id: 'task-1',
    title: 'Comic',
    kind: MansouDownloadKind.comic,
  );
  const novel = MansouDownload(
    id: 'task-1',
    title: 'Novel',
    kind: MansouDownloadKind.novel,
  );

  test(
    'normalizes server and API URLs while retaining reverse proxy prefix',
    () {
      expect(
        normalizeMansouEndpoint('https://books.example/prefix/api/v1/')
            .toString(),
        'https://books.example/prefix/',
      );
      expect(
        normalizeMansouEndpoint('http://localhost:3210').toString(),
        'http://localhost:3210/',
      );
      for (final value in [
        'file:///tmp/books',
        'https://user:secret@books.example',
        'https://books.example?token=secret',
        'https://books.example#token',
      ]) {
        expect(() => normalizeMansouEndpoint(value), throwsFormatException);
      }
    },
  );

  test(
    'lists both authenticated business endpoints and filters incomplete tasks',
    () async {
      final paths = <String>[];
      final client = HttpMansouClient(
        MockClient((request) async {
          paths.add(request.url.path);
          expect(request.headers['Authorization'], 'Bearer private-token');
          expect(request.url.query, isEmpty);
          expect(request.followRedirects, isFalse);
          return http.Response(
            jsonEncode(
              request.url.path.contains('/novels/')
                  ? [
                      {
                        'id': 'task-1',
                        'name': 'Novel',
                        'author': 'Author',
                        'status': 'completed',
                      },
                      {'id': 'pending', 'name': 'Pending', 'status': 'running'},
                    ]
                  : [
                      {'id': 'task-1', 'title': 'Comic', 'status': 'completed'},
                      {'id': 'failed', 'title': 'Failed', 'status': 'failed'},
                    ],
            ),
            200,
          );
        }),
      );
      final downloads = await client.listDownloads(
        source,
        token: 'private-token',
      );
      expect(
        paths,
        containsAll([
          '/prefix/api/v1/downloads',
          '/prefix/api/v1/novels/downloads',
        ]),
      );
      expect(downloads.map((item) => item.title), ['Comic', 'Novel']);
      expect(downloads.last.authors, ['Author']);
      expect(comic.identity(source), isNot(novel.identity(source)));
    },
  );

  test('prepares comic CBZ before streaming the export', () async {
    final methods = <String>[];
    final client = HttpMansouClient(
      MockClient((request) async {
        methods.add(request.method);
        expect(request.url.path, '/prefix/api/v1/downloads/task-1/cbz');
        expect(request.headers['Authorization'], 'Bearer secret');
        return request.method == 'POST'
            ? http.Response('{}', 200)
            : http.Response.bytes([1, 2, 3], 200);
      }),
    );
    final export = await client.export(
      source,
      comic,
      PublicationFormat.comicArchive,
      token: 'secret',
    );
    expect(await export.bytes.expand((chunk) => chunk).toList(), [1, 2, 3]);
    expect(methods, ['POST', 'GET']);
  });

  test('novel exports use GET for EPUB and TXT without authentication in none mode', () async {
    final paths = <String>[];
    final client = HttpMansouClient(
      MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.headers.containsKey('Authorization'), isFalse);
        paths.add(request.url.path);
        return http.Response('book', 200);
      }),
    );
    for (final format in novel.formats) {
      final export = await client.export(source, novel, format);
      await export.bytes.drain<void>();
    }
    expect(paths, [
      '/prefix/api/v1/novels/downloads/task-1/epub',
      '/prefix/api/v1/novels/downloads/task-1/txt',
    ]);
  });

  test(
    'authentication and redirect errors expose status without response secrets',
    () async {
      for (final status in [401, 403, 302]) {
        final client = HttpMansouClient(
          MockClient((_) async => http.Response('secret-token', status)),
        );
        await expectLater(
          client.listDownloads(source),
          throwsA(
            isA<MansouRequestException>()
                .having((error) => error.statusCode, 'status', status)
                .having(
                  (error) => error.toString(),
                  'safe message',
                  isNot(contains('secret-token')),
                ),
          ),
        );
      }
    },
  );

  test('malformed lists and task rows are recoverable format errors', () async {
    for (final body in ['{}', '["login required"]', '[{"id":"task"}]']) {
      final client = HttpMansouClient(
        MockClient((_) async => http.Response(body, 200)),
      );
      await expectLater(client.listDownloads(source), throwsFormatException);
    }
  });

  test(
    'cancellation while draining CBZ preparation is reported as cancellation',
    () async {
      final client = HttpMansouClient(
        MockClient.streaming((request, body) async {
          return http.StreamedResponse(
            Stream.error(http.RequestAbortedException()),
            200,
          );
        }),
      );
      await expectLater(
        client.export(source, comic, PublicationFormat.comicArchive),
        throwsA(isA<MansouImportCancelled>()),
      );
    },
  );

  test(
    'cancellation aborts a request while waiting for export preparation',
    () async {
      final requestStarted = Completer<void>();
      final client = HttpMansouClient(_AbortClient(requestStarted));
      final cancellation = MansouImportCancellation();
      final operation = client.export(
        source,
        comic,
        PublicationFormat.comicArchive,
        cancellation: cancellation,
      );
      final expectation = expectLater(
        operation,
        throwsA(isA<MansouImportCancelled>()),
      );
      await requestStarted.future;
      cancellation.isCancelled = true;
      await expectation;
    },
  );
}

class _AbortClient extends http.BaseClient {
  _AbortClient(this.started);
  final Completer<void> started;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    started.complete();
    await (request as http.Abortable).abortTrigger;
    throw http.RequestAbortedException(request.url);
  }
}
