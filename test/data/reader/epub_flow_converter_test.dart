import 'dart:typed_data';
import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:fbooks/data/reader/flow_document_codec.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/epub_conversion_fixture.dart';

Iterable<FlowBlock> blocks(Iterable<FlowBlock> source) sync* {
  for (final block in source) {
    yield block;
    yield* blocks(block.children);
  }
}

void main() {
  test('浮动图文经分章缓存保留左右侧、图注、清除及书内链接', () async {
    final converted = await EpubFlowConverter().convert(
      epubConversionFixture(
        first:
            '<style>.side{float:right;margin:2px 7px;width:25%}</style>'
            '<body><p><a href="b.xhtml"><img class="side" src="../images/pixel.gif"/></a>开头</p>'
            '<figure style="float:left;width:90px"><a href="b.xhtml"><img src="../images/pixel.gif"/></a>'
            '<figcaption>图<strong>注</strong></figcaption></figure>'
            '<p style="clear:both">下段</p></body>',
      ),
    );
    final chapter = await converted.book.chapter(0);
    final codec = FlowDocumentCodec();
    final parts = codec.encodeChapterParts(
      chapter,
      compact: true,
      deriveChapterText: true,
      shareShapeStyles: true,
    );
    final restored = await codec.decodeChapterParts(
      parts.chapterBytes,
      readResource: (hash, _) async => parts.resources[hash]!,
    );
    final runs = blocks(restored.blocks).expand((block) => block.inlines);
    final pictures = runs.where((r) => r.isImage).toList();
    expect(pictures.first.floating?.side, FlowFloatSide.right);
    expect(pictures.first.floating?.margin?.leftToRight.left?.value, 7);
    expect(pictures.first.linkTarget?.chapterIndex, 1);
    expect(pictures.last.floating?.side, FlowFloatSide.left);
    expect(pictures.last.floating?.figure, isTrue);
    expect(pictures.last.linkTarget?.chapterIndex, 1);
    expect(pictures.last.imageLayout?.width?.value, 90);
    expect(runs.where((r) => r.clear != null).single.clear, FlowClear.both);
    expect(FlowTextIndex(restored).text, '开头图注下段');
    expect(
      FlowTextIndex(restored).revision,
      FlowTextIndex(await converted.book.chapter(0, textOnly: true)).revision,
    );
    expect(parts.resources, hasLength(1));
  });

  test('正文媒体在章节缓存往返后保留顺序和索引，控件不进入搜索正文', () async {
    final converted = await EpubFlowConverter().convert(
      epubConversionFixture(
        first: '<p>前<audio src="a.mp3" title="歌" autoplay></audio>中'
            '<video aria-label="片"><source src="v.mp4"></video>后</p>',
      ),
    );
    final chapter = await converted.book.chapter(0);
    final codec = FlowDocumentCodec();
    final parts = codec.encodeChapterParts(
      chapter,
      compact: true,
      deriveChapterText: true,
      shareShapeStyles: true,
    );
    final restored = await codec.decodeChapterParts(
      parts.chapterBytes,
      readResource: (_, _) async => fail('媒体不应写入章节资源'),
    );
    final spans = blocks(restored.blocks).expand((block) => block.inlines);
    expect(spans.map((span) => span.media ?? span.text), [
      '前',
      (chapter: 0, index: 0, video: false, label: '歌'),
      '中',
      (chapter: 0, index: 1, video: true, label: '片'),
      '后',
    ]);
    expect(restored.text, '前中后');
  });

  test('input cannot spoof a reader formula tag or manufacture protected formula content', () async {
    final converted = await EpubFlowConverter().convert(
      epubConversionFixture(
        first: '<body><p><fbooks-formula data-tex="untrusted">Literal source</fbooks-formula></p></body>',
      ),
    );
    final chapter = await converted.book.chapter(0);
    expect(chapter.text, 'Literal source');
    expect(
      blocks(chapter.blocks)
          .where((block) => block.kind == FlowBlockKind.formula),
      isEmpty,
    );
    expect(
      blocks(chapter.blocks)
          .expand((block) => block.inlines)
          .where((run) => run.formula != null),
      isEmpty,
    );
  });
  test(
    'missing optional resources remain explicit while readable text survives',
    () async {
      final archive = ZipDecoder().decodeBytes(epubConversionFixture());
      final opf = utf8
          .decode(archive.findFile('OPS/book.opf')!.content)
          .replaceFirst(
            '</manifest>',
            '<item id="missing" href="missing.gif" media-type="image/gif"/></manifest>',
          );
      archive.addFile(ArchiveFile.string('OPS/book.opf', opf));
      final converted = await EpubFlowConverter().convert(
        Uint8List.fromList(ZipEncoder().encode(archive)),
      );
      expect(converted.unavailableResources, {'missing.gif'});
      expect((await converted.book.chapter(0)).text, contains('First 中文 bold'));
    },
  );
  test(
    'navigation in a nested folder retains source order and relative anchors',
    () async {
      final archive = ZipDecoder().decodeBytes(epubConversionFixture());
      String text(String name) => utf8.decode(archive.findFile(name)!.content);
      archive.addFile(
        ArchiveFile.string(
          'OPS/book.opf',
          text('OPS/book.opf')
              .replaceFirst('href="toc.ncx"', 'href="nav/toc.ncx"'),
        ),
      );
      archive.addFile(
        ArchiveFile.string(
          'OPS/nav/toc.ncx',
          text('OPS/toc.ncx').replaceAll('src="text/', 'src="../text/'),
        ),
      );
      final conversion = await EpubFlowConverter().convert(
        Uint8List.fromList(ZipEncoder().encode(archive)),
      );
      final toc = conversion.book.document('book').tableOfContents;
      expect(toc.map((entry) => entry.chapterIndex), [1, 0]);
      expect(toc.map((entry) => entry.anchor), ['target', 'first']);
    },
  );

  test('XML depth and symbolic links reject the package before third party parsing', () async {
    final xml =
        '${List.filled(140, '<node>').join()}Deep${List.filled(140, '</node>').join()}';
    final archive = ZipDecoder().decodeBytes(epubConversionFixture());
    archive.addFile(ArchiveFile.string('deep.xml', xml));
    await expectLater(
      EpubFlowConverter().convert(
        Uint8List.fromList(ZipEncoder().encode(archive)),
      ),
      throwsFormatException,
    );
    final linked = ZipDecoder().decodeBytes(epubConversionFixture());
    linked.addFile(ArchiveFile.string('link', '')..symbolicLink = '../outside');
    await expectLater(
      EpubFlowConverter().convert(
        Uint8List.fromList(ZipEncoder().encode(linked)),
      ),
      throwsFormatException,
    );
  });

  test(
    'spine order is independent of navigation and package identities survive',
    () async {
      final bytes = epubConversionFixture();
      final original = Uint8List.fromList(bytes);
      final conversion = await EpubFlowConverter().convert(bytes);
      final document = conversion.book.document('book');
      expect(document.pageDirection, FlowReadingDirection.rightToLeft);
      expect(document.chapters.map((chapter) => chapter.sourceKey), [
        'epub:OPS/text/a.xhtml#',
        'epub:OPS/text/b.xhtml#',
      ]);
      expect(document.tableOfContents.map((entry) => entry.chapterIndex), [
        1,
        0,
      ]);
      expect(document.tableOfContents.map((entry) => entry.anchor), [
        'target',
        'first',
      ]);
      final first = await conversion.book.chapter(0);
      final second = await conversion.book.chapter(1);
      expect(first.transitionalHtml, isNull);
      expect(second.transitionalHtml, isNull);
      expect(first.text, startsWith('First 中文 bold'));
      expect(second.text, startsWith('Second target'));
      expect(bytes, original);
    },
  );

  test(
    'semantic output retains text images links and decorative list numbering',
    () async {
      final conversion = await EpubFlowConverter().convert(
        epubConversionFixture(),
      );
      final chapter = await conversion.book.chapter(0);
      final all = blocks(chapter.blocks).toList();
      expect(
        all
            .where((block) => block.kind == FlowBlockKind.image)
            .single
            .imageBytes,
        isNotEmpty,
      );
      final item = all.singleWhere(
        (block) => block.kind == FlowBlockKind.listItem,
      );
      expect(item.markerMode, FlowListMarkerMode.decoration);
      expect(item.marker, contains('3'));
      expect(chapter.text, isNot(contains('3.')));
      final link = all
          .expand((block) => block.inlines)
          .singleWhere((run) => run.text == 'Next')
          .linkTarget!;
      expect(link.chapterIndex, 1);
      expect(link.anchor, 'target');
      final destination = (await conversion.book.linkContent(link))!;
      final target = FlowTextIndex(await conversion.book.chapter(1));
      expect(
        target.validate(destination.locator.textRange!),
        TextRangeStatus.resolved,
      );
      expect(destination.locator.textRange!.start, 0);
    },
  );

  test(
    'out of boundary styles and active content preserve readable source order',
    () async {
      final conversion = await EpubFlowConverter().convert(
        epubConversionFixture(),
      );
      final chapter = await conversion.book.chapter(0);
      expect(chapter.text, contains('Beyond boundary'));
      expect(chapter.text, isNot(contains('POISON')));
      expect(
        conversion.notices['text/a.xhtml'],
        containsAll(EpubConversionNotice.values),
      );
      final all = blocks(chapter.blocks);
      expect(
        all
            .expand((block) => block.inlines)
            .firstWhere((run) => run.text.contains('First'))
            .fontStyle,
        FlowFontStyle.italic,
      );
      expect(
        chapter.text.indexOf('First'),
        lessThan(chapter.text.indexOf('Beyond')),
      );
    },
  );

  test('search without resources retains reading revision and missing targets fail', () async {
    final conversion = await EpubFlowConverter().convert(
      epubConversionFixture(),
    );
    final reading = await conversion.book.chapter(0);
    final search = await conversion.book.chapter(0, textOnly: true);
    expect(search.text, reading.text);
    expect(FlowTextIndex(search).revision, FlowTextIndex(reading).revision);
    for (final anchor in ['missing', 'duplicate']) {
      expect(
        await conversion.book.linkContent(
          FlowLinkTarget(chapterIndex: 1, anchor: anchor),
        ),
        isNull,
      );
    }
  });

  test(
    'external and traversing resources cannot enter semantic images or links',
    () async {
      final conversion = await EpubFlowConverter().convert(
        epubConversionFixture(
          first: '<body><p>Safe</p><img src="https://example.invalid/a.png"/><img src="../../../outside.png"/><a href="file:///outside">Outside</a></body>',
        ),
      );
      final chapter = await conversion.book.chapter(0);
      expect(
        blocks(chapter.blocks)
            .where((block) => block.kind == FlowBlockKind.image)
            .every((block) => block.imageBytes == null),
        isTrue,
      );
      expect(
        blocks(chapter.blocks)
            .expand((block) => block.inlines)
            .where((run) => run.linkTarget != null),
        isEmpty,
      );
      expect(chapter.text, contains('Safe'));
    },
  );

  test(
    'invalid spine rejects conversion and the same converter can recover',
    () async {
      final converter = EpubFlowConverter();
      await expectLater(
        converter.convert(
          epubConversionFixture(spine: '<itemref idref="missing"/>'),
        ),
        throwsFormatException,
      );
      final valid = await converter.convert(epubConversionFixture());
      expect((await valid.book.chapter(0)).blocks, isNotEmpty);
    },
  );

  test(
    'archive traversal and malformed encryption declarations are rejected',
    () async {
      for (final name in [
        '../outside',
        '/absolute',
        'C:/drive',
        'META-INF/encryption.xml',
      ]) {
        await expectLater(
          EpubFlowConverter().convert(epubConversionFixture(extraName: name)),
          throwsFormatException,
        );
      }
    },
  );

  test('expanded entry budget rejects declared size without allocating its content', () async {
    final bytes = epubConversionFixture();
    final data = ByteData.sublistView(bytes);
    for (var offset = 0; offset < bytes.length - 46; offset++) {
      if (data.getUint32(offset, Endian.little) == 0x02014b50) {
        data.setUint32(
          offset + 24,
          EpubFlowConverter.maxEntryBytes + 1,
          Endian.little,
        );
        break;
      }
    }
    await expectLater(
      EpubFlowConverter().convert(bytes),
      throwsFormatException,
    );
  });

  test('deep markup fails before recursive projection', () async {
    final nested =
        '${List.filled(140, '<div>').join()}Deep${List.filled(140, '</div>').join()}';
    await expectLater(
      EpubFlowConverter().convert(epubConversionFixture(first: nested)),
      throwsFormatException,
    );
  });
}
