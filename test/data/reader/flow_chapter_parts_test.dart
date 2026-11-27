import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_document_codec.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/minimal_font_fixture.dart';

FlowChapter chapter(int index, Uint8List font) => FlowChapter(
  index: index,
  title: 'Chapter $index',
  sourceKey: 'chapter:$index',
  text: 'Chapter $index 中文',
  blocks: [
    FlowBlock.text([FlowInline(text: 'Chapter $index 中文', strong: true)]),
  ],
  embeddedFonts: [
    FlowEmbeddedFont(family: 'Shared', faces: [font]),
    FlowEmbeddedFont(family: 'Alias', faces: [font]),
  ],
);

void main() {
  final codec = FlowDocumentCodec();
  test(
    'v4 shares styles while preserving distinct text and legacy ranges',
    () async {
      final blocks = [
        for (var i = 0; i < 80; i++)
          FlowBlock.text([
            FlowInline(
              text: '段落 $i 😀',
              strong: true,
              fontWeight: i.isOdd ? 400 : 700,
              fontFamilies: const ['Shared', 'Alias'],
            ),
          ]),
      ];
      final before = FlowChapter(
        index: 0,
        title: '',
        sourceKey: 's',
        text: flowBlocksText(blocks),
        blocks: blocks,
      );
      final v3 = codec.encodeChapterParts(
        before,
        compact: true,
        deriveChapterText: true,
      );
      final v4 = codec.encodeChapterParts(
        before,
        compact: true,
        deriveChapterText: true,
        shareShapeStyles: true,
      );
      final root =
          jsonDecode(utf8.decode(v4.chapterBytes)) as Map<String, dynamic>;
      expect(root['storageVersion'], 4);
      expect(
        (root['shapes'] as List).where((s) => s[0] == 'FlowInline').length,
        2,
      );
      expect(v4.chapterBytes.length, lessThan(v3.chapterBytes.length));
      for (final parts in [
        codec.encodeChapterParts(before),
        codec.encodeChapterParts(before, compact: true),
        v3,
        v4,
      ]) {
        final after = await codec.decodeChapterParts(
          parts.chapterBytes,
          readResource: (_, _) async => fail('No resources expected'),
        );
        expect(codec.encodeChapter(after), codec.encodeChapter(before));
        expect(
          FlowTextIndex(after).validate(FlowTextIndex(before).range(1, 8)),
          TextRangeStatus.resolved,
        );
        expect(
          () => after.blocks.first.inlines.first.fontFamilies!.add('bad'),
          throwsUnsupportedError,
        );
      }
      expect(
        () => codec.encodeChapterParts(before, shareShapeStyles: true),
        throwsArgumentError,
      );
    },
  );

  test('v4 rejects corrupt constants including unused declarations and old containers', () async {
    final parts = codec.encodeChapterParts(
      chapter(0, containerFont()),
      compact: true,
      shareShapeStyles: true,
    );
    for (final corrupt in <void Function(Map<String, dynamic>, List)>[
      (r, s) => r['storageVersion'] = 2,
      (r, s) => r['storageVersion'] = 3,
      (r, s) => s[2]['text'] = 'overridden',
      (r, s) => s[2][(s[1] as List).first] = true,
      (r, s) => s[2]['strong'] = {'t': 'bytes', 'v': 'bad'},
      (r, s) => s[2]['strong'] = {'arbitrary': true},
      (r, s) => s[2]['fontFamilies'] = [
        ['nested'],
      ],
      (r, s) => s[2]['strong'] = {'t': 'style', 'v': -1},
      (r, s) =>
          s[2]['strong'] = {'t': 'style', 'v': (r['styles'] as List).length},
      (r, s) => s[2]['strong'] = 'invalid bool',
      (r, s) => s[2]['fontWeight'] = -1,
      (r, s) => (r['shapes'] as List).add([
        'FlowInline',
        [],
        {'text': 'unused'},
      ]),
    ]) {
      final root =
          jsonDecode(utf8.decode(parts.chapterBytes)) as Map<String, dynamic>;
      final shape = (root['shapes'] as List).singleWhere(
        (s) => s[0] == 'FlowInline',
      ) as List;
      corrupt(root, shape);
      await expectLater(
        codec.decodeChapterParts(
          Uint8List.fromList(utf8.encode(jsonEncode(root))),
          readResource: (hash, _) async => parts.resources[hash]!,
        ),
        throwsFormatException,
      );
    }
  });

  test(
    'v4 constants preserve explicit null and empty lists over defaults',
    () async {
      final parts = codec.encodeChapterParts(
        chapter(0, containerFont()),
        compact: true,
        shareShapeStyles: true,
      );
      final root =
          jsonDecode(utf8.decode(parts.chapterBytes)) as Map<String, dynamic>;
      final shape = (root['shapes'] as List).singleWhere(
        (s) => s[0] == 'FlowInline',
      ) as List;
      shape[2]['fontFamilies'] = <Object>[];
      shape[2]['fontWeight'] = null;
      final after = await codec.decodeChapterParts(
        Uint8List.fromList(utf8.encode(jsonEncode(root))),
        readResource: (hash, _) async => parts.resources[hash]!,
      );
      expect(after.blocks.single.inlines.single.fontWeight, isNull);
      expect(after.blocks.single.inlines.single.fontFamilies, isEmpty);
      expect(after.blocks.single.inlines.single.strong, isTrue);
    },
  );

  test('v4 charges shared lists on every node use and rejects forward style references', () async {
    final parts = codec.encodeChapterParts(
      chapter(0, containerFont()),
      compact: true,
      shareShapeStyles: true,
    );
    Map<String, dynamic> fresh() =>
        jsonDecode(utf8.decode(parts.chapterBytes)) as Map<String, dynamic>;
    Future<FlowChapter> read(Map<String, dynamic> root) =>
        codec.decodeChapterParts(
          utf8.encode(jsonEncode(root)),
          readResource: (hash, _) async => parts.resources[hash]!,
        );
    final root = fresh();
    final shapes = root['shapes'] as List;
    final inlineIndex = shapes.indexWhere((s) => s[0] == 'FlowInline');
    shapes[inlineIndex][2]['fontFamilies'] = List.filled(10000, 'Family');
    Map<String, dynamic>? inline;
    List? owner;
    void find(Object? node) {
      if (node is List) {
        if (node.any((v) => v is Map && v['t'] == inlineIndex)) owner = node;
        for (final item in node) {
          find(item);
        }
      } else if (node is Map<String, dynamic>) {
        if (node['t'] == inlineIndex) inline = node;
        for (final item in node.values) {
          find(item);
        }
      }
    }

    find(root['chapter']);
    expect(inline, isNotNull);
    final repeated = inline!;
    owner!
      ..clear()
      ..addAll(List.filled(2, repeated));
    final chapterFields = shapes[root['chapter']['t']][1] as List;
    root['chapter']['v'][chapterFields.indexOf('text')] =
        'Chapter 0 中文Chapter 0 中文';
    await read(root);
    owner!
      ..clear()
      ..addAll(List.filled(110, repeated));
    await expectLater(
      read(root),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'expanded budget',
          contains('complexity exceeded'),
        ),
      ),
    );

    final forward = fresh();
    final styles = forward['styles'] as List;
    styles.insert(0, {'t': 'style', 'v': styles.length});
    await expectLater(read(forward), throwsFormatException);
  });

  test('v3 omits only exact duplicate text and preserves full legacy serialization', () async {
    final blocks = [
      for (var i = 0; i < 40; i++)
        FlowBlock.text([FlowInline(text: '段落 $i " \\ 中文😀', strong: i.isOdd)]),
    ];
    final before = FlowChapter(
      index: 7,
      title: 'Derived',
      sourceKey: 'chapter:7',
      text: flowBlocksText(blocks),
      blocks: blocks,
    );
    final old = codec.encodeChapterParts(before, compact: true);
    final next = codec.encodeChapterParts(
      before,
      compact: true,
      deriveChapterText: true,
    );
    final root =
        jsonDecode(utf8.decode(next.chapterBytes)) as Map<String, dynamic>;
    final shape = root['shapes'][root['chapter']['t']] as List;
    expect(root['storageVersion'], 3);
    expect(shape[0], 'FlowChapter.blocksText');
    expect(shape[1], isNot(contains('text')));
    expect(next.chapterBytes.length, lessThan(old.chapterBytes.length));
    for (final parts in [codec.encodeChapterParts(before), old, next]) {
      final after = await codec.decodeChapterParts(
        parts.chapterBytes,
        readResource: (_, _) async => fail('No resources expected'),
      );
      expect(codec.encodeChapter(after), codec.encodeChapter(before));
      final range = FlowTextIndex(before).range(1, 5);
      expect(FlowTextIndex(after).validate(range), TextRangeStatus.resolved);
    }
    expect(
      () => codec.encodeChapterParts(before, deriveChapterText: true),
      throwsArgumentError,
    );
  });

  for (final rawOnly in [false, true]) {
    test('v3 retains non-derived raw text rawOnly=$rawOnly', () async {
      final before = FlowChapter(
        index: 0,
        title: '',
        sourceKey: 'source',
        text: 'A\tB',
        blocks: rawOnly
            ? const []
            : const [
                FlowBlock.text([FlowInline(text: 'A B')]),
              ],
      );
      final parts = codec.encodeChapterParts(
        before,
        compact: true,
        deriveChapterText: true,
      );
      final root =
          jsonDecode(utf8.decode(parts.chapterBytes)) as Map<String, dynamic>;
      expect(root['shapes'][root['chapter']['t']][0], 'FlowChapter');
      final after = await codec.decodeChapterParts(
        parts.chapterBytes,
        readResource: (_, _) async => fail('No resources expected'),
      );
      expect(after.text, before.text);
      expect(codec.encodeChapter(after), codec.encodeChapter(before));
    });
  }

  test('v3 derived text cannot escape version fields values or style whitelist checks', () async {
    const blocks = [
      FlowBlock.text([FlowInline(text: 'Source')]),
    ];
    final before = FlowChapter(
      index: 0,
      title: '',
      sourceKey: 'source',
      text: flowBlocksText(blocks),
      blocks: blocks,
    );
    final parts = codec.encodeChapterParts(
      before,
      compact: true,
      deriveChapterText: true,
    );
    for (final corrupt in <void Function(Map<String, dynamic>, List, List)>[
      (r, f, v) => r['storageVersion'] = 2,
      (r, f, v) {
        f.add('text');
        v.add('shadow');
      },
      (r, f, v) => v[f.indexOf('index')] = -1,
      (r, f, v) => v[f.indexOf('sourceKey')] = '',
      (r, f, v) => v[f.indexOf('estimatedCharacterCount')] = -1,
      (r, f, v) => v[f.indexOf('blocks')] = [null],
      (r, f, v) => r['styles'] = [r['chapter']],
      (r, f, v) {
        f.removeLast();
        v.removeLast();
      },
    ]) {
      final root =
          jsonDecode(utf8.decode(parts.chapterBytes)) as Map<String, dynamic>;
      final fields = root['shapes'][root['chapter']['t']][1] as List;
      final values = root['chapter']['v'] as List;
      corrupt(root, fields, values);
      await expectLater(
        codec.decodeChapterParts(
          utf8.encode(jsonEncode(root)),
          readResource: (_, _) async => fail('No resources expected'),
        ),
        throwsFormatException,
      );
    }
  });

  for (final depth in [false, true]) {
    test(
      'v3 retains original complexity rejection before construction depth=$depth',
      () async {
        const blocks = [
          FlowBlock.text([FlowInline(text: 'Source')]),
        ];
        final before = FlowChapter(
          index: 0,
          title: '',
          sourceKey: 'source',
          text: flowBlocksText(blocks),
          blocks: blocks,
        );
        final parts = codec.encodeChapterParts(
          before,
          compact: true,
          deriveChapterText: true,
        );
        final root =
            jsonDecode(utf8.decode(parts.chapterBytes)) as Map<String, dynamic>;
        final fields = root['shapes'][root['chapter']['t']][1] as List;
        root['chapter']['v'][fields.indexOf('inlines')] = depth
            ? '__nested__'
            : List<Object?>.filled(FlowDocumentCodec.maxNodes, null);
        var source = jsonEncode(root);
        if (depth) {
          source = source.replaceFirst(
            '"__nested__"',
            '${'[' * (FlowDocumentCodec.maxDepth + 1)}null${']' * (FlowDocumentCodec.maxDepth + 1)}',
          );
        }
        await expectLater(
          codec.decodeChapterParts(
            utf8.encode(source),
            readResource: (_, _) async => fail('No resources expected'),
          ),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'budget error',
              contains(depth ? 'nesting exceeded' : 'complexity exceeded'),
            ),
          ),
        );
      },
    );
  }

  test(
    'reused shape keys never reuse earlier values or skip later validation',
    () async {
      const before = FlowChapter(
        index: 0,
        title: '',
        sourceKey: 'two',
        text: 'One\nTwo',
        blocks: [
          FlowBlock.text([
            FlowInline(text: 'One', strong: true, fontWeight: 400),
          ]),
          FlowBlock.text([
            FlowInline(text: 'Two', strong: true, fontWeight: 400),
          ]),
        ],
      );
      final parts = codec.encodeChapterParts(before, compact: true);
      Future<FlowChapter> read(Uint8List bytes) => codec.decodeChapterParts(
        bytes,
        readResource: (_, _) async => throw StateError('No resources expected'),
      );
      expect(
        codec.encodeChapter(await read(parts.chapterBytes)),
        codec.encodeChapter(before),
      );
      for (final field in ['strong', 'fontWeight']) {
        final root =
            jsonDecode(utf8.decode(parts.chapterBytes)) as Map<String, dynamic>;
        final shapes = root['shapes'] as List;
        final inlines = <Map<String, dynamic>>[];
        void collect(Object? value) {
          if (value is List) {
            for (final child in value) {
              collect(child);
            }
          } else if (value is Map<String, dynamic>) {
            if (value['t'] is int && shapes[value['t']][0] == 'FlowInline') {
              inlines.add(value);
            }
            for (final child in value.values) {
              collect(child);
            }
          }
        }

        collect(root['chapter']);
        expect(inlines, hasLength(2));
        expect(inlines[0]['t'], inlines[1]['t']);
        final fields = shapes[inlines[1]['t']][1] as List;
        inlines[1]['v'][fields.indexOf(field)] = field == 'strong'
            ? 'invalid'
            : 999;
        await expectLater(
          read(Uint8List.fromList(utf8.encode(jsonEncode(root)))),
          throwsFormatException,
        );
      }
    },
  );
  test('compact chapter shapes preserve legacy serialization, resources and stable ranges', () async {
    final before = FlowChapter(
      index: 7,
      title: 'Compact',
      sourceKey: 'chapter:7',
      text: List.filled(80, '正文 text').join('\n'),
      blocks: [
        for (var i = 0; i < 80; i++)
          const FlowBlock.text([
            FlowInline(
              text: '正文 text',
              strong: true,
              fontStyle: FlowFontStyle.normal,
            ),
          ], markerMode: FlowListMarkerMode.decoration),
      ],
      embeddedFonts: [
        FlowEmbeddedFont(family: 'Shared', faces: [containerFont()]),
      ],
    );
    final legacy = codec.encodeChapterParts(before);
    final compact = codec.encodeChapterParts(before, compact: true);
    expect(compact.chapterBytes.length, lessThan(legacy.chapterBytes.length));
    expect(compact.resources.keys, legacy.resources.keys);
    for (final parts in [legacy, compact]) {
      final after = await codec.decodeChapterParts(
        parts.chapterBytes,
        readResource: (hash, _) async => parts.resources[hash]!,
      );
      expect(codec.encodeChapter(after), codec.encodeChapter(before));
      expect(FlowTextIndex(after).revision, FlowTextIndex(before).revision);
    }
  });

  test('compact shapes reject unknown fields, duplicate fields, invalid references and values', () async {
    final parts = codec.encodeChapterParts(
      chapter(0, containerFont()),
      compact: true,
    );
    for (final corrupt in <void Function(Map<String, dynamic>)>[
      (root) => root['shapes'] = null,
      (root) => root['chapter']['t'] = -1,
      (root) => root['chapter']['t'] = (root['shapes'] as List).length,
      (root) => (root['chapter']['v'] as List).removeLast(),
      (root) => (root['chapter']['v'] as List).add(null),
      (root) => root['shapes'][root['chapter']['t']][0] = 'UnknownObject',
      (root) => root['shapes'][root['chapter']['t']][1][0] = 'unknownField',
      (root) {
        final fields = root['shapes'][root['chapter']['t']][1] as List;
        fields[1] = fields[0];
      },
      (root) => root['styles'] = [
        {'t': 'style', 'v': 0},
      ],
    ]) {
      final root =
          jsonDecode(utf8.decode(parts.chapterBytes)) as Map<String, dynamic>;
      corrupt(root);
      await expectLater(
        codec.decodeChapterParts(
          Uint8List.fromList(utf8.encode(jsonEncode(root))),
          readResource: (hash, _) async => parts.resources[hash]!,
        ),
        throwsFormatException,
      );
    }
  });

  test(
    'enum style definitions require a compact container and known names',
    () async {
      const empty = FlowChapter(
        index: 0,
        title: '',
        sourceKey: 'empty',
        text: '',
      );
      for (final compact in [false, true]) {
        for (final name in ['normal', 'unknown']) {
          final parts = codec.encodeChapterParts(empty, compact: compact);
          final root = jsonDecode(
            utf8.decode(parts.chapterBytes),
          ) as Map<String, dynamic>;
          root['styles'] = [
            {'t': 'FlowFontStyle', 'v': name},
          ];
          final result = codec.decodeChapterParts(
            Uint8List.fromList(utf8.encode(jsonEncode(root))),
            readResource: (_, _) async =>
                throw StateError('No resources expected'),
          );
          if (compact && name == 'normal') {
            expect((await result).sourceKey, 'empty');
          } else {
            await expectLater(result, throwsFormatException);
          }
        }
      }
    },
  );

  test('chapter parts share one disk resource across chapters and preserve canonical ranges', () async {
    final root = await Directory.systemTemp.createTemp('fbooks-chapter-parts-');
    addTearDown(() => root.delete(recursive: true));
    final font = containerFont();
    var resourceWrites = 0;
    for (final i in [7, 8]) {
      final before = chapter(i, font);
      final parts = codec.encodeChapterParts(before);
      expect(parts.resources, hasLength(1));
      expect(
        utf8.decode(parts.chapterBytes),
        isNot(contains(base64Encode(font))),
      );
      for (final entry in parts.resources.entries) {
        final file = File('${root.path}/${entry.key}');
        if (!await file.exists()) {
          await file.writeAsBytes(entry.value, flush: true);
          resourceWrites++;
        }
      }
      final file = File('${root.path}/chapter-$i.json');
      await file.writeAsBytes(parts.chapterBytes, flush: true);
      final loaded = <String>[];
      final after = await codec.decodeChapterParts(
        await file.readAsBytes(),
        readResource: (hash, limit) async {
          loaded.add(hash);
          final resource = File('${root.path}/$hash');
          expect(await resource.length(), lessThanOrEqualTo(limit));
          return resource.readAsBytes();
        },
      );
      expect(after.index, i);
      expect(after.sourceKey, before.sourceKey);
      expect(codec.encodeChapter(after), codec.encodeChapter(before));
      final index = FlowTextIndex(before);
      final range = index.range(0, index.text.length);
      expect(FlowTextIndex(after).validate(range), TextRangeStatus.resolved);
      expect(after.embeddedFonts.first.faces.single, font);
      expect(loaded, [sha256.convert(font).toString()]);
    }
    expect(resourceWrites, 1);
  });

  test('a snapshot cache shares verified immutable resources and clear forces revalidation', () async {
    final font = containerFont();
    final parts = codec.encodeChapterParts(chapter(0, font));
    final next = codec.encodeChapterParts(chapter(1, font));
    final cache = FlowChapterResourceCache();
    final source = Uint8List.fromList(parts.resources.values.single);
    var reads = 0;
    Future<Uint8List> load(String hash, int remaining) async {
      reads++;
      return source;
    }

    final first = await codec.decodeChapterParts(
      parts.chapterBytes,
      readResource: load,
      resourceCache: cache,
    );
    source[0] ^= 255;
    final second = await codec.decodeChapterParts(
      next.chapterBytes,
      readResource: load,
      resourceCache: cache,
    );
    expect(reads, 1);
    expect(second.embeddedFonts.first.faces.single, font);
    expect(
      () => first.embeddedFonts.first.faces.single[0] = 0,
      throwsUnsupportedError,
    );
    expect(
      () =>
          ByteData.sublistView(first.embeddedFonts.first.faces.single)
              .setUint8(0, 0),
      throwsUnsupportedError,
    );
    expect(
      () => first.embeddedFonts.first.faces.single.buffer.asUint8List()[0] = 0,
      throwsUnsupportedError,
    );

    expect(FlowTextIndex(second).text, FlowTextIndex(chapter(1, font)).text);
    cache.clear();
    await expectLater(
      codec.decodeChapterParts(
        next.chapterBytes,
        readResource: load,
        resourceCache: cache,
      ),
      throwsFormatException,
    );
    expect(reads, 2);
  });

  test('resource cache evicts least recently used bytes and keeps per-chapter budgets', () async {
    final fonts = [for (var i = 0; i < 3; i++) containerFont()..last = i];
    final parts = [
      for (final font in fonts) codec.encodeChapterParts(chapter(0, font)),
    ];
    final cache = FlowChapterResourceCache(maxBytes: fonts.first.length * 2);
    final reads = <String, int>{};
    final all = {for (final part in parts) ...part.resources};
    Future<Uint8List> load(String hash, int remaining) async {
      reads.update(hash, (n) => n + 1, ifAbsent: () => 1);
      return all[hash]!;
    }

    for (final i in [0, 1, 0, 2, 1]) {
      await codec.decodeChapterParts(
        parts[i].chapterBytes,
        readResource: load,
        resourceCache: cache,
      );
    }
    expect(reads[parts[0].resources.keys.single], 1);
    expect(reads[parts[1].resources.keys.single], 2);
    final two = codec.encodeChapterParts(
      FlowChapter(
        index: 0,
        title: '',
        sourceKey: 'budget:0',
        text: '',
        embeddedFonts: [
          FlowEmbeddedFont(family: 'two', faces: [fonts[1], fonts[0]]),
        ],
      ),
    );
    await codec.decodeChapterParts(
      two.chapterBytes,
      resourceCache: cache,
      readResource: (hash, remaining) async {
        // 第一份命中缓存仍占本章预算，不能让后续读取拿到完整预算。
        expect(remaining, FlowDocumentCodec.maxResourceBytes - fonts[1].length);
        return all[hash]!;
      },
    );
  });

  test(
    'oversized or failed resources are not retained in the snapshot cache',
    () async {
      final font = containerFont();
      final parts = codec.encodeChapterParts(chapter(0, font));
      final cache = FlowChapterResourceCache(maxBytes: font.length - 1);
      var reads = 0;
      Future<Uint8List> load(String hash, int remaining) async {
        reads++;
        return reads == 1 ? Uint8List(font.length) : font;
      }

      await expectLater(
        codec.decodeChapterParts(
          parts.chapterBytes,
          readResource: load,
          resourceCache: cache,
        ),
        throwsFormatException,
      );
      for (var i = 0; i < 2; i++) {
        await codec.decodeChapterParts(
          parts.chapterBytes,
          readResource: load,
          resourceCache: cache,
        );
      }
      expect(reads, 3);
    },
  );

  test(
    'concurrent resource completions do not double-count the cache byte budget',
    () async {
      final font = containerFont();
      final other = containerFont()..last = 1;
      final parts = codec.encodeChapterParts(chapter(0, font));
      final cache = FlowChapterResourceCache(maxBytes: font.length * 2);
      final gate = Completer<Uint8List>();
      var reads = 0;
      Future<Uint8List> load(String hash, int remaining) {
        reads++;
        return gate.future;
      }

      final first = codec.decodeChapterParts(
        parts.chapterBytes,
        readResource: load,
        resourceCache: cache,
      );
      final second = codec.decodeChapterParts(
        parts.chapterBytes,
        readResource: load,
        resourceCache: cache,
      );
      gate.complete(font);
      await Future.wait([first, second]);
      final next = codec.encodeChapterParts(chapter(1, other));
      await codec.decodeChapterParts(
        next.chapterBytes,
        resourceCache: cache,
        readResource: (hash, remaining) async => other,
      );
      await codec.decodeChapterParts(
        parts.chapterBytes,
        resourceCache: cache,
        readResource: (hash, remaining) async {
          fail('Retained resource was incorrectly evicted');
        },
      );
      expect(reads, 2);
    },
  );

  test('each resource read receives the remaining byte budget', () async {
    final first = containerFont();
    final second = Uint8List.fromList(first)..last = 1;
    final value = FlowChapter(
      index: 0,
      title: '',
      text: 'x',
      sourceKey: 'test:0',
      embeddedFonts: [
        FlowEmbeddedFont(family: 'Two faces', faces: [first, second]),
      ],
    );
    final parts = codec.encodeChapterParts(value);
    expect(parts.resources, hasLength(2));
    var consumed = 0;
    await codec.decodeChapterParts(
      parts.chapterBytes,
      readResource: (hash, remaining) async {
        expect(remaining, FlowDocumentCodec.maxResourceBytes - consumed);
        final bytes = parts.resources[hash]!;
        consumed += bytes.length;
        return bytes;
      },
    );
    expect(consumed, first.length + second.length);
  });

  test('resource bundles freeze bytes against later source mutation', () async {
    final font = containerFont();
    final parts = codec.encodeChapterParts(chapter(0, font));
    final hash = parts.resources.keys.single;
    font[0] = 255;
    expect(sha256.convert(parts.resources[hash]!).toString(), hash);
    expect(() => parts.resources[hash]![0] = 1, throwsUnsupportedError);
    expect(() => parts.chapterBytes[0] = 1, throwsUnsupportedError);
    expect(() => parts.resources.clear(), throwsUnsupportedError);
    await codec.decodeChapterParts(
      parts.chapterBytes,
      readResource: (digest, _) async => parts.resources[digest]!,
    );
  });

  test('missing or corrupted resources fail without substituting a different snapshot', () async {
    final parts = codec.encodeChapterParts(chapter(0, containerFont()));
    final missing = FileSystemException('missing resource');
    await expectLater(
      codec.decodeChapterParts(
        parts.chapterBytes,
        readResource: (_, _) async => throw missing,
      ),
      throwsA(same(missing)),
    );
    await expectLater(
      codec.decodeChapterParts(
        parts.chapterBytes,
        readResource: (_, _) async => Uint8List(0),
      ),
      throwsFormatException,
    );
    final root =
        jsonDecode(utf8.decode(parts.chapterBytes)) as Map<String, dynamic>;
    root['resources'] = [];
    await expectLater(
      codec.decodeChapterParts(
        utf8.encode(jsonEncode(root)),
        readResource: (_, _) async => fail('No declared resources'),
      ),
      throwsFormatException,
    );
  });

  test('invalid resource names, duplicate entries, versions and counts reject before file access', () async {
    final parts = codec.encodeChapterParts(chapter(0, containerFont()));
    final hash = parts.resources.keys.single;
    for (final change in <Map<String, Object?>>[
      {
        'resources': ['../escape'],
      },
      {
        'resources': [hash, hash],
      },
      {
        'resources': List.generate(
          FlowDocumentCodec.maxResources + 1,
          (i) => i.toRadixString(16).padLeft(64, '0'),
        ),
      },
      {'storageVersion': 2},
      {'documentVersion': 1},
      {'unknown': true},
    ]) {
      final root =
          jsonDecode(utf8.decode(parts.chapterBytes)) as Map<String, dynamic>;
      root.addAll(change);
      await expectLater(
        codec.decodeChapterParts(
          utf8.encode(jsonEncode(root)),
          readResource: (_, _) async => fail('Must reject metadata first'),
        ),
        throwsFormatException,
      );
    }
  });

  test(
    'external chapters retain root and style whitelist protection',
    () async {
      final parts = codec.encodeChapterParts(chapter(2, containerFont()));
      expect(
        () => codec.decodeChapter(parts.chapterBytes),
        throwsFormatException,
      );
      final document = FlowDocument(
        publicationId: 'book',
        chapters: [chapter(0, containerFont())],
      );
      final whole = codec.encode(document);
      await expectLater(
        codec.decodeChapterParts(
          whole,
          readResource: (_, _) async => fail('Unexpected resource access'),
        ),
        throwsFormatException,
      );
      for (final change in <Map<String, Object?>>[
        {'chapter': null},
        {
          'styles': [null],
        },
        {
          'chapter': {
            't': 'FlowChapter',
            'v': {'unknown': 'unsafe'},
          },
        },
      ]) {
        final root =
            jsonDecode(utf8.decode(parts.chapterBytes)) as Map<String, dynamic>;
        root.addAll(change);
        await expectLater(
          codec.decodeChapterParts(
            utf8.encode(jsonEncode(root)),
            readResource: (hash, _) async => parts.resources[hash]!,
          ),
          throwsFormatException,
        );
      }
    },
  );
}
