import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:fbooks/data/reader/epub_style_resolver.dart';
import 'package:fbooks/data/reader/flow_document_codec.dart';
import 'package:fbooks/data/reader/html_flow_book.dart';
import 'package:fbooks/domain/reading/converted_flow_book.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/epub_conversion_fixture.dart';

void main() {
  test(
    'scoped source preserves complete encoded chapters and navigation',
    () async {
      final bytes = epubConversionFixture(
        first:
            '<html><head><title>Source title</title></head><body>'
            '<h1 id="heading">Heading</h1><p onclick="bad()">中文 source '
            '<a epub:type="noteref" href="b.xhtml#target">note</a></p>'
            '<script>bad()</script></body></html>',
      );
      final eager = await EpubFlowConverter().convert(bytes);
      final expected = await eager.book.snapshot('book');
      late HtmlFlowBook escaped;
      final actual = await EpubFlowConverter().use(bytes, (conversion) async {
        escaped = conversion.book;
        expect(escaped.readMarkup, isNotNull);
        final markup = await escaped.readMarkup!('text/a.xhtml');
        expect(await escaped.readMarkup!('text/a.xhtml'), markup);
        expect(markup, isNot(contains('bad()')));
        expect(conversion.notices, eager.notices);
        expect(conversion.unavailableResources, eager.unavailableResources);
        expect(
          escaped
              .document('book')
              .chapters
              .map((chapter) => chapter.estimatedCharacterCount),
          eager.book
              .document('book')
              .chapters
              .map((chapter) => chapter.estimatedCharacterCount),
        );
        return escaped.snapshot('book');
      });
      final codec = FlowDocumentCodec();
      expect(codec.encode(actual.document), codec.encode(expected.document));
      expect(actual.anchors, expected.anchors);
      expect(actual.chapterKeyPrefixes, expected.chapterKeyPrefixes);
      expect(
        actual.footnotes[1]['target']!.text,
        expected.footnotes[1]['target']!.text,
      );
      expect(
        actual.document.tableOfContents.map(
          (entry) => (entry.title, entry.chapterIndex, entry.anchor),
        ),
        expected.document.tableOfContents.map(
          (entry) => (entry.title, entry.chapterIndex, entry.anchor),
        ),
      );
      await expectLater(escaped.chapter(0), throwsStateError);
      expect(() => escaped.readResource!('images/pixel.gif'), throwsStateError);
      expect(() => escaped.readCss!('styles/main.css'), throwsStateError);
      await expectLater(
        escaped.linkContent(
          const FlowLinkTarget(chapterIndex: 1, anchor: 'target'),
        ),
        throwsStateError,
      );
    },
  );

  test(
    'consumer failure closes source and a fresh scoped conversion succeeds',
    () async {
      final bytes = epubConversionFixture();
      late HtmlFlowBook escaped;
      final failure = StateError('disk write failed');
      await expectLater(
        EpubFlowConverter().use<ConvertedFlowBookIndex>(bytes, (
          conversion,
        ) async {
          escaped = conversion.book;
          return escaped.snapshotTo(
            'book',
            writeChapter: (_) async => throw failure,
          );
        }),
        throwsA(same(failure)),
      );
      await expectLater(escaped.chapter(1), throwsStateError);
      final recovered = await EpubFlowConverter().use(
        bytes,
        (conversion) => conversion.book.snapshot('book'),
      );
      expect(recovered.document.chapters, hasLength(2));
      expect(recovered.document.chapters.first.text, contains('First 中文 bold'));
    },
  );

  test(
    'stored ZIP entries remain readable after releasing decoded content',
    () async {
      final bytes = epubConversionFixture();
      final archive = ZipDecoder().decodeBytes(bytes);
      for (final file in archive) {
        file.compression = CompressionType.none;
      }
      final stored = Uint8List.fromList(ZipEncoder().encode(archive));
      final expected = await (await EpubFlowConverter().convert(stored)).book
          .snapshot('book');
      final actual = await EpubFlowConverter().use(stored, (conversion) async {
        final source = conversion.book.readMarkup!;
        final first = await source('text/a.xhtml');
        expect(await source('text/a.xhtml'), first);
        expect(await source('text/a.xhtml'), first);
        return conversion.book.snapshot('book');
      });
      expect(
        FlowDocumentCodec().encode(actual.document),
        FlowDocumentCodec().encode(expected.document),
      );
    },
  );

  test('scoped CSS and shared image bytes survive entry-cache release', () async {
    final archive = ZipDecoder().decodeBytes(epubConversionFixture());
    archive.addFile(
      ArchiveFile.string(
        'OPS/text/b.xhtml',
        '<html><head><link rel="stylesheet" href="../styles/main.css"/></head>'
            '<body><p id="target">Second target</p>'
            '<img src="../images/pixel.gif" alt="Shared pixel"/></body></html>',
      ),
    );
    final bytes = Uint8List.fromList(ZipEncoder().encode(archive));
    final eager = await EpubFlowConverter().convert(bytes);
    final expected = await eager.book.snapshot('book');
    final actual = await EpubFlowConverter().use(bytes, (conversion) async {
      expect(conversion.book.styles, isEmpty);
      for (final key in eager.book.styles.keys) {
        expect(conversion.book.readCss!(key), eager.book.styles[key]);
      }
      expect(conversion.book.resources, isEmpty);
      expect(conversion.book.readResource, isNotNull);
      for (final key in eager.book.resources.keys) {
        final resource = conversion.book.readResource!(key)!;
        expect(resource.bytes, eager.book.resources[key]!.bytes);
        expect(resource.mimeType, eager.book.resources[key]!.mimeType);
        expect(
          resource.bytes.lengthInBytes,
          resource.bytes.buffer.lengthInBytes,
        );
      }
      // 同一图像与样式跨章使用，来源条目可重读但渲染字节不依赖其解压缓存。
      final first = await conversion.book.chapter(0);
      final second = await conversion.book.chapter(1);
      bool hasImage(List<FlowBlock> nodes) => nodes.any(
        (block) => block.imageBytes != null || hasImage(block.children),
      );
      expect(hasImage(first.blocks), isTrue);
      expect(hasImage(second.blocks), isTrue);
      return conversion.book.snapshot('book');
    });
    expect(
      FlowDocumentCodec().encode(actual.document),
      FlowDocumentCodec().encode(expected.document),
    );
  });

  test('scoped optional resource failures retain the same diagnostics and fallback', () async {
    final archive = ZipDecoder().decodeBytes(epubConversionFixture());
    final opf = utf8
        .decode(archive.findFile('OPS/book.opf')!.content)
        .replaceFirst(
          '</manifest>',
          '<item id="missing-css" href="styles/missing.css" media-type="text/css"/>'
              '<item id="missing-image" href="images/missing.png" media-type="image/png"/></manifest>',
        );
    archive.addFile(ArchiveFile.string('OPS/book.opf', opf));
    final bytes = Uint8List.fromList(ZipEncoder().encode(archive));
    final eager = await EpubFlowConverter().convert(bytes);
    final expected = await eager.book.snapshot('book');
    final actual = await EpubFlowConverter().use(bytes, (conversion) async {
      expect(conversion.unavailableResources, {
        'styles/missing.css',
        'images/missing.png',
      });
      expect(conversion.unavailableResources, eager.unavailableResources);
      return conversion.book.snapshot('book');
    });
    expect(
      FlowDocumentCodec().encode(actual.document),
      FlowDocumentCodec().encode(expected.document),
    );
  });

  test(
    'lazy CSS preserves full layout and applies during text-only search',
    () async {
      final reads = <String>[];
      const css = 'p { font-style: italic; white-space: pre-wrap; }';
      HtmlFlowBook make({bool lazy = false}) => HtmlFlowBook(
        formatKey: 'css',
        inspection: const PublicationInspection(),
        files: const [
          MapEntry(
            'a.xhtml',
            '<head><link rel="stylesheet" href="a.css"/></head><body><p>A  B</p></body>',
          ),
        ],
        styles: lazy ? const {} : const {'a.css': css},
        preserveBlockStyles: true,
        readCss: lazy
            ? (name) {
                reads.add(name);
                return css;
              }
            : null,
      );
      final expected = await make().snapshot('book');
      final lazy = make(lazy: true);
      final actual = await lazy.snapshot('book');
      expect(
        FlowDocumentCodec().encode(actual.document),
        FlowDocumentCodec().encode(expected.document),
      );
      expect(reads, ['a.css']);
      final search = await lazy.chapter(0, textOnly: true);
      expect(search.text, actual.document.chapters.single.text);
      expect(reads, ['a.css', 'a.css']);
      expect(lazy.styles, isEmpty);
    },
  );

  test('binary reads are shared inside one chapter, reloaded across chapters and absent in search', () async {
    final pixel = ZipDecoder()
        .decodeBytes(epubConversionFixture())
        .findFile('OPS/images/pixel.gif')!
        .content;
    final reads = <String>[];
    final book = HtmlFlowBook(
      formatKey: 'lazy',
      inspection: const PublicationInspection(),
      files: const [
        MapEntry('a.xhtml', '<p>Alpha</p><img src="a.gif"/><img src="a.gif"/>'),
        MapEntry('b.xhtml', '<p>Beta</p><img src="b.gif"/>'),
      ],
      readResource: (name) {
        reads.add(name);
        return (bytes: pixel, mimeType: 'image/gif');
      },
    );
    final first = await book.chapter(0);
    expect(reads, ['a.gif']);
    await book.chapter(1);
    await book.chapter(0);
    expect(reads, ['a.gif', 'b.gif', 'a.gif']);
    final search = await book.chapter(0, textOnly: true);
    expect(search.text, first.text);
    expect(reads, ['a.gif', 'b.gif', 'a.gif']);
    expect(book.resources, isEmpty);
  });

  test('lazy SVG raster references produce the same embedded image as eager resources', () async {
    final pixel = ZipDecoder()
        .decodeBytes(epubConversionFixture())
        .findFile('OPS/images/pixel.gif')!
        .content;
    final resources = <String, EpubStyleResource>{
      'wrapper.svg': (
        bytes: Uint8List.fromList(
          utf8.encode(
            '<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10">'
            '<image href="pixel.gif" width="10" height="10"/></svg>',
          ),
        ),
        mimeType: 'image/svg+xml',
      ),
      'pixel.gif': (bytes: pixel, mimeType: 'image/gif'),
    };
    HtmlFlowBook make({bool lazy = false}) => HtmlFlowBook(
      formatKey: 'svg',
      inspection: const PublicationInspection(),
      files: const [
        MapEntry('a.xhtml', '<p>Before</p><img src="wrapper.svg" alt="SVG"/>'),
      ],
      resources: lazy ? const {} : resources,
      readResource: lazy ? (name) => resources[name] : null,
    );
    final expected = await make().snapshot('book');
    final actual = await make(lazy: true).snapshot('book');
    expect(
      FlowDocumentCodec().encode(actual.document),
      FlowDocumentCodec().encode(expected.document),
    );
    bool hasSvg(List<FlowBlock> blocks) => blocks.any(
      (block) =>
          block.imageMediaType == 'image/svg+xml' && block.imageBytes != null ||
          hasSvg(block.children),
    );
    expect(hasSvg(actual.document.chapters.single.blocks), isTrue);
  });

  test('decoded cache evicts over budget and oversized resources bypass it', () async {
    final archive = ZipDecoder().decodeBytes(epubConversionFixture());
    final limit = EpubFlowConverter.maxResourceCacheBytes;
    final sizes = {
      'a.png': limit ~/ 2 + 1,
      'b.png': limit ~/ 2 + 1,
      'large.png': limit + 1,
    };
    final entries = StringBuffer();
    for (final entry in sizes.entries) {
      archive.addFile(
        ArchiveFile(
          'OPS/images/${entry.key}',
          entry.value,
          Uint8List(entry.value),
        ),
      );
      entries.write(
        '<item id="${entry.key}" href="images/${entry.key}" media-type="image/png"/>',
      );
    }
    archive.addFile(
      ArchiveFile.string(
        'OPS/book.opf',
        utf8
            .decode(archive.findFile('OPS/book.opf')!.content)
            .replaceFirst('</manifest>', '$entries</manifest>'),
      ),
    );
    final bytes = Uint8List.fromList(ZipEncoder().encode(archive));
    await EpubFlowConverter().use(bytes, (conversion) async {
      final read = conversion.book.readResource!;
      expect(conversion.book.resources, isEmpty);
      final first = read('images/a.png')!;
      expect(identical(first.bytes, read('images/a.png')!.bytes), isTrue);
      read('images/b.png');
      final reloaded = read('images/a.png')!;
      expect(reloaded.bytes, first.bytes);
      expect(identical(reloaded.bytes, first.bytes), isFalse);
      final large = read('images/large.png')!;
      expect(large.bytes.length, limit + 1);
      expect(identical(large.bytes, read('images/large.png')!.bytes), isFalse);
      expect(identical(reloaded.bytes, read('images/a.png')!.bytes), isTrue);
    });
  });

  HtmlFlowBook lazy(List<String> reads) => HtmlFlowBook(
    formatKey: 'lazy',
    files: const [MapEntry('a.html', ''), MapEntry('b.html', '')],
    inspection: const PublicationInspection(),
    readMarkup: (name) async {
      reads.add(name);
      return name == 'a.html'
          ? '<p>First <a epub:type="noteref" href="b.html#note">note</a></p>'
          : '<p id="note">Second note</p>';
    },
  );

  test(
    'source reads wait for consumer and reread only footnote chapters',
    () async {
      final reads = <String>[];
      final gate = Completer<void>();
      final delivered = Completer<void>();
      final pending = lazy(reads).snapshotTo(
        'book',
        writeChapter: (chapter) async {
          if (chapter.index == 0) {
            delivered.complete();
            await gate.future;
          }
        },
      );
      await delivered.future;
      expect(reads, ['a.html']);
      gate.complete();
      final index = await pending;
      expect(reads, ['a.html', 'b.html', 'b.html']);
      expect(index.footnotes[1]['note']!.text, 'Second note');
      expect(
        index.document.chapters.every((chapter) => chapter.text.isEmpty),
        isTrue,
      );
      expect(index.canonicalTextDigests, hasLength(2));
    },
  );

  test('cancelled conversion does not request later chapter source', () async {
    final reads = <String>[];
    var cancelled = false;
    await expectLater(
      lazy(reads).snapshotTo(
        'book',
        isCancelled: () => cancelled,
        writeChapter: (_) async {
          cancelled = true;
        },
      ),
      throwsA(isA<FlowConversionCancelled>()),
    );
    expect(reads, ['a.html']);
  });

  test('source read failure propagates without a finished index', () async {
    final reads = <String>[];
    final failure = FormatException('source unavailable');
    final book = HtmlFlowBook(
      formatKey: 'lazy',
      files: const [MapEntry('a.html', ''), MapEntry('b.html', '')],
      inspection: const PublicationInspection(),
      readMarkup: (name) async {
        reads.add(name);
        if (name == 'b.html') throw failure;
        return '<p>First</p>';
      },
    );
    final written = <int>[];
    await expectLater(
      book.snapshotTo(
        'book',
        writeChapter: (chapter) async {
          written.add(chapter.index);
        },
      ),
      throwsA(same(failure)),
    );
    expect(reads, ['a.html', 'b.html']);
    expect(written, [0]);
  });
}
