import 'dart:convert';
import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:fbooks/data/reader/flow_document_codec.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/epub_conversion_fixture.dart';
import '../../support/minimal_font_fixture.dart';

Future<FlowDocument> converted() async {
  final conversion = await EpubFlowConverter().convert(
    epubConversionFixture(
      first: '''<html><head><style>
    .box{padding:1em 2%;margin:1em -2px;border:2px dashed currentColor;background:#eee}
    table{border-collapse:collapse}td{border:1px dotted black;vertical-align:top}
    </style></head><body><div class="box"><p id="first">First 中文 <strong>bold</strong></p>
    <ol start="3"><li>Item</li></ol>
    <table><tr><td rowspan="2">Cell one</td><td>Cell two</td></tr><tr><td>Last cell</td></tr></table>
    <p><a href="b.xhtml#target">Next</a><sub>sub</sub></p>
    <img src="../images/pixel.gif" alt="Local pixel"/>
    <math xmlns="http://www.w3.org/1998/Math/MathML"><mi>x</mi><mo>+</mo><mn>1</mn></math>
    </div></body></html>''',
    ),
  );
  final chapters = [
    for (var i = 0; i < 2; i++) await conversion.book.chapter(i),
  ];
  final index = conversion.book.document('book');
  return FlowDocument(
    publicationId: index.publicationId,
    chapters: chapters,
    tableOfContents: index.tableOfContents,
    pageDirection: index.pageDirection,
  );
}

void main() {
  for (final derive in [false, true]) {
    test(
      'compact chapters preserve rich layout resources and locator identities derive=$derive',
      () async {
        final original = await converted();
        final codec = FlowDocumentCodec();
        for (final share in [false, true]) {
          for (final chapter in original.chapters) {
            final parts = codec.encodeChapterParts(
              chapter,
              compact: true,
              deriveChapterText: derive,
              shareShapeStyles: share,
            );
            final restored = await codec.decodeChapterParts(
              parts.chapterBytes,
              readResource: (hash, _) async => parts.resources[hash]!,
            );
            expect(codec.encodeChapter(restored), codec.encodeChapter(chapter));
            final index = FlowTextIndex(chapter);
            expect(
              FlowTextIndex(restored)
                  .validate(index.range(0, index.text.length)),
              TextRangeStatus.resolved,
            );
          }
        }
      },
    );
  }
  test('real converted horizontal dividers survive encoding without losing surrounding text', () async {
    final converted = await EpubFlowConverter().convert(
      epubConversionFixture(
        first: '<html><body><p>Before</p><hr/><p>After</p></body></html>',
      ),
    );
    final snapshot = await converted.book.snapshot('book');
    final codec = FlowDocumentCodec();
    final encoded = codec.encode(snapshot.document);
    final restored = codec.decode(encoded);
    Iterable<FlowBlock> descendants(List<FlowBlock> blocks) sync* {
      for (final block in blocks) {
        yield block;
        yield* descendants(block.children);
      }
    }

    final chapter = restored.chapters.first;
    expect(
      descendants(chapter.blocks)
          .where((block) => block.kind == FlowBlockKind.divider),
      hasLength(1),
    );
    expect(FlowTextIndex(chapter).text, 'BeforeAfter');
    expect(codec.encode(restored), encoded);
  });
  test('converted EPUB survives disk encoding with layout resources and stable passages', () async {
    final original = await converted();
    final codec = FlowDocumentCodec();
    final bytes = codec.encode(original);
    final restored = codec.decode(bytes);
    final before = FlowTextIndex(original.chapters.first);
    final after = FlowTextIndex(restored.chapters.first);
    final range = before.range(0, 'First中文bold'.length);
    expect(after.validate(range), TextRangeStatus.resolved);
    expect(after.textFor(range), 'First 中文 bold');
    expect(restored.tableOfContents.map((entry) => entry.chapterIndex), [1, 0]);
    expect(restored.pageDirection, original.pageDirection);
    // 完整树的规范编码保持一致，覆盖真实归约产生的合并格、盒样式、公式和链接。
    expect(codec.encode(restored), bytes);
    expect(
      restored.chapters.every((chapter) => chapter.transitionalHtml == null),
      isTrue,
    );
  });

  test('font byte duplicates share one resource without losing explicit style resets', () {
    final font = containerFont();
    final document = FlowDocument(
      publicationId: 'book',
      chapters: [
        FlowChapter(
          index: 0,
          title: '',
          sourceKey: 'epub:chapter#',
          text: 'Reset',
          blocks: const [
            FlowBlock.text([
              FlowInline(
                text: 'Reset',
                fontFamilies: [],
                decorationLines: {},
                fontStyle: FlowFontStyle.normal,
                fontWeight: 400,
              ),
            ]),
          ],
          embeddedFonts: [
            FlowEmbeddedFont(family: 'One', faces: [font]),
            FlowEmbeddedFont(family: 'Two', faces: [Uint8List.fromList(font)]),
          ],
        ),
      ],
    );
    final codec = FlowDocumentCodec();
    final encoded = codec.encode(document);
    expect((jsonDecode(utf8.decode(encoded))['resources'] as Map).length, 1);
    final chapter = codec.decode(encoded).chapters.single;
    final run = chapter.blocks.single.inlines.single;
    expect(run.fontFamilies, isEmpty);
    expect(run.decorationLines, isEmpty);
    expect(run.fontStyle, FlowFontStyle.normal);
    expect(run.fontWeight, 400);
    expect(chapter.embeddedFonts[0].faces.single, font);
    expect(
      identical(
        chapter.embeddedFonts[0].faces.single,
        chapter.embeddedFonts[1].faces.single,
      ),
      isTrue,
    );
  });

  test(
    'unknown versions fields and node kinds never become a partial document',
    () async {
      final codec = FlowDocumentCodec();
      final original = codec.encode(await converted());
      for (final mutate in <void Function(Map<String, dynamic>)>[
        (root) => root['version'] = 999,
        (root) => root['document']['v']['transitionalHtml'] = '<script/>',
        (root) => root['document']['t'] = 'UnknownDocument',
        (root) => root['document']['v']['chapters'][0]['v']['blocks'][0]['t'] =
            'UnknownBlock',
      ]) {
        final root = jsonDecode(utf8.decode(original)) as Map<String, dynamic>;
        mutate(root);
        expect(
          () => codec.decode(Uint8List.fromList(utf8.encode(jsonEncode(root)))),
          throwsFormatException,
        );
      }
      expect(codec.decode(original).chapters.length, 2);
    },
  );

  test(
    'missing or changed resource bytes fail integrity verification',
    () async {
      final codec = FlowDocumentCodec();
      final original = codec.encode(await converted());
      for (final remove in [false, true]) {
        final root = jsonDecode(utf8.decode(original)) as Map<String, dynamic>;
        final resources = root['resources'] as Map<String, dynamic>;
        expect(resources, isNotEmpty);
        if (remove) {
          resources.clear();
        } else {
          resources[resources.keys.first] = base64Encode([1, 2, 3]);
        }
        expect(
          () => codec.decode(Uint8List.fromList(utf8.encode(jsonEncode(root)))),
          throwsFormatException,
        );
      }
    },
  );

  test(
    'transitional HTML and mismatched canonical text cannot be published',
    () {
      final codec = FlowDocumentCodec();
      expect(
        () => codec.encode(
          const FlowDocument(publicationId: 'book', chapters: []),
        ),
        throwsFormatException,
      );
      for (final chapter in [
        const FlowChapter(
          index: 0,
          title: '',
          sourceKey: 'chapter',
          text: 'Text',
          transitionalHtml: '<p>Text</p>',
        ),
        const FlowChapter(
          index: 0,
          title: '',
          sourceKey: 'chapter',
          text: 'Wrong',
          blocks: [
            FlowBlock.text([FlowInline(text: 'Text')]),
          ],
        ),
      ]) {
        expect(
          () => codec.encode(
            FlowDocument(publicationId: 'book', chapters: [chapter]),
          ),
          throwsFormatException,
        );
      }
    },
  );

  test('negative padding in a serialized author box cannot enter renderer geometry', () async {
    final codec = FlowDocumentCodec();
    final root = jsonDecode(
      utf8.decode(codec.encode(await converted())),
    ) as Map<String, dynamic>;
    var changed = false;
    void tamper(Object? value) {
      if (value is Map<String, dynamic>) {
        if (value['t'] == 'FlowBoxInsets') {
          final length = value['v']['top'] as Map<String, dynamic>;
          final target = length['t'] == 'style'
              ? (root['styles'] as List)[length['v'] as int]
              : length;
          target['v']['value'] = -1;
          changed = true;
        } else {
          for (final item in value.values) {
            tamper(item);
          }
        }
      } else if (value is List) {
        for (final item in value) {
          tamper(item);
        }
      }
    }

    tamper(root);
    expect(changed, isTrue);
    expect(
      () => codec.decode(Uint8List.fromList(utf8.encode(jsonEncode(root)))),
      throwsFormatException,
    );
  });

  test('excessive JSON nesting is refused before recursive node construction', () {
    final source =
        '${List.filled(FlowDocumentCodec.maxDepth + 1, '[').join()}0${List.filled(FlowDocumentCodec.maxDepth + 1, ']').join()}';
    expect(
      () => FlowDocumentCodec().decode(Uint8List.fromList(utf8.encode(source))),
      throwsFormatException,
    );
  });
}
