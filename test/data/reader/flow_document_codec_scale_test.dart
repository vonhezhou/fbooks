import 'dart:convert';
import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_document_codec.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:fbooks/domain/reading/flow_box_margin.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';

FlowDocument longBook(int count) {
  final blocks = List.generate(
    count,
    (i) => FlowBlock.group(
      [
        FlowBlock.text([FlowInline(text: '第$i段：${'长篇小说正文。' * 48}')]),
      ],
      // 分别创建等值实例，验证按值共享，不依赖作者或转换器恰好复用对象。
      padding: FlowDirectionalBoxInsets(
        leftToRight: FlowBoxInsets(top: FlowLength(1)),
        rightToLeft: FlowBoxInsets(top: FlowLength(1)),
      ),
      margin: FlowDirectionalBoxMargin(
        leftToRight: FlowBoxMargin(top: FlowLength(-2), left: null),
        rightToLeft: FlowBoxMargin(top: FlowLength(-2), right: null),
      ),
    ),
  );
  return FlowDocument(
    publicationId: 'long',
    chapters: [
      FlowChapter(
        index: 0,
        title: '',
        sourceKey: 'long:body',
        text: flowBlocksText(blocks),
        blocks: blocks,
      ),
    ],
  );
}

Uint8List jsonBytes(Object value) =>
    Uint8List.fromList(utf8.encode(jsonEncode(value)));
void main() {
  test('multi-million-character novel reuses equal immutable styles and preserves stable ranges', () {
    final original = longBook(12000);
    expect(
      utf8.encode(original.chapters.single.text).length,
      greaterThan(10 * 1024 * 1024),
    );
    final codec = FlowDocumentCodec();
    final bytes = codec.encode(original);
    final root = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    expect(root['version'], FlowDocumentCodec.version);
    expect((root['styles'] as List).length, lessThan(20));
    final restored = codec.decode(bytes);
    final before = FlowTextIndex(original.chapters.single);
    final after = FlowTextIndex(restored.chapters.single);
    final range = before.range(
      before.text.length - 80,
      before.text.length - 10,
    );
    expect(after.validate(range), TextRangeStatus.resolved);
    expect(after.textFor(range), before.textFor(range));
    final first = restored.chapters.single.blocks.first;
    final last = restored.chapters.single.blocks.last;
    expect(identical(first.padding, last.padding), isTrue);
    expect(first.margin!.leftToRight.left, isNull);
    expect(first.margin!.rightToLeft.right, isNull);
    expect(first.margin!.leftToRight.top.value, -2);
    expect(codec.encode(restored), bytes);
  });

  test('version one cache documents remain readable and reencode in the current version', () {
    final old = {
      'version': 1,
      'resources': <String, Object?>{},
      'document': {
        't': 'FlowDocument',
        'v': {
          'publicationId': 'old',
          'pageDirection': {'t': 'FlowReadingDirection', 'v': 'automatic'},
          'tableOfContents': <Object?>[],
          'chapters': [
            {
              't': 'FlowChapter',
              'v': {
                'index': 0,
                'title': '',
                'text': '旧正文',
                'sourceKey': 'old:body',
                'embeddedFonts': <Object?>[],
                'blocks': <Object?>[],
                'layoutFeatures': <Object?>[],
                'inlines': <Object?>[],
                'estimatedCharacterCount': null,
              },
            },
          ],
        },
      },
    };
    final codec = FlowDocumentCodec();
    final restored = codec.decode(jsonBytes(old));
    expect(restored.chapters.single.text, '旧正文');
    expect(jsonDecode(utf8.decode(codec.encode(restored)))['version'], FlowDocumentCodec.version);
    old['styles'] = <Object?>[];
    expect(() => codec.decode(jsonBytes(old)), throwsFormatException);
  });

  test('v4 保存空间布局依赖，v3 保留混排标记，v2 沿用旧字段集合', () {
    final codec = FlowDocumentCodec();
    final data = jsonDecode(utf8.decode(codec.encode(longBook(2))));
    final fields = data['document']['v']['chapters'][0]['v'] as Map;
    fields.remove('requiresSpatialLayout');
    expect(() => codec.decode(jsonBytes(data)), throwsFormatException);
    data['version'] = 3;
    fields['hasMixedImages'] = true;
    final previous = codec.decode(jsonBytes(data)).chapters.single;
    expect(previous.hasMixedImages, isTrue);
    expect(previous.requiresSpatialLayout, isFalse);
    fields.remove('hasMixedImages');
    expect(() => codec.decode(jsonBytes(data)), throwsFormatException);
    data['version'] = 2;
    final legacy = codec.decode(jsonBytes(data)).chapters.single;
    expect(legacy.hasMixedImages, isFalse);
    expect(legacy.text, longBook(2).chapters.single.text);
    fields['hasMixedImages'] = true;
    expect(() => codec.decode(jsonBytes(data)), throwsFormatException);
  });

  test('style references reject invalid indices, cycles, unknown fields and content nodes', () {
    final codec = FlowDocumentCodec();
    final bytes = codec.encode(longBook(2));
    for (final mutate in <void Function(Map<String, dynamic>)>[
      (root) => root['styles'][0] = {'t': 'style', 'v': 0},
      (root) => root['styles'][0] = {'t': 'style', 'v': 999},
      (root) => root['styles'][0] = {'t': 'style', 'v': -1},
      (root) => root['styles'][0] = {'t': 'style', 'v': 0.5},
      (root) => root['styles'][0] = {'t': 'style', 'v': '0'},
      (root) => root['styles'][0] = {'t': 'style', 'v': 0, 'extra': true},
      (root) => root['styles'][0] = {
        't': 'FlowBlock.divider',
        'v': <String, Object?>{},
      },
      (root) => root['styles'][0] = {
        't': 'FlowLength',
        'v': {
          'value': -1,
          'unit': {'t': 'FlowLengthUnit', 'v': 'pixels'},
        },
      },
    ]) {
      final root = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      mutate(root);
      expect(() => codec.decode(jsonBytes(root)), throwsFormatException);
    }
    expect(codec.decode(bytes).chapters.single.blocks, hasLength(2));
  });

  test('compact fields preserve explicit resets and reject missing required or unknown fields', () {
    final document = FlowDocument(
      publicationId: 'reset',
      chapters: [
        const FlowChapter(
          index: 0,
          title: '',
          sourceKey: 'reset:body',
          text: 'Text',
          blocks: [
            FlowBlock.text(
              [
                FlowInline(
                  text: 'Text',
                  fontFamilies: [],
                  decorationLines: {},
                  fontStyle: FlowFontStyle.normal,
                  fontWeight: 400,
                ),
              ],
              rightToLeft: false,
              markerSeparator: '',
              fontFamilies: [],
            ),
          ],
        ),
      ],
    );
    final codec = FlowDocumentCodec();
    final bytes = codec.encode(document);
    final restored = codec.decode(bytes).chapters.single.blocks.single;
    expect(restored.rightToLeft, isFalse);
    expect(restored.markerSeparator, '');
    expect(restored.fontFamilies, isEmpty);
    expect(restored.inlines.single.fontFamilies, isEmpty);
    expect(restored.inlines.single.decorationLines, isEmpty);
    expect(restored.inlines.single.fontStyle, FlowFontStyle.normal);
    expect(restored.inlines.single.fontWeight, 400);
    for (final mutate in <void Function(Map<String, dynamic>)>[
      (root) =>
          root['document']['v']['chapters'][0]['v']['blocks'][0]['v']['inlines'][0]['v']
              .remove('text'),
      (root) =>
          root['document']['v']['chapters'][0]['v']['blocks'][0]['v']['inlines'][0]['v']['emphasized'] =
              null,
      (root) =>
          root['document']['v']['chapters'][0]['v']['blocks'][0]['v']['inlines'][0]['v']['unknown'] =
              false,
    ]) {
      final root = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      mutate(root);
      expect(() => codec.decode(jsonBytes(root)), throwsFormatException);
    }
  });

  test('encoding also enforces physical JSON depth after wrapper nodes are excluded from logical counts', () {
    FlowBlock block = FlowBlock.text(const [FlowInline(text: 'Deep')]);
    for (var i = 0; i < 200; i++) {
      block = FlowBlock.group([block]);
    }
    final document = FlowDocument(
      publicationId: 'deep',
      chapters: [
        FlowChapter(
          index: 0,
          title: '',
          sourceKey: 'deep:body',
          text: 'Deep',
          blocks: [block],
        ),
      ],
    );
    expect(
      () => FlowDocumentCodec().encode(document),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'reason',
          'Internal document nesting exceeded',
        ),
      ),
    );
  });

  test('style sharing does not remove the global content node budget', () {
    final document = FlowDocument(
      publicationId: 'excessive',
      chapters: [
        FlowChapter(
          index: 0,
          title: '',
          sourceKey: 'excessive:body',
          text: 'Content',
          inlines: List.filled(
            60000,
            const FlowInline(
              text: 'Content',
              emphasized: true,
              strong: true,
              underlined: true,
              struckThrough: true,
              monospace: true,
              fontFamilies: ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J'],
            ),
          ),
        ),
      ],
    );
    expect(
      () => FlowDocumentCodec().encode(document),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'reason',
          'Internal document complexity exceeded',
        ),
      ),
    );
  });
}
