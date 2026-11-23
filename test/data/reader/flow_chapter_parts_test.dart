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
