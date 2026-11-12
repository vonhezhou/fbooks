import 'dart:convert';
import 'dart:async';
import 'dart:typed_data';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:http/http.dart' as http;

class HttpMansouClient implements MansouClient {
  HttpMansouClient(this._client);

  final http.Client _client;

  Future<http.StreamedResponse> _request(
    String method,
    Uri uri,
    String? token, {
    Duration timeout = const Duration(seconds: 30),
    MansouImportCancellation? cancellation,
  }) async {
    cancellation?.check();
    final abort = Completer<void>();
    void cancelRequest() {
      if (!abort.isCompleted) abort.complete();
    }

    cancellation?.whenCancelled.then((_) => cancelRequest());
    final request = http.AbortableRequest(
      method,
      uri,
      abortTrigger: abort.future,
    )..followRedirects = false;
    request.headers['Accept-Encoding'] = 'identity';
    if (token != null && token.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $token';
    }
    final http.StreamedResponse response;
    try {
      response = await _client
          .send(request)
          .timeout(
            timeout,
            onTimeout: () {
              cancelRequest();
              throw TimeoutException('Mansou request timed out');
            },
          );
    } on http.RequestAbortedException {
      throw const MansouImportCancelled();
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      await response.stream.drain<void>().timeout(const Duration(seconds: 30));
      throw MansouRequestException(response.statusCode);
    }
    return response;
  }

  Future<List<MansouDownload>> _list(
    LibrarySource source,
    MansouDownloadKind kind,
    String? token,
  ) async {
    final category = kind == MansouDownloadKind.comic
        ? 'downloads'
        : 'novels/downloads';
    final response = await _request(
      'GET',
      source.endpoint!.resolve('api/v1/$category'),
      token,
    );
    final body = await response.stream.bytesToString().timeout(
      const Duration(seconds: 30),
    );
    final decoded = jsonDecode(body);
    if (decoded is! List) {
      throw const FormatException('Invalid Mansou download list');
    }
    if (decoded.any(
      (item) =>
          item is! Map<String, dynamic> ||
          item['id'] is! String ||
          item['status'] is! String,
    )) {
      throw const FormatException('Invalid Mansou download task');
    }
    return decoded
        .cast<Map<String, dynamic>>()
        .where((item) => item['status'] == 'completed')
        .map((item) {
          final id = item['id'] as String;
          if (id.isEmpty || id == '.' || id == '..') {
            throw const FormatException('Invalid Mansou task ID');
          }
          final title =
              (kind == MansouDownloadKind.comic
                      ? item['title'] ?? item['comicId']
                      : item['name'])
                  as String?;
          final author = item['author'] as String?;
          return MansouDownload(
            id: id,
            title: title == null || title.isEmpty ? id : title,
            kind: kind,
            authors: author == null || author.isEmpty ? const [] : [author],
          );
        })
        .toList();
  }

  @override
  Future<List<MansouDownload>> listDownloads(
    LibrarySource source, {
    String? token,
  }) async {
    final lists = await Future.wait([
      _list(source, MansouDownloadKind.comic, token),
      _list(source, MansouDownloadKind.novel, token),
    ]);
    return lists.expand((items) => items).toList();
  }

  @override
  Future<MansouExport> export(
    LibrarySource source,
    MansouDownload download,
    PublicationFormat format, {
    String? token,
    MansouImportCancellation? cancellation,
  }) async {
    try {
      final uri = download.exportUri(source, format);
      if (download.kind == MansouDownloadKind.comic) {
        final prepared = await _request(
          'POST',
          uri,
          token,
          timeout: const Duration(minutes: 5),
          cancellation: cancellation,
        );
        await prepared.stream.drain<void>().timeout(
          const Duration(seconds: 30),
        );
      }
      final response = await _request(
        'GET',
        uri,
        token,
        cancellation: cancellation,
      );
      return MansouExport(
        bytes: response.stream
            .timeout(const Duration(seconds: 30))
            .map(Uint8List.fromList)
            .handleError((Object error, StackTrace stackTrace) {
              if (cancellation?.isCancelled ?? false) {
                throw const MansouImportCancelled();
              }
              Error.throwWithStackTrace(error, stackTrace);
            }),
        contentLength: response.headers.containsKey('content-encoding')
            ? null
            : response.contentLength,
      );
    } on http.RequestAbortedException {
      throw const MansouImportCancelled();
    }
  }
}
