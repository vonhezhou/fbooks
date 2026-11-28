import 'dart:typed_data';
import 'dart:io';

import 'package:fbooks/application/opds/opds_acquisition_importer.dart';
import 'package:fbooks/application/opds/opds_credentials.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:path/path.dart' as path;

final _logger = Logger('opds.download');

class HttpRemoteAssetFetcher implements RemoteAssetFetcher {
  HttpRemoteAssetFetcher(this._client, {this.abortTrigger});

  final http.Client _client;
  final Future<void>? abortTrigger;

  @override
  Future<RemoteAssetResponse> fetch(
    Uri uri, {
    OpdsCredentials? credentials,
    Future<void>? abortTrigger,
  }) async {
    _logger.info('OPDS download request started.');
    try {
      var requestAbort = abortTrigger ?? this.abortTrigger;
      if (abortTrigger != null && this.abortTrigger != null) {
        requestAbort = Future.any<void>([abortTrigger, this.abortTrigger!]);
      }
      var current = uri;
      late http.StreamedResponse response;
      for (var redirects = 0; ; redirects++) {
        final request = requestAbort == null
            ? http.Request('GET', current)
            : http.AbortableRequest('GET', current, abortTrigger: requestAbort);
        request.followRedirects = false;
        if (credentials != null && current.origin == uri.origin) {
          request.headers['Authorization'] = credentials.authorizationHeader;
        }
        response = await _client.send(request);
        if (!const {301, 302, 303, 307, 308}.contains(response.statusCode)) {
          break;
        }
        await response.stream.listen(null).cancel();
        final location = response.headers['location'];
        final next = location == null ? null : current.resolve(location);
        if (redirects >= 5 ||
            next == null ||
            (next.scheme != 'http' && next.scheme != 'https') ||
            next.userInfo.isNotEmpty) {
          throw http.ClientException(
            'Invalid or excessive download redirects',
            uri,
          );
        }
        current = next.removeFragment();
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        await response.stream.listen(null).cancel();
        _logger.warning(
          'OPDS download request returned status=${response.statusCode}.',
        );
        throw http.ClientException(
          'Download returned ${response.statusCode}',
          uri,
        );
      }

      _logger.info('OPDS download request accepted.');
      return RemoteAssetResponse(
        bytes: response.stream.map(Uint8List.fromList),
        fileName: _fileName(response.headers['content-disposition'], current),
        mediaType: response.headers['content-type']?.split(';').first.trim(),
        contentLength: int.tryParse(response.headers['content-length'] ?? ''),
        effectiveUri: current,
        charset: _charset(response.headers['content-type']),
      );
    } catch (error, stackTrace) {
      _logger.severe(
        'OPDS download request failed: errorType=${error.runtimeType}.',
        null,
        stackTrace,
      );
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  String? _charset(String? value) {
    if (value == null) return null;
    try {
      return HeaderValue.parse(value).parameters['charset'];
    } on FormatException {
      return null;
    } on HttpException {
      return null;
    }
  }

  String _fileName(String? contentDisposition, Uri uri) {
    if (contentDisposition != null) {
      try {
        final parameters = HeaderValue.parse(contentDisposition).parameters;
        final encoded = parameters['filename*'];
        if (encoded != null) {
          final parts = encoded.split("'");
          if (parts.length == 3 && parts.first.toLowerCase() == 'utf-8') {
            try {
              return Uri.decodeComponent(parts.last);
            } on FormatException {
              // 无效扩展参数仍可使用普通 filename。
            }
          }
        }
        final name = parameters['filename'];
        if (name != null && name.isNotEmpty) return name;
      } on FormatException {
        // 畸形文件名参数回退到 URL，后续仍按支持的格式校验。
      } on HttpException {
        // 忽略不可解析的外部响应头。
      }
    }
    return path.basename(uri.path);
  }
}
