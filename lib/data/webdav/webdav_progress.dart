import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/application/webdav/bookmark_sync.dart';
import 'package:fbooks/application/webdav/highlight_sync.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/application/webdav/epub_progress_sync.dart';
import 'package:http/http.dart' as http;

String encodeProgressPoint(ProgressPoint point) =>
    jsonEncode(_pointJson(point));

Map<String, Object?> _pointJson(ProgressPoint point) => {
  'version': 1,
  'format': point.format.name,
  'sha256': point.digest,
  if (point is TextProgressPoint) ...{
    'chapter': point.chapter,
    'revision': point.revision,
    'start': point.start,
  },
  if (point is PageProgressPoint) ...{
    'page': point.page,
    'count': point.count,
    if (point.format == SyncFormat.cbz) ...{
      'order': point.order,
      'fingerprint': point.fingerprint,
    },
  },
};

ProgressPoint decodeProgressPoint(
  String value, {
  ProgressFailure malformed = ProgressFailure.invalid,
}) {
  try {
    return _decodePoint(jsonDecode(value), malformed);
  } on FormatException {
    throw malformed;
  }
}

ProgressPoint _decodePoint(Object? data, ProgressFailure malformed) {
  if (data is! Map) throw malformed;
  // 未知版本可能来自更新的客户端，不能按损坏记录覆盖。
  if (data case {'version': final version} when version != 1) {
    throw ProgressFailure.invalid;
  }
  if (data
      case {
        'version': 1,
        'format': String name,
        'sha256': String digest,
        'page': int page,
        'count': int count,
      }
      when (name == 'pdf' || name == 'cbz') &&
          page >= 1 &&
          page <= count &&
          RegExp(r'^[0-9a-f]{64}$').hasMatch(digest)) {
    if (name == 'pdf' && data.length == 5) {
      return PageProgressPoint(
        digest: digest,
        format: SyncFormat.pdf,
        page: page,
        count: count,
      );
    }
    if (name == 'cbz' &&
        data.length == 7 &&
        data['order'] is String &&
        data['fingerprint'] is String) {
      return PageProgressPoint(
        digest: digest,
        format: SyncFormat.cbz,
        page: page,
        count: count,
        order: data['order'],
        fingerprint: data['fingerprint'],
      );
    }
    throw malformed;
  }
  if (data
      case {
        'version': 1,
        'format': String name,
        'sha256': String digest,
        'chapter': int chapter,
        'revision': String revision,
        'start': int start,
      }
      when (name == 'epub' || name == 'txt') &&
          chapter >= 0 &&
          start >= 0 &&
          revision.isNotEmpty &&
          revision.length <= 128 &&
          RegExp(r'^[0-9a-f]{64}$').hasMatch(digest)) {
    return TextProgressPoint(
      format: name == 'txt' ? SyncFormat.txt : SyncFormat.epub,
      digest: digest,
      chapter: chapter,
      revision: revision,
      start: start,
    );
  }
  throw malformed;
}

class WebdavProgress
    implements ProgressRemote, BookmarkRemote, HighlightRemote {
  WebdavProgress(this.client);
  final http.Client client;

  @override
  Future<RemoteProgress?> read(
    ProgressTarget target,
    String digest,
    MansouImportCancellation cancel,
  ) async {
    final raw = await _read(
      target,
      digest,
      cancel,
      resource: SyncResource.progress,
    );
    if (raw == null) return null;
    final point = decodeProgressPoint(raw.body);
    if (point.format != target.format || point.digest != digest) {
      throw ProgressFailure.invalid;
    }
    return (point: point, etag: raw.etag);
  }

  @override
  Future<void> write(
    ProgressTarget target,
    ProgressPoint point,
    String? etag,
    MansouImportCancellation cancel,
  ) async {
    if (point.format != target.format) throw ProgressFailure.invalid;
    await _request(
      target,
      point.digest,
      cancel,
      body: encodeProgressPoint(point),
      etag: etag,
    );
  }

  @override
  Future<RemoteBookmarks?> readBookmarks(
    ProgressTarget target,
    String digest,
    MansouImportCancellation cancel,
  ) async {
    final raw = await _read(
      target,
      digest,
      cancel,
      resource: SyncResource.bookmarks,
    );
    if (raw == null) return null;
    try {
      final data = jsonDecode(raw.body);
      if (data
          case {
            'version': 1,
            'format': String format,
            'sha256': String hash,
            'positions': List positions,
          }
          when data.length == 4 &&
              format == target.format.name &&
              hash == digest) {
        final points = <ProgressPoint>{};
        for (final value in positions) {
          final point = _decodePoint(value, ProgressFailure.invalid);
          // 不覆盖带有额外信息的新版记录，尤其是名称或批注。
          if (point.format != target.format ||
              point.digest != digest ||
              (value as Map).length != _pointJson(point).length) {
            throw ProgressFailure.invalid;
          }
          points.add(point);
        }
        return (points: points, etag: raw.etag);
      }
    } on FormatException {
      throw ProgressFailure.invalid;
    }
    throw ProgressFailure.invalid;
  }

  @override
  Future<void> writeBookmarks(
    ProgressTarget target,
    String digest,
    Set<ProgressPoint> points,
    String? etag,
    MansouImportCancellation cancel,
  ) async {
    if (points.isEmpty ||
        points.any((p) => p.format != target.format || p.digest != digest)) {
      throw ProgressFailure.invalid;
    }
    final body = jsonEncode({
      'version': 1,
      'format': target.format.name,
      'sha256': digest,
      'positions': [for (final point in points) _pointJson(point)],
    });
    await _request(
      target,
      digest,
      cancel,
      resource: SyncResource.bookmarks,
      body: body,
      etag: etag,
    );
  }

  @override
  Future<RemoteHighlights?> readHighlights(
    ProgressTarget target,
    String digest,
    MansouImportCancellation cancel,
  ) async {
    final raw = await _read(
      target,
      digest,
      cancel,
      resource: SyncResource.highlights,
    );
    if (raw == null) return null;
    try {
      final data = jsonDecode(raw.body);
      if (data is! Map ||
          data.length != 4 ||
          data['version'] != 1 ||
          data['format'] != target.format.name ||
          data['sha256'] != digest ||
          data['highlights'] is! List) {
        throw ProgressFailure.invalid;
      }
      final values = <HighlightRange, AnnotationColor>{};
      for (final item in data['highlights'] as List) {
        if (item is! Map || item.length != 2 || item['ranges'] is! List) {
          throw ProgressFailure.invalid;
        }
        final color = AnnotationColor.values
            .where((c) => c.name == item['color'])
            .firstOrNull;
        if (color == null) throw ProgressFailure.invalid;
        final parts = <HighlightPart>[];
        for (final rawPart in item['ranges'] as List) {
          if (rawPart case [int chapter, String revision, int start, int end]) {
            parts.add((
              chapter: chapter,
              revision: revision,
              start: start,
              end: end,
            ));
          } else {
            throw ProgressFailure.invalid;
          }
        }
        final range = HighlightRange(parts);
        if (values.containsKey(range)) throw ProgressFailure.invalid;
        values[range] = color;
      }
      return (values: values, etag: raw.etag);
    } on FormatException {
      throw ProgressFailure.invalid;
    }
  }

  @override
  Future<void> writeHighlights(
    ProgressTarget target,
    String digest,
    Highlights values,
    String? etag,
    MansouImportCancellation cancel,
  ) async {
    if (values.isEmpty) throw ProgressFailure.invalid;
    final body = jsonEncode({
      'version': 1,
      'format': target.format.name,
      'sha256': digest,
      'highlights': [
        for (final e in values.entries)
          {
            'color': e.value.name,
            'ranges': [
              for (final part in e.key.parts)
                [part.chapter, part.revision, part.start, part.end],
            ],
          },
      ],
    });
    await _request(
      target,
      digest,
      cancel,
      resource: SyncResource.highlights,
      body: body,
      etag: etag,
    );
  }

  Future<({String body, String etag})?> _read(
    ProgressTarget target,
    String digest,
    MansouImportCancellation cancel, {
    required SyncResource resource,
  }) async {
    final first = await _request(target, digest, cancel, resource: resource);
    if (first == null || RemoteFileEntry.isStrongTag(first.etag)) return first;
    // Apache 对刚修改的文件可能短暂返回弱标签。只复读一次，不能去掉 W/ 当作强标签。
    await Future.any([
      Future<void>.delayed(const Duration(milliseconds: 1100)),
      cancel.whenCancelled,
    ]);
    final fresh = await _request(target, digest, cancel, resource: resource);
    if (fresh == null) throw ProgressFailure.changed;
    if (!RemoteFileEntry.isStrongTag(fresh.etag)) throw ProgressFailure.invalid;
    return fresh;
  }

  Future<({String body, String etag})?> _request(
    ProgressTarget target,
    String digest,
    MansouImportCancellation cancel, {
    SyncResource resource = SyncResource.progress,
    String? body,
    String? etag,
  }) async {
    cancel.check();
    final limit = resource.limit;
    if (etag != null && !RemoteFileEntry.isStrongTag(etag)) {
      throw ProgressFailure.invalid;
    }
    if (body != null && utf8.encode(body).length > limit) {
      throw ProgressFailure.invalid;
    }
    final abort = Completer<void>();
    void stop() {
      if (!abort.isCompleted) abort.complete();
    }

    cancel.whenCancelled.then((_) => stop());
    final login = target.login;
    final request =
        http.AbortableRequest(
            body == null ? 'GET' : 'PUT',
            target.resource(digest, resource: resource),
            abortTrigger: abort.future,
          )
          ..followRedirects = false
          ..headers['Cache-Control'] = 'no-cache'
          ..headers['Authorization'] =
              'Basic ${base64Encode(utf8.encode('${login.user}:${login.password}'))}';
    if (body != null) {
      request.headers[etag == null ? 'If-None-Match' : 'If-Match'] =
          etag ?? '*';
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.body = body;
    }
    Future<({String body, String etag})?> send() async {
      final response = await client.send(request);
      final status = response.statusCode;
      if (body != null || status != 200) {
        // 已有状态码且不读取正文，流清理延迟或失败不应覆盖请求结果。
        response.stream.listen((_) {}).cancel().ignore();
        if (status == 401 || status == 403) throw ProgressFailure.credentials;
        if (status == 412) throw ProgressFailure.changed;
        if (body == null && status == 404) return null;
        if (body != null && const {200, 201, 204}.contains(status)) {
          return null;
        }
        throw ProgressFailure.unavailable;
      }
      final bytes = <int>[];
      await for (final chunk in response.stream) {
        if (bytes.length + chunk.length > limit) throw ProgressFailure.invalid;
        bytes.addAll(chunk);
      }
      final tag = response.headers['etag'];

      if (tag == null ||
          !RemoteFileEntry.isStrongTag(
            tag.startsWith('W/') ? tag.substring(2) : tag,
          )) {
        throw ProgressFailure.invalid;
      }
      return (body: utf8.decode(bytes), etag: tag);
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
