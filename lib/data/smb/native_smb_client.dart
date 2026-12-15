import 'dart:io';
import 'dart:typed_data';

import 'package:dart_smb2/dart_smb2.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';

class NativeSmbClient implements PersistentRangeClient {
  Future<Smb2Pool> _connect(Uri endpoint, RemoteFileLogin login) async {
    checkedSmbEndpoint(endpoint);
    final signed = endpoint.scheme == 'smb+signed';
    try {
      return await Smb2Pool.connect(
        host: endpoint.host,
        share: endpoint.pathSegments.single,
        user: login.user,
        password: login.password,
        workers: 1,
        version: signed ? Smb2Version.v210 : Smb2Version.any3,
        signing: signed,
        seal: !signed,
      );
    } on Smb2Exception catch (e) {
      throw _failure(e);
    }
  }

  RemoteFileFailure _failure(Smb2Exception e) => switch (e.type) {
    Smb2ErrorType.auth ||
    Smb2ErrorType.accessDenied => RemoteFileFailure.credentials,
    Smb2ErrorType.notFound => RemoteFileFailure.changed,
    _ => RemoteFileFailure.unavailable,
  };

  Future<T> _run<T>(
    Uri endpoint,
    RemoteFileLogin login,
    MansouImportCancellation cancellation,
    Future<T> Function(Smb2Pool, Smb2CancelToken) action, {
    Smb2Pool? connection,
  }) async {
    cancellation.check();
    final token = Smb2CancelToken();
    cancellation.whenCancelled.then((_) => token.cancel());
    try {
      final pool = connection ?? await _connect(endpoint, login);
      try {
        cancellation.check();
        final result = await action(pool, token);
        cancellation.check();
        return result;
      } finally {
        if (connection == null) await pool.disconnect();
      }
    } on Smb2Exception catch (e) {
      cancellation.check();
      throw _failure(e);
    } on RemoteFileFailure {
      cancellation.check();
      rethrow;
    }
  }

  @override
  Future<RemoteRangeConnection> connectRanges(
    Uri endpoint,
    RemoteFileLogin login,
    RemoteFileEntry entry,
  ) async {
    if (!entry.stableSmb) throw RemoteFileFailure.invalidFile;
    final pool = await _connect(endpoint, login);
    return (
      read: (offset, length, cancel) =>
          _readRange(endpoint, login, entry, offset, length, cancel, pool),
      close: pool.disconnect,
    );
  }

  bool _link(Smb2Stat s) =>
      s.attributes & 0x400 != 0 || (!s.isDirectory && !s.isFile);

  Future<void> _directory(
    Smb2Pool pool,
    List<String> parts,
    Smb2CancelToken token,
  ) async {
    if (!parts.every(validRemoteSegment)) throw RemoteFileFailure.invalidFile;
    for (int i = 1; i <= parts.length; i++) {
      final stat = await pool.stat(parts.take(i).join('/'), cancelToken: token);
      if (!stat.isDirectory || _link(stat)) throw RemoteFileFailure.changed;
    }
  }

  @override
  Future<List<RemoteFileEntry>> list(
    Uri endpoint,
    RemoteFileLogin login,
    List<String> directory,
    MansouImportCancellation cancellation,
  ) => _run(endpoint, login, cancellation, (pool, token) async {
    await _directory(pool, directory, token);
    final rows = await pool.listDirectory(
      directory.join('/'),
      cancelToken: token,
    );
    final entries = <RemoteFileEntry>[
      for (final row in rows)
        if (validRemoteSegment(row.name) &&
            !_link(row.stat) &&
            (row.isDirectory || supportedRemoteFile(row.name)))
          RemoteFileEntry(
            [...directory, row.name],
            size: row.isDirectory ? null : row.size,
            modified: row.stat.modified,
            changed: row.stat.changed,
            fileId: row.stat.fileId,
          ),
    ];
    return entries..sort(
      (a, b) => a.directory == b.directory
          ? a.name.toLowerCase().compareTo(b.name.toLowerCase())
          : a.directory
          ? -1
          : 1,
    );
  });

  @override
  Future<Uint8List> readRange(
    Uri endpoint,
    RemoteFileLogin login,
    RemoteFileEntry entry,
    int offset,
    int length,
    MansouImportCancellation cancellation,
  ) async {
    return _readRange(
      endpoint,
      login,
      entry,
      offset,
      length,
      cancellation,
      null,
    );
  }

  Future<Uint8List> _readRange(
    Uri endpoint,
    RemoteFileLogin login,
    RemoteFileEntry entry,
    int offset,
    int length,
    MansouImportCancellation cancellation,
    Smb2Pool? pool,
  ) async {
    entry.checkRange(offset, length);
    if (!entry.stableSmb) throw RemoteFileFailure.invalidFile;
    return _run(endpoint, login, cancellation, (pool, token) async {
      await _directory(
        pool,
        entry.segments.sublist(0, entry.segments.length - 1),
        token,
      );
      Future<void> verify() async {
        final stat = await pool.stat(entry.path, cancelToken: token);
        if (!stat.isFile ||
            _link(stat) ||
            stat.fileId != entry.fileId ||
            stat.modified != entry.modified ||
            stat.changed != entry.changed ||
            stat.size != entry.size) {
          throw RemoteFileFailure.changed;
        }
      }

      await verify();
      final bytes = await pool.readFileRange(
        entry.path,
        offset: offset,
        length: length,
        cancelToken: token,
      );
      if (bytes.length != length) throw RemoteFileFailure.changed;
      await verify();
      return bytes;
    }, connection: pool);
  }

  @override
  Future<void> download(
    Uri endpoint,
    RemoteFileLogin login,
    RemoteFileEntry entry,
    String destination,
    MansouImportCancellation cancellation,
    void Function(int) progress,
  ) => _run(endpoint, login, cancellation, (pool, token) async {
    await _directory(
      pool,
      entry.segments.sublist(0, entry.segments.length - 1),
      token,
    );
    final before = await pool.stat(entry.path, cancelToken: token);
    if (!before.isFile ||
        _link(before) ||
        before.size != entry.size ||
        before.modified != entry.modified ||
        (entry.changed != null && before.changed != entry.changed) ||
        (entry.fileId != 0 &&
            before.fileId != 0 &&
            before.fileId != entry.fileId)) {
      throw RemoteFileFailure.changed;
    }
    var received = 0;
    final file = await File(destination).open(mode: FileMode.writeOnly);
    try {
      await for (final bytes in pool.streamFile(
        entry.path,
        chunkSize: 512 << 10,
        cancelToken: token,
      )) {
        cancellation.check();
        received += bytes.length;
        if (received > before.size) throw RemoteFileFailure.changed;
        await file.writeFrom(bytes);
        progress(received);
      }
    } finally {
      await file.close();
    }
    final after = await pool.stat(entry.path, cancelToken: token);
    if (received != before.size ||
        !after.isFile ||
        _link(after) ||
        after.size != before.size ||
        after.modified != before.modified ||
        after.changed != before.changed ||
        after.fileId != before.fileId) {
      throw RemoteFileFailure.changed;
    }
  });
}
