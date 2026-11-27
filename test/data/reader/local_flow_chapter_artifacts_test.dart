import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/data/reader/flow_conversion_cache_guard.dart';
import 'package:fbooks/data/reader/flow_document_codec.dart';
import 'package:fbooks/data/reader/local_flow_conversion_artifacts.dart';
import 'package:fbooks/domain/reading/converted_flow_book.dart';
import 'package:fbooks/domain/reading/flow_conversion_artifact.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;

import '../../support/minimal_font_fixture.dart';

void main() {
  late Directory root;
  late LocalFlowConversionArtifacts store;
  final key = FlowConversionKey(
    publicationId: 'book',
    assetId: 'asset',
    sourceDigest: ''.padLeft(64, 'a'),
    converterVersion: 'test-chapters-1',
    profileVersion: 1,
    documentVersion: FlowDocumentCodec.version,
  );
  List<FlowChapter> chapters([String version = 'A']) => [
    for (var i = 0; i < 4; i++)
      FlowChapter(
        index: i,
        title: 'Title $i',
        sourceKey: 'test:$i',
        text: '$version chapter $i 中文',
        blocks: [
          FlowBlock.text([FlowInline(text: '$version chapter $i 中文')]),
        ],
        embeddedFonts: [
          FlowEmbeddedFont(family: 'Shared', faces: [containerFont()]),
        ],
      ),
  ];
  FlowChapterConversionResult result(List<FlowChapter> content) =>
      FlowChapterConversionResult(
        index: ConvertedFlowBookIndex(
          document: FlowDocument(
            publicationId: 'book',
            chapters: [
              for (final chapter in content)
                FlowChapter(
                  index: chapter.index,
                  title: chapter.title,
                  text: '',
                  sourceKey: chapter.sourceKey,
                  estimatedCharacterCount: FlowTextIndex(chapter).text.length,
                ),
            ],
          ),
          canonicalTextDigests: [
            for (final chapter in content)
              sha256
                  .convert(utf8.encode(FlowTextIndex(chapter).text))
                  .toString(),
          ],
          anchors: [
            for (final _ in content)
              {
                'at': [2],
              },
          ],
          footnotes: [for (final _ in content) {}],
          chapterKeyPrefixes: const {'old:': 'test:0'},
        ),
        notices: const {
          'test:0': ['authorStylesReduced'],
        },
        unavailableResources: const {'missing.png'},
      );
  Future<FlowChapterConversionResult> produce(
    Future<void> Function(FlowChapter) write, [
    String version = 'A',
  ]) async {
    final content = chapters(version);
    for (final chapter in content) {
      await write(chapter);
    }
    return result(content);
  }

  Future<Directory> keyDirectory() async =>
      (await root
              .list()
              .where(
                (e) => e is Directory && !path.basename(e.path).startsWith('.'),
              )
              .single)
          as Directory;
  Future<Directory> snapshot() async {
    final directory = await keyDirectory();
    final name = await File('${directory.path}/head').readAsString();
    return Directory('${directory.path}/$name');
  }

  Future<bool> retire() => store.prune(
    publicationIds: {},
    converterVersion: key.converterVersion,
    profileVersion: 1,
    now: DateTime.now().add(const Duration(days: 30)),
  );
  setUp(() async {
    root = await Directory.systemTemp.createTemp('fbooks-chapter-store-');
    store = LocalFlowConversionArtifacts(root);
    addTearDown(() => root.delete(recursive: true));
  });

  FlowChapter longChapter([String letter = '甲']) {
    final blocks = [
      for (var i = 0; i < 1200; i++)
        FlowBlock.group([
          FlowBlock.text([
            FlowInline(text: '$i $letter${List.filled(900, letter).join()}'),
          ]),
        ], boxKind: FlowBlockKind.paragraph),
    ];
    return FlowChapter(
      index: 0,
      title: 'Long',
      sourceKey: 'test:0',
      embeddedFonts: [
        FlowEmbeddedFont(family: 'Shared', faces: [containerFont()]),
      ],
      text: flowBlocksText(blocks),
      blocks: blocks,
    );
  }

  test('million-character windows keep exact full chapter identity without retaining materialized chapters', () async {
    final original = longChapter();
    await store.publishChapters(
      key,
      produce: (write) async {
        await write(original);
        return result([original]);
      },
    );
    final artifact = (await store.openChapters(key))!;
    addTearDown(artifact.reader.close);
    final reader = artifact.reader as FlowChapterWindowReader;
    final index = reader.chapterWindows(0)!;
    final full = FlowTextIndex(original);
    expect(index.characterCount, greaterThan(1000000));
    expect(index.revision, full.revision);
    final last = await reader.loadWindow(0, index.ends.length - 1);
    expect(last.end, full.text.length);
    expect(last.content.embeddedFonts.single.faces.single, containerFont());
    expect(
      await Directory('${(await snapshot()).path}/resources').list().length,
      1,
    );
    expect(FlowTextIndex(last.content).text.length, last.end - last.start);
    expect(last.content.text.length, lessThan(40000));
    final windows = [
      for (var w = 0; w < index.ends.length; w++) await reader.loadWindow(0, w),
    ];
    expect(windows.map((w) => w.content.text).join('\n'), original.text);
    expect(identical(windows.first, await reader.loadWindow(0, 0)), isFalse);
    final loaded = await artifact.reader.loadChapter(0);
    expect(loaded.text, original.text);
    expect(
      FlowTextIndex(loaded).validate(full.range(32760, 32790)),
      TextRangeStatus.resolved,
    );
    expect(identical(loaded, await artifact.reader.loadChapter(0)), isFalse);
    expect(await retire(), isFalse);
    await artifact.reader.close();
    expect(await retire(), isTrue);
  });

  test('window failures preserve old head and corrupt old windows cannot invalidate a newer publication', () async {
    final original = longChapter();
    Future<FlowChapterConversionResult> emit(
      Future<void> Function(FlowChapter) write,
    ) async {
      await write(original);
      return result([original]);
    }

    await store.publishChapters(key, produce: emit);
    final oldSnapshot = await snapshot();
    final old = (await store.openChapters(key))!;
    addTearDown(old.reader.close);
    final broken = LocalFlowConversionArtifacts(
      root,
      write: (file, bytes) async {
        if (path.basename(file.path) == '0-1.json') {
          throw const FileSystemException('Injected window failure');
        }
        await file.writeAsBytes(bytes);
      },
    );
    await expectLater(
      broken.publishChapters(key, produce: emit),
      throwsA(isA<FileSystemException>()),
    );
    final reopened = (await store.openChapters(key))!;
    expect((await reopened.reader.loadChapter(0)).text, original.text);
    await reopened.reader.close();
    await store.publishChapters(key, produce: emit);
    await File('${oldSnapshot.path}/chapters/0-1.json')
        .writeAsString('corrupt');
    await expectLater(
      (old.reader as FlowChapterWindowReader).loadWindow(0, 1),
      throwsFormatException,
    );
    final current = (await store.openChapters(key))!;
    await current.reader.close();
    expect(
      await root
          .list(recursive: true)
          .where((e) => path.basename(e.path).startsWith('.stage-'))
          .length,
      0,
    );
  });

  test('publishes shared resources and loads validated chapters with a two-chapter cache', () async {
    await store.publishChapters(key, produce: produce);
    final artifact = (await store.openChapters(key))!;
    addTearDown(artifact.reader.close);
    expect(
      artifact.result.index.document.chapters.every(
        (c) => c.text.isEmpty && c.blocks.isEmpty && c.embeddedFonts.isEmpty,
      ),
      isTrue,
    );
    expect(artifact.result.notices, result(chapters()).notices);
    expect(artifact.result.unavailableResources, {'missing.png'});
    final directory = await snapshot();
    expect(await Directory('${directory.path}/resources').list().length, 1);
    final first = artifact.reader.loadChapter(0);
    expect(identical(first, artifact.reader.loadChapter(0)), isTrue);
    final loaded = await first;
    expect(loaded.embeddedFonts.single.faces.single, containerFont());
    final range = FlowTextIndex(chapters().first).range(0, 5);
    expect(FlowTextIndex(loaded).validate(range), TextRangeStatus.resolved);
    expect(identical(loaded, await artifact.reader.loadChapter(0)), isTrue);
    await artifact.reader.loadChapter(1);
    await artifact.reader.loadChapter(2);
    expect(identical(loaded, await artifact.reader.loadChapter(0)), isFalse);
  });

  test('open readers pin old snapshots across publication and prevent retirement until both close', () async {
    await store.publishChapters(key, produce: produce);
    final old = (await store.openChapters(key))!;
    await store.publishChapters(key, produce: (write) => produce(write, 'B'));
    final current = (await store.openChapters(key))!;
    try {
      expect((await old.reader.loadChapter(3)).text, startsWith('A'));
      expect((await current.reader.loadChapter(3)).text, startsWith('B'));
      expect(await retire(), isFalse);
      await old.reader.close();
      expect(await retire(), isFalse);
    } finally {
      await old.reader.close();
      await current.reader.close();
    }
    expect(await retire(), isTrue);
    expect(await store.openChapters(key), isNull);
  });

  test('write, final source check and promoted head failures preserve the previous snapshot', () async {
    await store.publishChapters(key, produce: produce);
    final directory = await keyDirectory();
    final head = await File('${directory.path}/head').readAsString();
    for (final target in ['0.json', 'manifest.json', '.head-']) {
      final broken = LocalFlowConversionArtifacts(
        root,
        write: (file, bytes) async {
          if (path.basename(file.path).startsWith(target)) {
            throw const FileSystemException('injected write failure');
          }
          await file.writeAsBytes(bytes, flush: true);
        },
      );
      await expectLater(
        broken.publishChapters(key, produce: (write) => produce(write, 'B')),
        throwsA(isA<FileSystemException>()),
      );
      expect(await File('${directory.path}/head').readAsString(), head);
    }
    await expectLater(
      store.publishChapters(
        key,
        produce: produce,
        beforePublish: () async =>
            throw const FormatException('source changed'),
      ),
      throwsFormatException,
    );
    expect(await File('${directory.path}/head').readAsString(), head);
    expect(
      await directory
          .list()
          .where((e) => path.basename(e.path).startsWith('.'))
          .length,
      0,
    );
    final reopened = (await store.openChapters(key))!;
    try {
      expect((await reopened.reader.loadChapter(0)).text, startsWith('A'));
    } finally {
      await reopened.reader.close();
    }
  });

  test(
    'cancellation after a chapter write cleans staging without changing head',
    () async {
      await store.publishChapters(key, produce: produce);
      final directory = await keyDirectory();
      final head = await File('${directory.path}/head').readAsString();
      var cancelled = false;
      final cancelling = LocalFlowConversionArtifacts(
        root,
        write: (file, bytes) async {
          await file.writeAsBytes(bytes, flush: true);
          if (path.basename(file.path) == '1.json') cancelled = true;
        },
      );
      await expectLater(
        cancelling.publishChapters(
          key,
          produce: produce,
          isCancelled: () => cancelled,
        ),
        throwsA(isA<FlowConversionCancelled>()),
      );
      expect(await File('${directory.path}/head').readAsString(), head);
      expect(
        await directory
            .list()
            .where((e) => path.basename(e.path).startsWith('.stage-'))
            .length,
        0,
      );
    },
  );

  test('producer failure drains an unawaited write before removing staging and rejects later output', () async {
    final entered = Completer<void>();
    final release = Completer<void>();
    late Future<void> Function(FlowChapter) lateWrite;
    final blocked = LocalFlowConversionArtifacts(
      root,
      write: (file, bytes) async {
        if (path.basename(file.path) == '0.json') {
          entered.complete();
          await release.future;
        }
        await file.writeAsBytes(bytes, flush: true);
      },
    );
    final error = StateError('producer failed');
    final operation = blocked.publishChapters(
      key,
      produce: (write) async {
        lateWrite = write;
        unawaited(write(chapters().first));
        await entered.future;
        throw error;
      },
    );
    final failure = expectLater(operation, throwsA(same(error)));
    await entered.future;
    try {
      expect(await retire(), isFalse);
    } finally {
      release.complete();
      await failure;
    }
    await expectLater(
      Future.sync(() => lateWrite(chapters()[1])),
      throwsFormatException,
    );
    final directory = await keyDirectory();
    expect(await directory.list().length, 0);
    expect(await FlowConversionCacheGuard(root).maintain(() async {}), isTrue);
  });

  test('verified resource bytes stay pinned only for their reader and a new reader rejects corruption', () async {
    await store.publishChapters(key, produce: produce);
    final active = (await store.openChapters(key))!;
    final first = await active.reader.loadChapter(0);
    final directory = await snapshot();
    final resource =
        (await Directory('${directory.path}/resources').list().single) as File;
    final damaged = await resource.readAsBytes();
    damaged[0] ^= 1;
    await resource.writeAsBytes(damaged, flush: true);
    final next = await active.reader.loadChapter(1);
    expect(
      next.embeddedFonts.first.faces.single,
      first.embeddedFonts.first.faces.single,
    );
    expect(FlowTextIndex(next).text, FlowTextIndex(chapters()[1]).text);
    await active.reader.close();
    final reopened = (await store.openChapters(key))!;
    await expectLater(reopened.reader.loadChapter(2), throwsFormatException);
    await reopened.reader.close();
    await store.publishChapters(key, produce: produce);
    final repaired = (await store.openChapters(key))!;
    expect(
      (await repaired.reader.loadChapter(3)).embeddedFonts.first.faces.single,
      containerFont(),
    );
    await repaired.reader.close();
  });

  test('corrupt pinned output never invalidates a newer head and current corrupt resources rebuild', () async {
    await store.publishChapters(key, produce: produce);
    final oldSnapshot = await snapshot();
    final old = (await store.openChapters(key))!;
    await store.publishChapters(key, produce: (write) => produce(write, 'B'));
    await File('${oldSnapshot.path}/chapters/3.json').writeAsString('corrupt');
    await expectLater(old.reader.loadChapter(3), throwsFormatException);
    await old.reader.close();
    final current = (await store.openChapters(key))!;
    final currentSnapshot = await snapshot();
    final resource =
        (await Directory('${currentSnapshot.path}/resources').list().single)
            as File;
    final bytes = await resource.readAsBytes();
    bytes[bytes.length - 1] ^= 1;
    await resource.writeAsBytes(bytes, flush: true);
    await expectLater(current.reader.loadChapter(2), throwsFormatException);
    await current.reader.close();
    expect(await store.openChapters(key), isNull);
    await store.publishChapters(key, produce: produce);
    final rebuilt = (await store.openChapters(key))!;
    try {
      expect((await rebuilt.reader.loadChapter(2)).text, startsWith('A'));
    } finally {
      await rebuilt.reader.close();
    }
  });

  test(
    'closing drains an actual chapter read and rejects later requests',
    () async {
      await store.publishChapters(key, produce: produce);
      final artifact = (await store.openChapters(key))!;
      final reading = artifact.reader.loadChapter(0);
      final closing = artifact.reader.close();
      await expectLater(artifact.reader.loadChapter(1), throwsStateError);
      expect((await reading).text, startsWith('A'));
      await closing;
      expect(await retire(), isTrue);
    },
  );

  for (final linkInsteadOfDelete in [false, true]) {
    test('last window metadata rejects missing or linked entry and recovers link=$linkInsteadOfDelete', () async {
      final original = longChapter();
      await store.publishChapters(key, produce: (write) async {
        await write(original);
        return result([original]);
      });
      final initial = (await store.openChapters(key))!;
      final windows = (initial.reader as FlowChapterWindowReader).chapterWindows(0)!;
      final last = windows.ends.length - 1;
      expect(last, greaterThan(0));
      await initial.reader.close();
      final directory = await snapshot();
      final entry = File('${directory.path}/chapters/0-$last.json');
      final bytes = await entry.readAsBytes();
      await entry.delete();
      File? outside;
      if (linkInsteadOfDelete) {
        final external = await Directory.systemTemp.createTemp('fbooks-window-metadata-');
        addTearDown(() => external.delete(recursive: true));
        outside = File('${external.path}/entry.json');
        await outside.writeAsBytes(bytes);
        await Link(entry.path).create(outside.path);
      }
      expect(await store.openChapters(key), isNull);
      expect(await FlowConversionCacheGuard(root).maintain(() async {}), isTrue);
      if (linkInsteadOfDelete) {
        expect(await outside!.readAsBytes(), bytes);
        await Link(entry.path).delete();
      }
      await entry.writeAsBytes(bytes);
      final recovered = (await store.openChapters(key))!;
      try {
        final loaded = await (recovered.reader as FlowChapterWindowReader).loadWindow(0, last);
        expect(loaded.end, FlowTextIndex(original).text.length);
      } finally {
        await recovered.reader.close();
      }
    });
  }

  for (final grow in [false, true]) {
    test('resource metadata requires exact size and recovers grow=$grow', () async {
      await store.publishChapters(key, produce: produce);
      final directory = await snapshot();
      final resource = (await Directory('${directory.path}/resources').list().single) as File;
      final bytes = await resource.readAsBytes();
      expect(bytes, isNotEmpty);
      await resource.writeAsBytes(grow ? [...bytes, 0] : bytes.sublist(0, bytes.length - 1));
      expect(await store.openChapters(key), isNull);
      expect(await FlowConversionCacheGuard(root).maintain(() async {}), isTrue);
      await resource.writeAsBytes(bytes);
      final recovered = (await store.openChapters(key))!;
      try {
        expect((await recovered.reader.loadChapter(0)).embeddedFonts.single.faces.single, containerFont());
      } finally {
        await recovered.reader.close();
      }
    });
  }

  test('resource directory symlinks and missing chapter files are cache misses without leaked leases', () async {
    await store.publishChapters(key, produce: produce);
    final directory = await snapshot();
    final resourceDirectory = Directory('${directory.path}/resources');
    await resourceDirectory.delete(recursive: true);
    final outside = await Directory.systemTemp.createTemp(
      'fbooks-outside-chapters-',
    );
    addTearDown(() => outside.delete(recursive: true));
    final sentinel = File('${outside.path}/sentinel');
    await sentinel.writeAsString('unchanged');
    await Link(resourceDirectory.path).create(outside.path);
    expect(await store.openChapters(key), isNull);
    expect(await sentinel.readAsString(), 'unchanged');
    await Link(resourceDirectory.path).delete();
    await store.publishChapters(key, produce: produce);
    final next = await snapshot();
    await File('${next.path}/chapters/2.json').delete();
    expect(await store.openChapters(key), isNull);
    expect(await FlowConversionCacheGuard(root).maintain(() async {}), isTrue);
  });
}
