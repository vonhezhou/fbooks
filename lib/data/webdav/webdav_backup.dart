import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fbooks/application/backup/library_backup.dart';
import 'package:fbooks/application/backup/remote_backup.dart';
import 'package:fbooks/data/backup/backup_cipher.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class WebdavBackup implements BackupTransfer {
  WebdavBackup(this.client, {this.temporary = getTemporaryDirectory});
  final http.Client client;
  final Future<Directory> Function() temporary;

  @override
  Future<void> upload(BackupTarget target, String passphrase, Uri zip) async {
    final sealed = await BackupCipher.encrypt(zip, target.filename, passphrase);
    try {
      await _request(target, body: sealed);
    } on BackupFailure catch (error) {
      // 写入响应丢失只允许读回，不重发。
      if (error != BackupFailure.unconfirmed) rethrow;
    }
    try {
      final readBack = await _request(target);
      if (!listEquals(readBack, sealed)) {
        throw BackupFailure.unconfirmed;
      }
    } on BackupFailure {
      throw BackupFailure.unconfirmed;
    }
  }

  @override
  Future<BackupRestorePlan> preview(
    BackupTarget target,
    String passphrase,
    Future<BackupRestorePlan> Function(Uri) inspect,
  ) async {
    final bytes = await _request(target);
    final dir = await (await temporary()).createTemp('fbooks-remote-');
    try {
      final file = dir.uri.resolve('verified.zip');
      await BackupCipher.decrypt(bytes, file, target.filename, passphrase);
      try {
        return await inspect(file);
      } on FormatException {
        throw BackupFailure.invalid;
      }
    } finally {
      await dir.delete(recursive: true);
    }
  }

  Future<Uint8List> _request(BackupTarget target, {Uint8List? body}) async {
    final abort = Completer<void>();
    final login = target.login;
    final request =
        http.AbortableRequest(
            body == null ? 'GET' : 'PUT',
            target.root.resolve(target.filename),
            abortTrigger: abort.future,
          )
          ..followRedirects = false
          ..headers['Authorization'] =
              'Basic ${base64Encode(utf8.encode('${login.user}:${login.password}'))}'
          ..headers['Cache-Control'] = 'no-store'
          ..headers['Accept-Encoding'] = 'identity';
    if (body != null) {
      request.headers['If-None-Match'] = '*';
      request.headers['Content-Type'] = 'application/octet-stream';
      request.bodyBytes = body;
    }
    Future<Uint8List> send() async {
      final response = await client.send(request);
      final code = response.statusCode;
      if (body != null || code != 200) {
        response.stream.listen((_) {}).cancel().ignore();
        if (code == 401 || code == 403) throw BackupFailure.credentials;
        if (code == 413) throw BackupFailure.tooLarge;
        if (code == 412) throw BackupFailure.exists;
        if (body == null && code == 404) throw BackupFailure.missing;
        if (body != null && const {200, 201, 204}.contains(code)) {
          return Uint8List(0);
        }
        if (body != null && code >= 500) throw BackupFailure.unconfirmed;
        throw BackupFailure.unavailable;
      }
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response.stream) {
        if (bytes.length + chunk.length > BackupCipher.limit) {
          throw BackupFailure.tooLarge;
        }
        bytes.add(chunk);
      }
      return bytes.takeBytes();
    }

    try {
      return await send().timeout(const Duration(minutes: 2));
    } on BackupFailure {
      rethrow;
    } on HandshakeException {
      throw BackupFailure.unavailable;
    } on Exception {
      throw body == null
          ? BackupFailure.unavailable
          : BackupFailure.unconfirmed;
    } finally {
      abort.complete();
    }
  }
}
