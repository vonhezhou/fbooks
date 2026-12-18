import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fbooks/application/backup/library_backup.dart';
import 'package:fbooks/application/backup/remote_backup.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/data/backup/backup_cipher.dart';
import 'package:fbooks/data/webdav/webdav_backup.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const pass = 'example-only-2026';
  final login = RemoteFileLogin('user', 'server-password');
  final target = BackupTarget(
    'https://example.invalid/backups/',
    login,
    'test',
  );
  late Directory dir;
  late File file;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('backup-cipher-');
    addTearDown(() => dir.delete(recursive: true));
    file = File('${dir.path}/original.zip');
  });

  test('oversized local archive never reaches the network', () async {
    final out = await file.open(mode: FileMode.write);
    await out.truncate(BackupCipher.limit);
    await out.close();
    final transfer = WebdavBackup(MockClient((_) => fail('network')));
    await expectLater(
      transfer.upload(target, pass, file.uri),
      throwsA(BackupFailure.tooLarge),
    );
  });

  test('different read-back bytes are not confirmed or replayed', () async {
    await file.writeAsString('sensitive');
    final methods = <String>[];
    late Uint8List stored;
    final transfer = WebdavBackup(
      MockClient((request) async {
        methods.add(request.method);
        if (request.method == 'PUT') {
          stored = Uint8List.fromList(request.bodyBytes)..[38] ^= 1;
          return http.Response('', 201);
        }
        return http.Response.bytes(stored, 200);
      }),
    );
    await expectLater(
      transfer.upload(target, pass, file.uri),
      throwsA(BackupFailure.unconfirmed),
    );
    expect(methods, ['PUT', 'GET']);
  });

  test(
    'v1 reads an independent libsodium Argon2id and ChaCha20-Poly1305 vector',
    () async {
      // libsodium: salt 00..0f, nonce 00..0b, payload 00..81, AAD 文件头与完整文件名。
      final bytes = base64Decode(
        'RkJLU0RBVjEAAQIDBAUGBwgJCgsMDQ4PAAECAwQFBgcICQoLZIm6u4+nDRK+2B/oF2wPM+u1lza0Hd8zrBO7AeoQqjHIk0Aj8rIm3XdssopG7al6XVfgeL4FR/Q5Hbg9nayFwovlf0TWCu2qsfr5t/DwIDZnuWNGT7K90IrKq0RlCzWqvIJyJR8VoSnyoPacNHShSGOEj9+VFbu0eklYV9FE163SU/8ifQgnG0kGVFK1xG2ZBcQ=',
      );
      await BackupCipher.decrypt(bytes, file.uri, target.filename, pass);
      expect(await file.readAsBytes(), List.generate(130, (i) => i));
    },
  );

  test(
    'wrong password, rename, tampering and truncation never write plaintext',
    () async {
      await file.writeAsString('private notes');
      final bytes = await BackupCipher.encrypt(file.uri, target.filename, pass);
      expect(
        await BackupCipher.encrypt(file.uri, target.filename, pass),
        isNot(equals(bytes)),
      );
      final output = File('${dir.path}/out');
      for (final (data, name, password) in [
        (bytes, target.filename, 'wrong'),
        (bytes, 'other.bin', pass),
        (Uint8List.fromList(bytes)..[36] ^= 1, target.filename, pass),
        (bytes.sublist(0, bytes.length - 1), target.filename, pass),
        (Uint8List.fromList(bytes)..[0] = 0, target.filename, pass),
      ]) {
        await expectLater(
          BackupCipher.decrypt(data, output.uri, name, password),
          throwsA(BackupFailure.invalid),
        );
        expect(await output.exists(), isFalse);
      }
    },
  );

  test('conditional upload lost response reads back once, decrypted ZIP exists only during preview', () async {
    final calls = <String>[];
    late Uint8List sealed;
    await file.writeAsString('private notes and paths');
    final transfer = WebdavBackup(
      MockClient((request) async {
        calls.add(request.method);
        expect(request.followRedirects, isFalse);
        expect(request.url.path, '/backups/fbooks-backup-v1-test.bin');
        if (request.method == 'PUT') {
          expect(request.headers['If-None-Match'], '*');
          sealed = request.bodyBytes;
          expect(latin1.decode(sealed), isNot(contains('private')));
          throw http.ClientException('lost');
        }
        return http.Response.bytes(sealed, 200);
      }),
      temporary: () async => dir,
    );
    await transfer.upload(target, pass, file.uri);
    expect(calls, ['PUT', 'GET']);
    late File plain;
    await expectLater(
      transfer.preview(target, pass, (uri) async {
        plain = File.fromUri(uri);
        expect(await plain.readAsString(), 'private notes and paths');
        throw const FormatException();
      }),
      throwsA(BackupFailure.invalid),
    );
    expect(await plain.exists(), isFalse);
  });

  test('reject redirects and missing records before inspecting', () async {
    for (final (status, error) in [
      (301, BackupFailure.unavailable),
      (401, BackupFailure.credentials),
      (404, BackupFailure.missing),
    ]) {
      final transfer = WebdavBackup(
        MockClient((r) async => http.Response('', status)),
      );
      await expectLater(
        transfer.preview(target, pass, (_) => fail('preview')),
        throwsA(error),
      );
    }
  });

  test(
    'reject unsafe identifiers and overlapping directories before export',
    () async {
      for (final id in ['..', 'a/b', 'a?b', '', 'z' * 49]) {
        expect(
          () => BackupTarget('https://example.invalid/b/', login, id),
          throwsA(BackupFailure.input),
        );
      }
      final library = _Library(file.uri);
      final transfer = WebdavBackup(MockClient((_) => fail('network')));
      for (final path in ['backups/', 'backups/child/', '']) {
        final service = RemoteBackup(
          library,
          transfer,
          () async => [Uri.parse('https://example.invalid/$path')],
        );
        await expectLater(
          service.upload(target, pass),
          throwsA(BackupFailure.directory),
        );
      }
      final service = RemoteBackup(library, transfer, () async => []);
      for (final password in [login.password, 'short']) {
        await expectLater(
          service.upload(target, password),
          throwsA(BackupFailure.input),
        );
      }
      expect(library.exports, 0);
    },
  );

  test('duplicate name rejects overwrite and releases local export', () async {
    await file.writeAsString('synthetic metadata');
    final library = _Library(file.uri);
    final transfer = WebdavBackup(
      MockClient((r) async => http.Response('', 412)),
    );
    await expectLater(
      RemoteBackup(library, transfer, () async => []).upload(target, pass),
      throwsA(BackupFailure.exists),
    );
    expect(library.exports, 1);
    expect(await file.exists(), isFalse);
  });
}

class _Library implements LibraryBackup {
  _Library(this.uri);
  final Uri uri;
  int exports = 0;
  @override
  Future<Uri> create({required bool includeBooks}) async {
    expect(includeBooks, isFalse);
    exports++;
    return uri;
  }

  @override
  Future<void> discardExport(Uri archive) async {
    await File.fromUri(archive).delete();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
