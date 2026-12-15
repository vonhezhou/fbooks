import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

class WebdavClient implements RemoteRangeClient {
  WebdavClient(this.client);
  final http.Client client;
  static const _timeout = Duration(seconds: 30);
  static const _properties = '''<?xml version="1.0" encoding="utf-8"?>
<D:propfind xmlns:D="DAV:"><D:prop><D:resourcetype/><D:getcontentlength/><D:getetag/></D:prop></D:propfind>''';

  Future<T> _request<T>(
    Uri uri,
    RemoteFileLogin login,
    MansouImportCancellation token,
    Future<T> Function(http.StreamedResponse) consume, {
    String? etag,
    String? range,
    bool listing = false,
  }) async {
    token.check();
    if (login.user.contains(':')) throw RemoteFileFailure.credentials;
    final abort = Completer<void>();
    void stop() {
      if (!abort.isCompleted) abort.complete();
    }

    token.whenCancelled.then((_) => stop());
    final request =
        http.AbortableRequest(
            listing ? 'PROPFIND' : 'GET',
            uri,
            abortTrigger: abort.future,
          )
          ..followRedirects = false
          ..headers['Authorization'] =
              'Basic ${base64.encode(utf8.encode('${login.user}:${login.password}'))}'
          ..headers['Accept-Encoding'] = 'identity';
    if (listing) {
      request.headers['Depth'] = '1';
      request.headers['Content-Type'] = 'application/xml; charset=utf-8';
      request.body = _properties;
    } else if (etag != null) {
      request.headers['If-Match'] = etag;
      if (range != null) request.headers['Range'] = range;
    }
    try {
      final response = await client.send(request).timeout(_timeout);
      final status = response.statusCode;
      if (status !=
          (listing
              ? 207
              : range == null
              ? 200
              : 206)) {
        await response.stream.listen((_) {}).cancel();
        throw switch (status) {
          401 || 403 => RemoteFileFailure.credentials,
          404 || 410 || 412 || 416 => RemoteFileFailure.changed,
          200 when range != null => RemoteFileFailure.invalidFile,
          _ => RemoteFileFailure.unavailable,
        };
      }
      token.check();
      final result = await consume(response);
      token.check();
      return result;
    } on RemoteFileFailure {
      rethrow;
    } on FileSystemException {
      rethrow;
    } on Exception {
      token.check();
      throw RemoteFileFailure.unavailable;
    } finally {
      stop();
    }
  }

  Uri _target(Uri endpoint, List<String> path, {bool directory = false}) {
    checkedFileEndpoint(LibrarySourceKind.webdav, endpoint);
    if (!path.every(validRemoteSegment)) throw RemoteFileFailure.invalidFile;
    if (path.isEmpty && directory) return endpoint;
    return endpoint.replace(
      pathSegments: [
        ...endpoint.pathSegments.where((s) => s.isNotEmpty),
        ...path,
        if (directory) '',
      ],
    );
  }

  @override
  Future<List<RemoteFileEntry>> list(
    Uri endpoint,
    RemoteFileLogin login,
    List<String> directory,
    MansouImportCancellation cancellation,
  ) {
    final uri = _target(endpoint, directory, directory: true);
    return _request(uri, login, cancellation, (response) async {
      final bytes = <int>[];
      await for (final chunk in response.stream.timeout(_timeout)) {
        cancellation.check();
        if (bytes.length + chunk.length > 8 << 20) {
          throw RemoteFileFailure.unavailable;
        }
        bytes.addAll(chunk);
      }
      return _entries(utf8.decode(bytes), uri, directory);
    }, listing: true);
  }

  @override
  Future<Uint8List> readRange(
    Uri endpoint,
    RemoteFileLogin login,
    RemoteFileEntry entry,
    int offset,
    int length,
    MansouImportCancellation cancellation,
  ) async {
    entry.checkRange(offset, length);
    if (!entry.strongTag) throw RemoteFileFailure.invalidFile;
    final end = offset + length - 1;
    return _request(
      _target(endpoint, entry.segments),
      login,
      cancellation,
      (response) async {
        final headers = response.headers;
        if (headers['etag'] != entry.etag ||
            headers['content-range'] != 'bytes $offset-$end/${entry.size}' ||
            (headers['content-encoding'] ?? 'identity') != 'identity' ||
            (response.contentLength != null &&
                response.contentLength != length)) {
          await response.stream.listen((_) {}).cancel();
          throw RemoteFileFailure.changed;
        }
        final bytes = Uint8List(length);
        var received = 0;
        await for (final chunk in response.stream.timeout(_timeout)) {
          cancellation.check();
          if (chunk.length > length - received) throw RemoteFileFailure.changed;
          bytes.setRange(received, received + chunk.length, chunk);
          received += chunk.length;
        }
        if (received != length) throw RemoteFileFailure.changed;
        return bytes;
      },
      etag: entry.etag,
      range: 'bytes=$offset-$end',
    );
  }

  @override
  Future<void> download(
    Uri endpoint,
    RemoteFileLogin login,
    RemoteFileEntry entry,
    String destination,
    MansouImportCancellation cancellation,
    void Function(int) progress,
  ) async {
    final size = entry.size;
    if (size == null || size <= 0 || !supportedRemoteFile(entry.name)) {
      throw RemoteFileFailure.invalidFile;
    }
    await _request(_target(endpoint, entry.segments), login, cancellation, (
      response,
    ) async {
      if ((response.contentLength != null && response.contentLength != size) ||
          (entry.etag != null &&
              response.headers['etag'] != null &&
              response.headers['etag'] != entry.etag)) {
        await response.stream.listen((_) {}).cancel();
        throw RemoteFileFailure.changed;
      }
      var count = 0;
      final file = await File(destination).open(mode: FileMode.writeOnly);
      try {
        await for (final chunk in response.stream.timeout(_timeout)) {
          cancellation.check();
          count += chunk.length;
          if (count > size) throw RemoteFileFailure.changed;
          await file.writeFrom(chunk);
          progress(count);
        }
        if (count != size) throw RemoteFileFailure.changed;
      } finally {
        await file.close();
      }
    }, etag: entry.etag);
  }
}

Iterable<XmlElement> _children(XmlElement node, String name) => node
    .childElements
    .where((e) => e.name.local == name && e.name.namespaceUri == 'DAV:');

List<RemoteFileEntry> _entries(String xml, Uri base, List<String> directory) {
  if (xml.contains('<!DOCTYPE')) throw RemoteFileFailure.unavailable;
  final root = XmlDocument.parse(xml).rootElement;
  if (root.name.local != 'multistatus' || root.name.namespaceUri != 'DAV:') {
    throw RemoteFileFailure.unavailable;
  }
  final entries = <String, RemoteFileEntry>{};
  final parent = base.pathSegments.where((s) => s.isNotEmpty).toList();
  var foundSelf = false;
  for (final row in _children(root, 'response')) {
    final href = _children(row, 'href').firstOrNull?.innerText;
    if (href == null ||
        href.isEmpty ||
        href.contains('\\') ||
        RegExp(
          r'(?:^|/)(?:\.|%2e){1,2}(?:/|$)',
          caseSensitive: false,
        ).hasMatch(href)) {
      continue;
    }
    final uri = base.resolve(href);
    if (uri.scheme != 'https' ||
        uri.userInfo.isNotEmpty ||
        uri.origin != base.origin ||
        uri.hasQuery ||
        uri.hasFragment) {
      continue;
    }
    final parts = uri.pathSegments.toList();
    if (parts.isNotEmpty && parts.last.isEmpty) parts.removeLast();
    if (!parts.every(validRemoteSegment) ||
        parts.length < parent.length ||
        parts.length > parent.length + 1 ||
        parent.indexed.any((p) => parts[p.$1] != p.$2)) {
      continue;
    }
    final props = <String, XmlElement>{};
    for (final group in _children(row, 'propstat')) {
      final status = _children(
        group,
        'status',
      ).firstOrNull?.innerText.trim().split(RegExp(r'\s+'));
      if (status == null || status.length < 2 || status[1] != '200') continue;
      for (final prop in _children(group, 'prop')) {
        for (final element in prop.childElements) {
          if (element.name.namespaceUri == 'DAV:') {
            props[element.name.local] = element;
          }
        }
      }
    }
    final type = props['resourcetype'];
    if (type == null) continue;
    final folder = _children(type, 'collection').isNotEmpty;
    if (parts.length == parent.length) {
      foundSelf |= folder;
      continue;
    }
    final name = parts.last;
    final size = int.tryParse(
      props['getcontentlength']?.innerText.trim() ?? '',
    );
    if (!folder &&
        (type.childElements.isNotEmpty ||
            size == null ||
            size <= 0 ||
            !supportedRemoteFile(name))) {
      continue;
    }
    final tag = props['getetag']?.innerText.trim();
    if (entries.containsKey(name)) throw RemoteFileFailure.changed;
    entries[name] = RemoteFileEntry(
      [...directory, name],
      size: folder ? null : size,
      etag: RemoteFileEntry.isStrongTag(tag) ? tag : null,
    );
  }
  if (!foundSelf) throw RemoteFileFailure.unavailable;
  return entries.values.toList()..sort(
    (a, b) => a.directory == b.directory
        ? a.name.toLowerCase().compareTo(b.name.toLowerCase())
        : a.directory
        ? -1
        : 1,
  );
}
