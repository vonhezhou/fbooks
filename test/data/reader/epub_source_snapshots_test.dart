import 'dart:io';
import 'dart:async';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:fbooks/data/reader/epub_source_snapshots.dart';
import 'package:fbooks/data/reader/flow_conversion_cache_guard.dart';
import 'package:fbooks/domain/reading/converted_flow_book.dart';
import 'package:flutter_test/flutter_test.dart';

class _FailingFile implements File {
  _FailingFile(this.real, this.onClosed);
  final File real;
  final void Function() onClosed;

  @override
  Future<RandomAccessFile> open({FileMode mode = FileMode.read}) async =>
      _FailingOutput(await real.open(mode: mode), onClosed);

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _FailingOutput implements RandomAccessFile {
  _FailingOutput(this.real, this.onClosed);
  final RandomAccessFile real;
  final void Function() onClosed;

  @override
  Future<RandomAccessFile> writeFrom(
    List<int> buffer, [
    int start = 0,
    int? end,
  ]) async {
    final limit = end ?? buffer.length;
    await real.writeFrom(buffer, start, start + (limit - start) ~/ 2);
    throw const FileSystemException('Injected partial disk write failure');
  }

  @override
  Future<void> close() async {
    await real.close();
    onClosed();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  late Directory directory;
  late Directory root;
  late File source;
  late Uint8List bytes;
  late String digest;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp(
      'fbooks-input-snapshots-',
    );
    addTearDown(() => directory.delete(recursive: true));
    root = Directory('${directory.path}/inputs');
    source = File('${directory.path}/original.epub');
    bytes = Uint8List.fromList(List.generate(256 * 1024, (i) => i % 251));
    await source.writeAsBytes(bytes);
    digest = sha256.convert(bytes).toString();
  });

  Future<void> expectReleased() async {
    if (!await root.exists()) return;
    expect(
      await root
          .list()
          .where(
            (entry) =>
                entry.path.contains('/.input-') ||
                entry.path.contains('/.lease-'),
          )
          .toList(),
      isEmpty,
    );
  }

  test('disk input remains fixed when original changes and idle lease blocks reclamation', () async {
    final store = EpubSourceSnapshots(root);
    final value = await store.use(source, digest, () {}, (snapshot) async {
      expect(snapshot.uri, isNot(source.uri));
      expect(await snapshot.readAsBytes(), bytes);
      expect(
        await FlowConversionCacheGuard(root).maintain(() async {
          fail('Active input must not be reclaimed');
        }),
        isFalse,
      );
      await source.writeAsString('Changed original after snapshot');
      expect(await snapshot.readAsBytes(), bytes);
      return 42;
    });
    expect(value, 42);
    expect(await source.readAsString(), 'Changed original after snapshot');
    await expectReleased();
  });

  test(
    'changed digest rejects consumer and removes partial snapshot',
    () async {
      var consumed = false;
      final store = EpubSourceSnapshots(root);
      await expectLater(
        store.use(source, '0' * 64, () {}, (_) async {
          consumed = true;
        }),
        throwsFormatException,
      );
      expect(consumed, isFalse);
      expect(await source.readAsBytes(), bytes);
      await expectReleased();
      await store.use(source, digest, () {}, (_) async {});
      await expectReleased();
    },
  );

  test(
    'cancellation after copy starts prevents consumer and releases input',
    () async {
      void check() {
        if (!root.existsSync()) return;
        for (final entry
            in root.listSync(followLinks: false).whereType<Directory>()) {
          final input = File('${entry.path}/source.epub');
          if (input.existsSync() && input.lengthSync() > 0) {
            throw const FlowConversionCancelled();
          }
        }
      }

      var consumed = false;
      await expectLater(
        EpubSourceSnapshots(root).use(source, digest, check, (_) async {
          consumed = true;
        }),
        throwsA(isA<FlowConversionCancelled>()),
      );
      expect(consumed, isFalse);
      expect(await source.readAsBytes(), bytes);
      await expectReleased();
    },
  );

  test(
    'consumer failure cleans input and does not prevent the next conversion',
    () async {
      final store = EpubSourceSnapshots(root);
      final failure = StateError('Conversion failed');
      await expectLater(
        store.use<void>(source, digest, () {}, (_) async {
          throw failure;
        }),
        throwsA(same(failure)),
      );
      await expectReleased();
      await store.use(source, digest, () {}, (snapshot) async {
        expect(await snapshot.readAsBytes(), bytes);
      });
      await expectReleased();
    },
  );

  test(
    'partial disk write failure closes output and removes partial input',
    () async {
      final parent = Zone.current;
      var closed = false;
      await expectLater(
        IOOverrides.runZoned(
          () => EpubSourceSnapshots(root).use(source, digest, () {}, (_) async {
            fail('Partially copied input reached consumer');
          }),
          createFile: (name) {
            final real = parent.run(() => File(name));
            return name.endsWith('/source.epub')
                ? _FailingFile(real, () => closed = true)
                : real;
          },
        ),
        throwsA(
          isA<FileSystemException>().having(
            (error) => error.message,
            'failure',
            'Injected partial disk write failure',
          ),
        ),
      );
      expect(closed, isTrue);
      expect(await source.readAsBytes(), bytes);
      await expectReleased();
    },
  );

  test('oversized source is refused without creating an input cache', () async {
    final handle = await source.open(mode: FileMode.write);
    await handle.truncate(EpubFlowConverter.maxArchiveBytes + 1);
    await handle.close();
    await expectLater(
      EpubSourceSnapshots(root).use(source, digest, () {}, (_) async {
        fail('Oversized input must not be consumed');
      }),
      throwsFormatException,
    );
    expect(await root.exists(), isFalse);
    expect(await source.length(), EpubFlowConverter.maxArchiveBytes + 1);
  });

  test('legacy handle preserves its input range without widening the conversion budget', () async {
    final output = await source.open(mode: FileMode.write);
    await output.truncate(EpubFlowConverter.maxArchiveBytes + 1);
    await output.close();
    final store = EpubSourceSnapshots(root);
    await expectLater(store.open(source), throwsFormatException);
    expect(await root.exists(), isFalse);
    final snapshot = await store.open(source, maxArchiveBytes: null);
    expect(await snapshot.file.length(), await source.length());
    expect(
      (await sha256.bind(snapshot.file.openRead()).first).toString(),
      snapshot.digest,
    );
    expect(
      await FlowConversionCacheGuard(root).maintain(() async {
        fail('Live legacy input must remain protected');
      }),
      isFalse,
    );
    final closing = snapshot.close();
    expect(identical(closing, snapshot.close()), isTrue);
    await closing;
    await expectReleased();
  });

  test('grace period preserves fresh input and active leases protect all old snapshots', () async {
    final now = DateTime.now();
    final current = EpubSourceSnapshots(root, now: () => now);
    final future = EpubSourceSnapshots(
      root,
      now: () => now.add(const Duration(days: 9)),
    );
    await root.create();
    final orphan = await root.createTemp('.input-');
    await File('${orphan.path}/source.epub').writeAsString('Crashed input');
    final unknown = await Directory('${root.path}/keep-me').create();
    await current.use(source, digest, () {}, (outer) async {
      expect(await orphan.exists(), isTrue);
      await future.use(source, digest, () {}, (_) async {
        expect(await outer.exists(), isTrue);
        expect(await orphan.exists(), isTrue);
      });
      expect(await outer.exists(), isTrue);
    });
    await future.use(source, digest, () {}, (_) async {
      expect(await orphan.exists(), isFalse);
      expect(await unknown.exists(), isTrue);
    });
    await expectReleased();
  });

  test('symbolic link root is rejected without writing through it', () async {
    final target = await Directory('${directory.path}/target').create();
    await Link(root.path).create(target.path);
    await expectLater(
      EpubSourceSnapshots(root).use(source, digest, () {}, (_) async {
        fail('Linked input root must not be used');
      }),
      throwsFormatException,
    );
    expect(await target.list().toList(), isEmpty);
  });
}
