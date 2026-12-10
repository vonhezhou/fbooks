import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:fbooks/data/reader/epub_source_snapshots.dart';
import 'package:fbooks/data/reader/reader_sha256.dart';

// 同一契约分别在宿主单测与 Android Release 探针运行；真机必须拒绝纯 Dart 回退。
Future<int> verifyReaderSha256({
  bool requireNative = false,
  void Function(String)? onStep,
}) async {
  onStep?.call('initializing');
  final hash = readerSha256(nativeEligible: true);
  void check(bool value, String message) {
    if (!value) throw StateError(message);
  }

  check(
    !requireNative || !identical(hash, sha256),
    'Native SHA-256 unavailable',
  );
  onStep?.call('byte-boundaries');
  var cases = 0;
  for (final length in [
    0,
    3,
    55,
    56,
    63,
    64,
    65,
    65535,
    65536,
    65537,
    1048593,
  ]) {
    final bytes = Uint8List.fromList(
      List.generate(length, (i) => (i * 73 + 129) & 255),
    );
    final expected = sha256.convert(bytes);
    check(hash.convert(bytes) == expected, 'One-shot SHA-256: $length');
    final result = _Results();
    final sink = hash.startChunkedConversion(result);
    for (var offset = 0; offset < length; offset += 997) {
      final end = offset + 997 < length ? offset + 997 : length;
      sink.addSlice(bytes, offset, end, false);
    }
    sink.close();
    sink.close();
    check(
      result.values.length == 1 && result.values.single == expected,
      'Chunked SHA-256: $length',
    );
    check(result.closed, 'Output not closed');
    var rejected = false;
    try {
      sink.add([1]);
    } on StateError {
      rejected = true;
    }
    check(rejected, 'Closed digest accepted input');
    cases++;
  }
  check(
    hash.convert([97, 98, 99]).toString() ==
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    'NIST abc',
  );
  onStep?.call('interleaved');
  final first = _Results(), second = _Results();
  final a = hash.startChunkedConversion(first),
      b = hash.startChunkedConversion(second);
  final bytes = Uint8List.fromList(List.generate(70001, (i) => i & 255));
  a.add(bytes);
  b.add([255, 128]);
  a.add([42]);
  b.add(bytes);
  b.close();
  a.close();
  check(
    first.values.single == sha256.convert([...bytes, 42]),
    'Interleaved first',
  );
  check(
    second.values.single == sha256.convert([255, 128, ...bytes]),
    'Interleaved second',
  );
  cases++;
  onStep?.call('stream-error');
  final error = StateError('injected stream error');
  final source = StreamController<List<int>>();
  final received = <Digest>[];
  final completed = Completer<void>();
  Object? observed;
  hash
      .bind(source.stream)
      .listen(
        received.add,
        onError: (Object e) {
          observed = e;
        },
        onDone: completed.complete,
      );
  source.add(bytes);
  source.addError(error);
  await source.close();
  await completed.future;
  check(
    identical(observed, error) && (identical(hash, sha256) || received.isEmpty),
    'Stream error published partial digest',
  );
  cases++;
  onStep?.call('stream-cancel');
  var sourceCancelled = false;
  final cancellable = StreamController<List<int>>(
    onCancel: () {
      sourceCancelled = true;
    },
  );
  final cancelledValues = <Digest>[];
  final subscription = hash
      .bind(cancellable.stream)
      .listen(cancelledValues.add);
  cancellable.add(bytes);
  await Future<void>.delayed(Duration.zero);
  await subscription.cancel();
  await cancellable.close();
  check(
    sourceCancelled && cancelledValues.isEmpty,
    'Cancellation published a digest or retained input',
  );
  check(
    hash.convert(bytes) == sha256.convert(bytes),
    'Digest poisoned after cancellation',
  );
  cases++;
  onStep?.call('output-error');
  final outputFailure = StateError('injected output failure');
  final bad = hash.startChunkedConversion(_ThrowingResult(outputFailure));
  bad.add(bytes);
  Object? caught;
  try {
    bad.close();
  } catch (e) {
    caught = e;
  }
  bad.close();
  check(identical(caught, outputFailure), 'Output error changed');
  check(
    hash.convert(bytes) == sha256.convert(bytes),
    'Digest poisoned after output failure',
  );
  cases++;
  onStep?.call('source-snapshots');
  final root = await Directory.systemTemp.createTemp('reader-sha-contract-');
  try {
    final sourceFile = File('${root.path}/original.epub');
    final large = Uint8List.fromList(
      List.generate(1048593, (i) => (i * 73) & 255),
    );
    await sourceFile.writeAsBytes(large);
    final snapshots = EpubSourceSnapshots(Directory('${root.path}/snapshots'));
    final digest = sha256.convert(large).toString();
    await snapshots.use(sourceFile, digest, () {}, (copy) async {
      check(
        sha256.convert(await copy.readAsBytes()).toString() == digest,
        'Snapshot mismatch',
      );
    });
    Object? mismatch;
    try {
      await snapshots.use(sourceFile, '0' * 64, () {}, (_) async {
        throw StateError('Mismatch reached consumer');
      });
    } catch (e) {
      mismatch = e;
    }
    check(mismatch is FormatException, 'Wrong original digest accepted');
    final cancelled = StateError('injected cancellation');
    var checks = 0;
    Object? cancellation;
    try {
      await snapshots.use(
        sourceFile,
        digest,
        () {
          if (++checks == 4) throw cancelled;
        },
        (_) async {
          throw StateError('Cancelled snapshot reached consumer');
        },
      );
    } catch (e) {
      cancellation = e;
    }
    check(identical(cancellation, cancelled), 'Snapshot cancellation changed');
    await snapshots.use(sourceFile, digest, () {}, (_) async {});
    check(
      sha256.convert(await sourceFile.readAsBytes()).toString() == digest,
      'Original changed',
    );
    check(
      (await Directory(
        '${root.path}/snapshots',
      ).list().toList()).whereType<Directory>().isEmpty,
      'Input snapshot leaked',
    );
    cases += 3;
  } finally {
    await root.delete(recursive: true);
  }
  return cases;
}

class _Results implements Sink<Digest> {
  final values = <Digest>[];
  bool closed = false;
  @override
  void add(Digest value) => values.add(value);
  @override
  void close() => closed = true;
}

class _ThrowingResult implements Sink<Digest> {
  _ThrowingResult(this.error);
  final Object error;
  @override
  void add(Digest value) => throw error;
  @override
  void close() {}
}
