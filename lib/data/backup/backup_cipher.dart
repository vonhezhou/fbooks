import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:fbooks/application/backup/remote_backup.dart';
import 'package:pointycastle/export.dart';

/// v1 固定参数，远端不能控制派生成本。文件头及文件名均参与认证。
class BackupCipher {
  static const limit = 32 * 1024 * 1024;
  static const _magic = 'FBKSDAV1';
  static const _header = 8 + 16 + 12;
  static const _tag = 16;

  static Future<Uint8List> encrypt(
    Uri archive,
    String filename,
    String password,
  ) => Isolate.run(() async {
    final file = File.fromUri(archive);
    if (await file.length() > limit - _header - _tag) {
      throw BackupFailure.tooLarge;
    }
    final plain = await file.readAsBytes();
    if (plain.length > limit - _header - _tag) throw BackupFailure.tooLarge;
    final random = Random.secure();
    final header = Uint8List(_header)..setAll(0, ascii.encode(_magic));
    for (var i = 8; i < header.length; i++) {
      header[i] = random.nextInt(256);
    }
    return _process(true, header, plain, filename, password);
  });

  static Future<void> decrypt(
    Uint8List bytes,
    Uri archive,
    String filename,
    String password,
  ) => Isolate.run(() async {
    if (bytes.length > limit) throw BackupFailure.tooLarge;
    if (bytes.length <= _header + _tag ||
        String.fromCharCodes(bytes.take(8)) != _magic) {
      throw BackupFailure.invalid;
    }
    final plain = _process(
      false,
      bytes.sublist(0, _header),
      Uint8List.sublistView(bytes, _header),
      filename,
      password,
    );
    // 只有认证标签通过后才在临时目录写出明文。
    await File.fromUri(archive).writeAsBytes(plain);
  });

  static Uint8List _process(
    bool encrypt,
    Uint8List header,
    Uint8List input,
    String filename,
    String password,
  ) {
    final kdf = Argon2BytesGenerator()
      ..init(
        Argon2Parameters(
          Argon2Parameters.ARGON2_id,
          header.sublist(8, 24),
          desiredKeyLength: 32,
          memory: 19456,
          iterations: 2,
          lanes: 1,
        ),
      );
    final key = Uint8List(32);
    final secret = utf8.encode(password);
    try {
      kdf.deriveKey(secret, 0, key, 0);
      final aad = Uint8List.fromList([...header, ...ascii.encode(filename)]);
      final cipher = ChaCha20Poly1305(ChaCha7539Engine(), Poly1305())
        ..init(
          encrypt,
          AEADParameters(KeyParameter(key), 128, header.sublist(24), aad),
        );
      final offset = encrypt ? _header : 0;
      final result = Uint8List(
        offset + input.length + (encrypt ? _tag : -_tag),
      );
      if (encrypt) result.setAll(0, header);
      final n = cipher.processBytes(input, 0, input.length, result, offset);
      final tail = cipher.doFinal(result, offset + n);
      if (offset + n + tail != result.length) throw BackupFailure.invalid;
      return result;
    } on ArgumentError {
      throw BackupFailure.invalid;
    } finally {
      key.fillRange(0, key.length, 0);
      secret.fillRange(0, secret.length, 0);
    }
  }
}
