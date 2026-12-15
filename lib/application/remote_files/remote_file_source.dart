import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_token_repository.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/library/library_source_repository.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:uuid/uuid.dart';

bool validRemoteSegment(String value) =>
    value.isNotEmpty &&
    !value.endsWith('.') &&
    !value.endsWith(' ') &&
    !RegExp(r'[\x00-\x1f\x7f\\/:*?"<>|]').hasMatch(value);

Uri webdavEndpoint(String input) {
  final uri = Uri.parse(input);
  final segments = uri.pathSegments.toList();
  if (segments.isNotEmpty && segments.last.isEmpty) segments.removeLast();
  if (uri.scheme != 'https' ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment ||
      uri.port < 1 ||
      uri.port > 65535 ||
      input.contains('\\') ||
      !segments.every(validRemoteSegment) ||
      RegExp(
        r'(?:^|/)(?:\.|%2e){1,2}(?:/|$)',
        caseSensitive: false,
      ).hasMatch(input)) {
    throw const FormatException('Invalid HTTPS directory');
  }
  return segments.isEmpty
      ? uri.replace(path: '/')
      : uri.replace(pathSegments: [...segments, '']);
}

Uri checkedFileEndpoint(LibrarySourceKind kind, Uri uri) {
  if (kind == LibrarySourceKind.smb) return checkedSmbEndpoint(uri);
  if (kind == LibrarySourceKind.webdav &&
      webdavEndpoint(uri.toString()) == uri) {
    return uri;
  }
  throw const FormatException('Invalid file source');
}

bool supportedRemoteFile(String name) {
  if (!validRemoteSegment(name)) return false;
  final format = PublicationFormatDetector.fromFileName(name);
  return format != null &&
      format != PublicationFormat.html &&
      format != PublicationFormat.markdown;
}

Uri smbEndpoint(String host, String share, {required bool signedOnly}) {
  if (!RegExp(r'^[a-zA-Z0-9_-]+(?:\.[a-zA-Z0-9_-]+)*$').hasMatch(host) ||
      !validRemoteSegment(share)) {
    throw const FormatException('Invalid SMB server or share');
  }
  return Uri(
    scheme: signedOnly ? 'smb+signed' : 'smb',
    host: host,
    pathSegments: [share],
  );
}

Uri checkedSmbEndpoint(Uri uri) {
  if (uri.pathSegments.length != 1 ||
      uri !=
          smbEndpoint(
            uri.host,
            uri.pathSegments.single,
            signedOnly: uri.scheme == 'smb+signed',
          )) {
    throw const FormatException('Invalid SMB endpoint');
  }
  return uri;
}

class RemoteFileEntry {
  RemoteFileEntry(
    List<String> segments, {
    this.size,
    this.modified,
    this.changed,
    this.fileId,
    this.etag,
  }) : segments = List.unmodifiable(segments) {
    if (segments.isEmpty || !segments.every(validRemoteSegment)) {
      throw const FormatException('Invalid remote path');
    }
  }
  final List<String> segments;
  final int? size;
  final DateTime? modified;
  final DateTime? changed;
  final int? fileId;
  final String? etag;
  static bool isStrongTag(String? tag) =>
      tag != null && RegExp(r'^"[^"\x00-\x20\x7f]*"$').hasMatch(tag);
  bool get strongTag => isStrongTag(etag);
  bool get stableSmb =>
      fileId != null && fileId != 0 && modified != null && changed != null;

  void checkRange(int offset, int length) {
    if (offset < 0 ||
        length <= 0 ||
        length > 64 << 20 ||
        offset > (size ?? 0) - length) {
      throw RemoteFileFailure.invalidFile;
    }
  }

  String get name => segments.last;
  bool get directory => size == null;
  String get path => segments.join('/');
  bool canStream(LibrarySourceKind kind) =>
      name.toLowerCase().endsWith('.cbz') &&
      (size ?? 0) > 0 &&
      (kind == LibrarySourceKind.webdav
          ? strongTag
          : kind == LibrarySourceKind.smb && stableSmb);

  // 不把服务器凭据或 ETag 写入书库。目录摘要与服务端版本必须同时匹配。
  Uri comicIdentity(LibrarySource source, String directoryDigest) {
    if (!canStream(source.kind)) throw RemoteFileFailure.invalidFile;
    final version = sha256.convert(
      utf8.encode(
        jsonEncode([
          source.endpoint.toString(),
          size,
          etag,
          fileId,
          modified?.microsecondsSinceEpoch,
          changed?.microsecondsSinceEpoch,
          directoryDigest,
        ]),
      ),
    );
    return Uri(
      scheme: 'fbooks-direct',
      host: source.kind.name,
      pathSegments: [source.id, ...segments],
      queryParameters: {'v': version.toString()},
    );
  }

  Uri identity(LibrarySource source) => Uri(
    scheme: 'fbooks-${source.kind.name}',
    host: 'source',
    pathSegments: [
      source.id,
      ...checkedFileEndpoint(
        source.kind,
        source.endpoint!,
      ).pathSegments.where((s) => s.isNotEmpty),
      ...segments,
    ],
  );
}

class RemoteFileLogin {
  RemoteFileLogin(this.user, this.password) {
    if (user.trim().isEmpty ||
        password.isEmpty ||
        user.contains('\x00') ||
        password.contains('\x00')) {
      throw const FormatException('Account required');
    }
  }
  final String user;
  final String password;
}

enum RemoteFileFailure {
  credentials,
  unavailable,
  changed,
  invalidFile,
  space,
  duplicate,
}

abstract interface class RemoteRangeClient implements RemoteFileClient {
  Future<Uint8List> readRange(
    Uri endpoint,
    RemoteFileLogin login,
    RemoteFileEntry entry,
    int offset,
    int length,
    MansouImportCancellation cancellation,
  );
}

/// 只在同一次开书中复用，绑定端点、账号和文件版本。
typedef RemoteRangeConnection = ({
  Future<Uint8List> Function(int, int, MansouImportCancellation) read,
  Future<void> Function() close,
});

abstract interface class PersistentRangeClient implements RemoteRangeClient {
  Future<RemoteRangeConnection> connectRanges(
    Uri endpoint,
    RemoteFileLogin login,
    RemoteFileEntry entry,
  );
}

abstract interface class RemoteFileClient {
  Future<List<RemoteFileEntry>> list(
    Uri endpoint,
    RemoteFileLogin login,
    List<String> directory,
    MansouImportCancellation cancellation,
  );
  Future<void> download(
    Uri endpoint,
    RemoteFileLogin login,
    RemoteFileEntry entry,
    String destination,
    MansouImportCancellation cancellation,
    void Function(int) progress,
  );
}

class RemoteFileSources {
  RemoteFileSources(
    this.repository,
    this.credentials,
    this.client, {
    required this.kind,
  });
  final LibrarySourceKind kind;
  final LibrarySourceRepository repository;
  final MansouTokenRepository credentials;
  final RemoteFileClient client;

  Future<RemoteFileLogin> login(LibrarySource source) async {
    if (source.kind != kind) throw RemoteFileFailure.credentials;
    final value = await credentials.load(source.id);
    if (value == null) throw RemoteFileFailure.credentials;
    final data = jsonDecode(value) as Map<String, dynamic>;
    if (data['endpoint'] !=
        checkedFileEndpoint(kind, source.endpoint!).toString()) {
      throw RemoteFileFailure.credentials;
    }
    return RemoteFileLogin(data['user'] as String, data['password'] as String);
  }

  Future<List<RemoteFileEntry>> browse(
    LibrarySource source,
    List<String> path,
    MansouImportCancellation token,
  ) async {
    final account = await login(source);
    token.check();
    return client.list(source.endpoint!, account, path, token);
  }

  Future<LibrarySource> save(
    Uri endpoint,
    RemoteFileLogin account,
    String name, {
    LibrarySource? previous,
  }) async {
    checkedFileEndpoint(kind, endpoint);
    if (kind == LibrarySourceKind.webdav && account.user.contains(':')) {
      throw RemoteFileFailure.credentials;
    }
    final all = await repository.listSources();
    if (previous != null &&
        (previous.kind != kind ||
            previous.endpoint?.port != endpoint.port ||
            previous.endpoint?.host != endpoint.host ||
            previous.endpoint?.path != endpoint.path ||
            !all.any(
              (s) =>
                  s.id == previous.id &&
                  s.endpoint == previous.endpoint &&
                  s.kind == previous.kind,
            ))) {
      throw RemoteFileFailure.changed;
    }
    if (all.any(
      (s) =>
          s.kind == kind &&
          s.endpoint?.port == endpoint.port &&
          s.id != previous?.id &&
          s.endpoint?.host == endpoint.host &&
          s.endpoint?.path == endpoint.path,
    )) {
      throw RemoteFileFailure.duplicate;
    }
    final source = LibrarySource(
      id: previous?.id ?? '${kind.name}:${const Uuid().v4()}',
      kind: kind,
      endpoint: endpoint,
      name: name.trim().isEmpty
          ? (kind == LibrarySourceKind.webdav
                ? endpoint.toString()
                : '${endpoint.host} / ${endpoint.pathSegments.single}')
          : name.trim(),
    );
    await _change(
      source,
      jsonEncode({
        'endpoint': endpoint.toString(),
        'user': account.user,
        'password': account.password,
      }),
    );
    return source;
  }

  Future<void> remove(LibrarySource source) async {
    if (source.kind != kind) throw RemoteFileFailure.changed;
    await _change(source, null);
  }

  Future<void> _change(LibrarySource source, String? next) async {
    final old = await credentials.load(source.id);
    await credentials.save(source.id, next);
    try {
      if (next == null) {
        await repository.delete(source.id);
      } else {
        await repository.save(source);
      }
    } catch (_) {
      await credentials.save(source.id, old);
      rethrow;
    }
  }
}
