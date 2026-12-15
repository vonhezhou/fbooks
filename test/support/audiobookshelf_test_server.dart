import 'dart:typed_data';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// 可控本地契约服务，使用官方 libraries/items/file 路径和响应字段。
class AudiobookshelfTestServer {
  late HttpServer server;
  Uint8List? ebook;
  String ebookName = 'Pair.epub';
  int ebookRevision = 1;
  int ebookStatus = 200;
  int? ebookSize;
  int? failDownload;
  int? truncateDownload;
  Map<String, dynamic>? progress;
  final sessions = <Map<String, dynamic>>[];
  bool acknowledgeSession = true;
  bool failSessions = false;
  bool failAfterPatch = false;
  bool reverseTimeline = false;
  final updates = <Map<String, dynamic>>[];
  bool malformed = false;
  bool changed = false;
  bool omitSecond = false;
  bool unsupported = false;
  bool redirect = false;
  Uint8List? coverBytes;
  final audioBytes = <int, Uint8List>{};
  bool failCover = false;
  String? seriesName;
  String? seriesNumber;
  Completer<void>? waitDownload;
  Completer<void>? downloadStarted;
  final requests = <String>[];
  Uri get endpoint => Uri.parse('http://127.0.0.1:${server.port}/abs/');

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen(_handle);
  }

  Map<String, dynamic> item({bool compact = false}) => {
    'id': 'item-1',
    'libraryId': 'library-1',
    'mediaType': 'book',
    'isMissing': false,
    'media': {
      'metadata': {
        'title': 'Local audiobook',
        'authors': [
          {'name': 'Author'},
        ],
        'description': 'Local contract sample',
        if (seriesName != null)
          'series': [
            {'id': 'series-1', 'name': seriesName, 'sequence': seriesNumber},
          ],
      },
      if (ebook != null)
        'ebookFile': {
          'ino': '123',
          'ebookFormat': ebookName.split('.').last,
          'updatedAt': ebookRevision,
          'metadata': {
            'filename': ebookName,
            'size': ebookSize ?? ebook!.length,
          },
        },
      'tags': ['Sample'],
      if (coverBytes != null || failCover) 'coverPath': '/server/cover.png',
      'tracks': [
        for (final i in [1, 2])
          {
            'ino': 'file-${reverseTimeline ? 3 - i : i}',
            'startOffset': (i - 1) * 60,
            'duration': 60,
          },
      ],
      'audioFiles': [
        for (final i in (omitSecond ? [1] : [2, 1]))
          {
            'index': i,
            'ino': 'file-$i',
            'exclude': false,
            if (!compact)
              'metadata': {'filename': unsupported ? '$i.flac' : '$i.mp3'},
          },
      ],
    },
  };

  Future<void> _handle(HttpRequest request) async {
    try {
      requests.add('${request.method} ${request.uri}');
      if (request.headers.value('authorization') != 'Bearer test-token') {
        request.response.statusCode = 401;
      } else if (request.method == 'POST' &&
          request.uri.path.endsWith('/session/local-all')) {
        final body = jsonDecode(await utf8.decoder.bind(request).join());
        final session = body['sessions'].single as Map<String, dynamic>;
        if (failSessions) {
          request.response.statusCode = 503;
          await request.response.close();
          return;
        }
        sessions.add(session);
        request.response.write(
          jsonEncode({
            'results': [
              {
                'id': acknowledgeSession ? session['id'] : 'wrong',
                'success': true,
              },
            ],
          }),
        );
      } else if (request.uri.path.endsWith('/me/progress/item-1')) {
        if (request.method == 'PATCH') {
          final body = jsonDecode(
            await utf8.decoder.bind(request).join(),
          ) as Map<String, dynamic>;
          updates.add(body);
          progress = {
            'id': 'progress',
            'libraryItemId': 'item-1',
            'mediaItemType': 'book',
            'duration': 120,
            'lastUpdate': updates.length,
            'currentTime': body['currentTime'],
            'isFinished': body['isFinished'] ?? false,
          };
          request.response.statusCode = failAfterPatch ? 503 : 200;
        } else if (progress == null) {
          request.response.statusCode = 404;
        } else {
          request.response.write(jsonEncode(progress));
        }
      } else if (request.uri.path.endsWith('/libraries')) {
        request.response.write(
          jsonEncode({
            'libraries': [
              {'id': 'library-1', 'name': 'Local audio', 'mediaType': 'book'},
              {'id': 'podcasts', 'name': 'Podcast', 'mediaType': 'podcast'},
            ],
          }),
        );
      } else if (request.uri.path.endsWith('/items')) {
        request.response.write(
          jsonEncode({
            'results': [item()],
            'total': 31,
          }),
        );
      } else if (request.uri.path.endsWith('/search')) {
        request.response.write(
          jsonEncode({
            'book': [
              {'libraryItem': item(compact: true)},
            ],
          }),
        );
      } else if (request.uri.path.endsWith('/items/item-1')) {
        request.response.write(malformed ? '{' : jsonEncode(item()));
      } else if (request.uri.path.endsWith('/cover')) {
        if (failCover) {
          request.response.statusCode = 503;
        } else {
          request.response.headers.contentType = ContentType('image', 'png');
          request.response.add(coverBytes!);
        }
      } else if (request.uri.path.endsWith('/items/item-1/file/123/download')) {
        if (downloadStarted?.isCompleted == false) downloadStarted!.complete();
        await waitDownload?.future;
        request.response.statusCode = ebookStatus;
        request.response.add(ebook!);
      } else if (request.uri.path.endsWith('/download')) {
        final index = request.uri.path.contains('file-1') ? 1 : 2;
        if (downloadStarted?.isCompleted == false) downloadStarted!.complete();
        await waitDownload?.future;
        if (redirect) {
          request.response.statusCode = 302;
          request.response.headers.set('location', 'http://127.0.0.1:1/secret');
        } else if (failDownload == index) {
          request.response.statusCode = 503;
        } else {
          final bytes =
              audioBytes[index] ?? [changed ? index + 10 : index, 2, 3, 4];
          if (truncateDownload == index) {
            final socket = await request.response.detachSocket(
              writeHeaders: false,
            );
            socket.add(
              utf8.encode(
                'HTTP/1.1 200 OK\r\nContent-Length: 4\r\nConnection: close\r\n\r\n',
              ),
            );
            socket.add(bytes.take(2).toList());
            await socket.flush();
            socket.destroy();
            return;
          }
          request.response.contentLength = bytes.length;
          request.response.add(bytes);
        }
      } else {
        request.response.statusCode = 404;
      }
      await request.response.close();
    } catch (_) {
      /* 客户端主动取消可能关闭连接。 */
    }
  }

  Future<void> close() async {
    if (waitDownload?.isCompleted == false) waitDownload!.complete();
    await server.close(force: true);
  }
}
