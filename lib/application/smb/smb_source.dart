import 'dart:convert';

import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_token_repository.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/library/library_source_repository.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:uuid/uuid.dart';

bool validSmbSegment(String value) =>
    value.isNotEmpty &&
    !value.endsWith('.') &&
    !value.endsWith(' ') &&
    !RegExp(r'[\x00-\x1f\\/:*?"<>|]').hasMatch(value);

bool supportedSmbFile(String name) {
  if (!validSmbSegment(name)) return false;
  final format = PublicationFormatDetector.fromFileName(name);
  return format != null &&
      format != PublicationFormat.html &&
      format != PublicationFormat.markdown;
}

Uri smbEndpoint(String host, String share, {required bool signedOnly}) {
  if (!RegExp(r'^[a-zA-Z0-9_-]+(?:\.[a-zA-Z0-9_-]+)*$').hasMatch(host) ||
      !validSmbSegment(share)) {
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

class SmbEntry {
  SmbEntry(List<String> segments, {this.size, this.modified, this.fileId})
    : segments = List.unmodifiable(segments) {
    if (segments.isEmpty || !segments.every(validSmbSegment)) {
      throw const FormatException('Invalid SMB path');
    }
  }
  final List<String> segments;
  final int? size;
  final DateTime? modified;
  final int? fileId;
  String get name => segments.last;
  bool get directory => size == null;
  String get path => segments.join('/');
  Uri identity(LibrarySource source) => Uri(
    scheme: 'fbooks-smb',
    host: 'source',
    pathSegments: [
      source.id,
      checkedSmbEndpoint(source.endpoint!).pathSegments.single,
      ...segments,
    ],
  );
}

class SmbLogin {
  SmbLogin(this.user, this.password) {
    if (user.trim().isEmpty ||
        password.isEmpty ||
        user.contains('\x00') ||
        password.contains('\x00')) {
      throw const FormatException('SMB account required');
    }
  }
  final String user;
  final String password;
}

enum SmbFailure {
  credentials,
  unavailable,
  changed,
  invalidFile,
  space,
  duplicate,
}

abstract interface class SmbClient {
  Future<List<SmbEntry>> list(
    Uri endpoint,
    SmbLogin login,
    List<String> directory,
    MansouImportCancellation cancellation,
  );
  Future<void> download(
    Uri endpoint,
    SmbLogin login,
    SmbEntry entry,
    String destination,
    MansouImportCancellation cancellation,
    void Function(int) progress,
  );
}

class SmbSources {
  SmbSources(this.repository, this.credentials, this.client);
  final LibrarySourceRepository repository;
  final MansouTokenRepository credentials;
  final SmbClient client;

  Future<SmbLogin> login(LibrarySource source) async {
    if (source.kind != LibrarySourceKind.smb) throw SmbFailure.credentials;
    final value = await credentials.load(source.id);
    if (value == null) throw SmbFailure.credentials;
    final data = jsonDecode(value) as Map<String, dynamic>;
    if (data['endpoint'] != checkedSmbEndpoint(source.endpoint!).toString()) {
      throw SmbFailure.credentials;
    }
    return SmbLogin(data['user'] as String, data['password'] as String);
  }

  Future<List<SmbEntry>> browse(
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
    SmbLogin account,
    String name, {
    LibrarySource? previous,
  }) async {
    checkedSmbEndpoint(endpoint);
    final all = await repository.listSources();
    if (previous != null &&
        (previous.kind != LibrarySourceKind.smb ||
            previous.endpoint?.host != endpoint.host ||
            previous.endpoint?.path != endpoint.path ||
            !all.any(
              (s) =>
                  s.id == previous.id &&
                  s.endpoint == previous.endpoint &&
                  s.kind == previous.kind,
            ))) {
      throw SmbFailure.changed;
    }
    if (all.any(
      (s) =>
          s.kind == LibrarySourceKind.smb &&
          s.id != previous?.id &&
          s.endpoint?.host == endpoint.host &&
          s.endpoint?.path == endpoint.path,
    )) {
      throw SmbFailure.duplicate;
    }
    final source = LibrarySource(
      id: previous?.id ?? 'smb:${const Uuid().v4()}',
      kind: LibrarySourceKind.smb,
      endpoint: endpoint,
      name: name.trim().isEmpty
          ? '${endpoint.host} / ${endpoint.pathSegments.single}'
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
    if (source.kind != LibrarySourceKind.smb) throw SmbFailure.changed;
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
