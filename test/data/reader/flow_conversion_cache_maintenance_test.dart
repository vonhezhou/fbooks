import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fbooks/data/reader/local_flow_conversion_artifacts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;

import '../../support/converted_flow_fixture.dart';

void main() {
  late Directory root;
  final future = DateTime.now().add(const Duration(days: 30));
  setUp(() async {
    root = await Directory.systemTemp.createTemp('fbooks-cache-maintenance-');
    addTearDown(() => root.delete(recursive: true));
  });
  Future<bool> prune({
    Set<String> books = const {'book'},
    String version = 'test-1',
    DateTime? now,
  }) => LocalFlowConversionArtifacts(root).prune(
    publicationIds: books,
    converterVersion: version,
    profileVersion: 1,
    now: now ?? future,
  );
  Future<Directory> keyDirectory() async =>
      (await root
                  .list()
                  .where(
                    (entry) =>
                        entry is Directory &&
                        !path.basename(entry.path).startsWith('.'),
                  )
                  .toList())
              .single
          as Directory;

  test('maintenance retains the current head and collects old snapshots and crash output', () async {
    final artifact = await convertedFlowFixture();
    final store = LocalFlowConversionArtifacts(root);
    await store.publish(artifact);
    await store.publish(artifact);
    final key = await keyDirectory();
    await Directory('${key.path}/.stage-Abc123').create();
    await File('${key.path}/.head-Abc123').writeAsString('unfinished');
    await File('${key.path}/user-owned.txt').writeAsString('keep');
    final unknown = await Directory('${root.path}/unknown').create();
    await File('${unknown.path}/keep').writeAsString('keep');
    expect(await prune(), isTrue);
    expect(await store.load(artifact.key), isNotNull);
    final names = await key
        .list()
        .map((entry) => path.basename(entry.path))
        .toList();
    expect(
      names.where(
        (name) => name.startsWith('.stage-') || name.startsWith('.head-'),
      ),
      isEmpty,
    );
    expect(names.length, 3); // 当前 head、快照与不属于仓储协议的文件。
    expect(await File('${unknown.path}/keep').readAsString(), 'keep');
  });

  test('superseded source digest is reclaimed while the latest revision remains readable', () async {
    final older = await convertedFlowFixture();
    final newer = await convertedFlowFixture(
      first: '<body><p>Revised source</p></body>',
    );
    final store = LocalFlowConversionArtifacts(root);
    await store.publish(older);
    final oldDirectory = await keyDirectory();
    await File('${oldDirectory.path}/head').setLastModified(DateTime(2000));
    await store.publish(newer);
    expect(await prune(), isTrue);
    expect(await store.load(older.key), isNull);
    expect(await store.load(newer.key), isNotNull);
  });

  test(
    'malformed identity preserves its head while allowing a later rebuild',
    () async {
      final artifact = await convertedFlowFixture();
      final store = LocalFlowConversionArtifacts(root);
      await store.publish(artifact);
      final key = await keyDirectory();
      final head = await File('${key.path}/head').readAsString();
      await File('${key.path}/$head/manifest.json')
          .writeAsString('{"key":false}');
      await prune(books: {});
      expect(await Directory('${key.path}/$head').exists(), isTrue);
      expect(await store.load(artifact.key), isNull);
      await store.publish(artifact);
      expect(await store.load(artifact.key), isNotNull);
    },
  );

  test(
    'removed assets are reclaimed even while publication metadata remains',
    () async {
      final artifact = await convertedFlowFixture();
      final store = LocalFlowConversionArtifacts(root);
      await store.publish(artifact);
      await store.prune(
        publicationIds: {'book'},
        assetIds: {
          'book': {'replacement'},
        },
        converterVersion: 'test-1',
        profileVersion: 1,
        now: future,
      );
      expect(await store.load(artifact.key), isNull);
    },
  );

  test('grace period protects recently published retired entries', () async {
    final artifact = await convertedFlowFixture();
    final store = LocalFlowConversionArtifacts(root);
    await store.publish(artifact);
    await prune(books: {}, now: DateTime.now());
    expect(await store.load(artifact.key), isNotNull);
    await prune(books: {});
    expect(await store.load(artifact.key), isNull);
    await store.publish(artifact);
    expect(await store.load(artifact.key), isNotNull);
  });

  test(
    'converter and profile changes retire old artifacts after grace',
    () async {
      final artifact = await convertedFlowFixture();
      final store = LocalFlowConversionArtifacts(root);
      await store.publish(artifact);
      await prune(version: 'test-2');
      expect(await store.load(artifact.key), isNull);
      final profile = await convertedFlowFixture(profileVersion: 2);
      await store.publish(profile);
      await prune();
      expect(await store.load(profile.key), isNull);
    },
  );

  test(
    'invalid pointers and unrelated symlinks cannot redirect maintenance',
    () async {
      final artifact = await convertedFlowFixture();
      final store = LocalFlowConversionArtifacts(root);
      await store.publish(artifact);
      final key = await keyDirectory();
      await File('${key.path}/head').writeAsString('../outside');
      final outside = await Directory.systemTemp.createTemp(
        'fbooks-cache-outside-',
      );
      addTearDown(() => outside.delete(recursive: true));
      await File('${outside.path}/keep').writeAsString('keep');
      await Link('${key.path}/.stage-Link12').create(outside.path);
      await Link('${root.path}/${'a' * 64}').create(outside.path);
      expect(await prune(), isTrue);
      expect(await File('${outside.path}/keep').readAsString(), 'keep');
      expect(await Link('${key.path}/.stage-Link12').exists(), isTrue);
      expect(await store.load(artifact.key), isNull);
      await store.publish(artifact);
      expect(await store.load(artifact.key), isNotNull);
    },
  );

  test('in-flight publication across repository instances prevents cleanup without blocking readers', () async {
    final artifact = await convertedFlowFixture();
    final store = LocalFlowConversionArtifacts(root);
    await store.publish(artifact);
    final staged = Completer<void>();
    final release = Completer<void>();
    final publishing = LocalFlowConversionArtifacts(
      root,
      write: (file, bytes) async {
        await file.writeAsBytes(bytes);
        if (file.path.endsWith('manifest.json')) {
          staged.complete();
          await release.future;
        }
      },
    ).publish(artifact);
    await staged.future;
    try {
      expect(await prune(books: {}), isFalse);
      expect(await store.load(artifact.key), isNotNull);
    } finally {
      release.complete();
      await publishing;
    }
    expect(await prune(books: {}), isTrue);
    expect(await store.load(artifact.key), isNull);
  });

  test(
    'other process lease blocks cleanup and a crashed lease is reclaimed',
    () async {
      final artifact = await convertedFlowFixture();
      final store = LocalFlowConversionArtifacts(root);
      await store.publish(artifact);
      final process = await Process.start('dart', [
        'test/support/flow_cache_lease_process.dart',
        root.path,
      ]);
      final errors = process.stderr.transform(utf8.decoder).join();
      final output = process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter());
      try {
        expect(await output.first, 'ready');
        expect(await prune(books: {}), isFalse);
      } finally {
        process.kill();
        await process.exitCode;
      }
      expect(await errors, isEmpty);
      expect(await prune(books: {}), isTrue);
      expect(await store.load(artifact.key), isNull);
      expect(
        await root
            .list()
            .where((entry) => path.basename(entry.path).startsWith('.lease-'))
            .toList(),
        isEmpty,
      );
    },
  );
}
