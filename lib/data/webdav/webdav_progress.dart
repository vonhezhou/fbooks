import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/application/webdav/epub_progress_sync.dart';
import 'package:http/http.dart' as http;

String encodeProgressPoint(ProgressPoint point) => jsonEncode({
  'version': 1,
  'format': 'epub',
  'sha256': point.digest,
  'chapter': point.chapter,
  'revision': point.revision,
  'start': point.start,
});

ProgressPoint decodeProgressPoint(
  String value, {
  ProgressFailure malformed = ProgressFailure.invalid,
}) {
  try {
    final data = jsonDecode(value);
    // 未知版本可能来自更新的客户端，不能按损坏记录覆盖。
    if (data case {'version': final version} when version != 1) {
      throw ProgressFailure.invalid;
    }
    if (data
        case {
          'version': 1,
          'format': 'epub',
          'sha256': String digest,
          'chapter': int chapter,
          'revision': String revision,
          'start': int start,
        }
        when chapter >= 0 &&
            start >= 0 &&
            revision.isNotEmpty &&
            revision.length <= 128 &&
            RegExp(r'^[0-9a-f]{64}$').hasMatch(digest)) {
      return (
        digest: digest,
        chapter: chapter,
        revision: revision,
        start: start,
      );
    }
  } on FormatException {
    throw malformed;
  }
  throw malformed;
}

class WebdavProgress implements ProgressRemote {
  WebdavProgress(this.client);
  final http.Client client;

  @override
  Future<RemoteProgress?> read(
    ProgressTarget target,
    String digest,
    MansouImportCancellation cancel,
  ) async {
    final first = await _request(target, digest, cancel);
    if (first == null || RemoteFileEntry.isStrongTag(first.etag)) return first;
    // Apache 对刚修改的文件可能短暂返回弱标签。只复读一次，不能去掉 W/ 当作强标签。
    await Future.any([
      Future<void>.delayed(const Duration(milliseconds: 1100)),
      cancel.whenCancelled,
    ]);
    final fresh = await _request(target, digest, cancel);
    if (fresh == null) throw ProgressFailure.changed;
    if (!RemoteFileEntry.isStrongTag(fresh.etag)) throw ProgressFailure.invalid;
    return fresh;
  }

  @override
  Future<void> write(
    ProgressTarget target,
    ProgressPoint point,
    String? etag,
    MansouImportCancellation cancel,
  ) async {
    if (etag != null && !RemoteFileEntry.isStrongTag(etag)) {
      throw ProgressFailure.invalid;
    }
    await _request(target, point.digest, cancel, point: point, etag: etag);
  }

  Future<RemoteProgress?> _request(
    ProgressTarget target,
    String digest,
    MansouImportCancellation cancel, {
    ProgressPoint? point,
    String? etag,
  }) async {
    cancel.check();
    final abort = Completer<void>();
    void stop() {
      if (!abort.isCompleted) abort.complete();
    }

    cancel.whenCancelled.then((_) => stop());
    final login = target.login;
    final request =
        http.AbortableRequest(
            point == null ? 'GET' : 'PUT',
            target.resource(digest),
            abortTrigger: abort.future,
          )
          ..followRedirects = false
          ..headers['Cache-Control'] = 'no-cache'
          ..headers['Authorization'] =
              'Basic ${base64Encode(utf8.encode('${login.user}:${login.password}'))}';
    if (point != null) {
      request.headers[etag == null ? 'If-None-Match' : 'If-Match'] =
          etag ?? '*';
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.body = encodeProgressPoint(point);
    }
    Future<RemoteProgress?> send() async {
      final response = await client.send(request);
      final status = response.statusCode;
      if (point != null || status != 200) {
        // 已有状态码且不读取正文，流清理延迟或失败不应覆盖请求结果。
        response.stream.listen((_) {}).cancel().ignore();
        if (status == 401 || status == 403) throw ProgressFailure.credentials;
        if (status == 412) throw ProgressFailure.changed;
        if (point == null && status == 404) return null;
        if (point != null && const {200, 201, 204}.contains(status)) {
          return null;
        }
        throw ProgressFailure.unavailable;
      }
      final bytes = <int>[];
      await for (final chunk in response.stream) {
        if (bytes.length + chunk.length > 4096) throw ProgressFailure.invalid;
        bytes.addAll(chunk);
      }
      final tag = response.headers['etag'];
      final saved = decodeProgressPoint(utf8.decode(bytes));
      if (tag == null ||
          !RemoteFileEntry.isStrongTag(
            tag.startsWith('W/') ? tag.substring(2) : tag,
          ) ||
          saved.digest != digest) {
        throw ProgressFailure.invalid;
      }
      return (point: saved, etag: tag);
    }

    try {
      return await send().timeout(const Duration(seconds: 30));
    } on FormatException {
      throw ProgressFailure.invalid;
    } on ProgressFailure {
      rethrow;
    } on Exception catch (error) {
      cancel.check();
      throw switch (error) {
        HandshakeException() ||
        CertificateException() => ProgressFailure.secureConnection,
        SocketException() ||
        TimeoutException() ||
        http.ClientException() ||
        TlsException() => ProgressFailure.network,
        _ => ProgressFailure.unavailable,
      };
    } finally {
      stop();
    }
  }
}
