import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:jni/jni.dart';
import 'package:logging/logging.dart';

/// 按 [nativeEligible] 为 Android 选择系统 SHA-256，其他情况使用纯 Dart。
///
/// 原生实现初始化失败时使用纯 Dart；自检发现摘要不一致则拒绝使用。
/// 仅复用一个 64 KiB Java 缓冲，每个摘要仍有独立状态并消费完整输入。
crypto.Hash readerSha256({required bool nativeEligible}) =>
    nativeEligible && Platform.isAndroid ? _android : crypto.sha256;

final crypto.Hash _android = _resolveAndroid();
final _digestLogger = Logger('reader.flow');

crypto.Hash _resolveAndroid() {
  _AndroidSha256? hash;
  String actual;
  try {
    hash = _AndroidSha256();
    actual = hash.convert(const [97, 98, 99]).toString();
  } catch (error) {
    hash?._dispose();
    if (error is JObject) error.release();
    _digestLogger.fine(
      'EPUB native SHA-256 unavailable (${error.runtimeType}).',
    );
    return crypto.sha256;
  }
  if (actual !=
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad') {
    hash._dispose();
    throw StateError('Native SHA-256 self-check failed');
  }
  _digestLogger.fine('EPUB native SHA-256 initialized.');
  return hash;
}

class _AndroidSha256 extends crypto.Hash {
  factory _AndroidSha256() {
    final type = JClass.forName('java/security/MessageDigest');
    try {
      return _AndroidSha256._(
        type,
        type.staticMethodId(
          'getInstance',
          '(Ljava/lang/String;)Ljava/security/MessageDigest;',
        ),
        type.instanceMethodId('update', '([BII)V'),
        type.instanceMethodId('digest', '()[B'),
      );
    } catch (_) {
      type.release();
      rethrow;
    }
  }
  _AndroidSha256._(this._class, this._create, this._update, this._digest);
  final JClass _class;
  final JStaticMethodId _create;
  final JInstanceMethodId _update;
  final JInstanceMethodId _digest;
  JByteArray? _buffer;
  JByteArray get _scratch => _buffer ??= JByteArray(64 * 1024);

  void _dispose() {
    _buffer?.release();
    _class.release();
  }

  @override
  int get blockSize => 64;
  @override
  ByteConversionSink startChunkedConversion(Sink<crypto.Digest> sink) {
    final algorithm = 'SHA-256'.toJString();
    try {
      return _AndroidDigestSink(
        this,
        _create.call(_class, JObject.type, [algorithm]),
        sink,
      );
    } finally {
      algorithm.release();
    }
  }

  @override
  Stream<crypto.Digest> bind(Stream<List<int>> stream) {
    late StreamController<crypto.Digest> controller;
    StreamSubscription<List<int>>? subscription;
    _AndroidDigestSink? conversion;
    final result = _ResultSink();
    var finished = false;
    void fail(Object error, StackTrace stack) {
      if (finished) return;
      finished = true;
      conversion?._abort();
      controller.addError(error, stack);
      controller.close();
    }

    controller = StreamController<crypto.Digest>(
      onListen: () {
        try {
          conversion = startChunkedConversion(result) as _AndroidDigestSink;
          subscription = stream.listen(
            (bytes) {
              if (finished) return;
              try {
                conversion!.add(bytes);
              } catch (error, stack) {
                fail(error, stack);
              }
            },
            onError: fail,
            onDone: () {
              if (finished) return;
              try {
                conversion!.close();
                finished = true;
                controller.add(result.value!);
                controller.close();
              } catch (error, stack) {
                fail(error, stack);
              }
            },
          );
        } catch (error, stack) {
          fail(error, stack);
        }
      },
      onPause: () => subscription?.pause(),
      onResume: () => subscription?.resume(),
      onCancel: () async {
        finished = true;
        conversion?._abort();
        await subscription?.cancel();
      },
    );
    return controller.stream;
  }
}

class _AndroidDigestSink extends ByteConversionSinkBase {
  _AndroidDigestSink(this.hash, this.object, this.output);
  final _AndroidSha256 hash;
  final JObject object;
  final Sink<crypto.Digest> output;
  bool closed = false;
  @override
  void add(List<int> data) {
    if (closed) throw StateError('Digest sink is closed');
    if (data.isEmpty) return;
    try {
      // 每次 update 同步消费此缓冲；不同摘要可交错更新，不保留调用方字节。
      final buffer = hash._scratch;
      const capacity = 64 * 1024;
      for (var start = 0; start < data.length; start += capacity) {
        final count = data.length - start < capacity
            ? data.length - start
            : capacity;
        buffer.setRange(0, count, data, start);
        hash._update.call(object, jvoid.type, [
          buffer,
          JValueInt(0),
          JValueInt(count),
        ]);
      }
    } catch (_) {
      closed = true;
      object.release();
      rethrow;
    }
  }

  void _abort() {
    if (closed) return;
    closed = true;
    object.release();
  }

  @override
  void close() {
    if (closed) return;
    closed = true;
    JByteArray? result;
    try {
      final JByteArray digest = hash._digest.call(
        object,
        JByteArray.type,
        const [],
      );
      result = digest;
      if (digest.length != 32) {
        throw StateError('Invalid SHA-256 digest length');
      }
      output.add(
        crypto.Digest(Uint8List.fromList(digest.getRange(0, digest.length))),
      );
      output.close();
    } finally {
      result?.release();
      object.release();
    }
  }
}

class _ResultSink implements Sink<crypto.Digest> {
  crypto.Digest? value;
  @override
  void add(crypto.Digest data) => value = data;
  @override
  void close() {}
}
