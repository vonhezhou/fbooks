import 'dart:convert';
import 'dart:io';

import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as parser;

import '../../support/epub_conversion_fixture.dart';
import '../../support/layout_fixture.dart';
import '../../support/epub_obfuscated_font_fixture.dart';
import '../../support/minimal_font_fixture.dart';

void main() {
  late File file;
  final converter = EpubFlowConverter();

  setUp(() async {
    final dir = await Directory.systemTemp.createTemp('web-chapter-');
    addTearDown(() => dir.delete(recursive: true));
    file = File('${dir.path}/sample.epub');
  });

  test('原版只使用宿主生成的分页、播放、图片和高亮标记', () async {
    await file.writeAsBytes(
      epubConversionFixture(
        first: '''
      <head><style data-fbooks-pages data-fbooks-highlights>p{color:red}</style></head>
      <body><p data-fbooks-play="旧入口" data-fbooks-image="3" data-name="keep">正文</p>
      <audio title="听">回<style>b{color:red}</style><a href="b.xhtml#two">退</a><svg><title>插图</title></svg></audio>
      <img src="../images/pixel.gif"/></body>
    ''',
      ),
    );
    await converter.useWebChapter(file, 0, (chapter) async {
      final doc = parser.parse(
        utf8.decode(chapter.read(chapter.location)!.bytes),
      );
      expect(
        doc.querySelectorAll('[data-fbooks-pages],[data-fbooks-highlights]'),
        isEmpty,
      );
      expect(doc.querySelector('style')!.text, 'p{color:red}');
      expect(doc.querySelector('p')!.attributes['data-name'], 'keep');
      expect(doc.querySelectorAll('[data-fbooks-play]').single.text, '回退');
      expect(chapter.links.single.mediaIndex, 0);
      expect(
        doc.querySelectorAll('[data-fbooks-image]').single.localName,
        'img',
      );
    });
  });

  test('书内链接只接受可唯一匹配的本书路径，拒绝原书伪造的编号', () async {
    await file.writeAsBytes(epubConversionFixture(first: '''
      <a href="?fbooks-link=1">forged</a>
      <a href="b.xhtml">ambiguous</a>
      <a href="b.xhtml#two" target="_blank" download>second</a>
      <a href="b.xhtml#duplicate">duplicate</a>
      <a href="//example.invalid/book.xhtml">outside</a>
      <a href="#%FF">invalid</a>
    '''));
    await converter.useWebChapter(file, 0, (chapter) async {
      final html = utf8.decode(chapter.read(chapter.location)!.bytes);
      expect(html, contains('href="?fbooks-link=0">second'));
      expect(html, isNot(contains('fbooks-link=1')));
      expect(html, isNot(contains('example.invalid')));
      expect(chapter.links.single.chapterIndex, 2);
      expect(chapter.links.single.anchor, 'two');
    }, chapterKey: 'epub:OPS/text/a.xhtml#', chapterKeys: const [
      'epub:OPS/text/a.xhtml#', 'epub:OPS/text/b.xhtml#one',
      'epub:OPS/text/b.xhtml#two', 'epub:OPS/text/b.xhtml#duplicate',
      'epub:OPS/text/b.xhtml#duplicate',
    ]);
  });

  test('原版按兼容或转换路径匹配章节，拒绝缺失和重复项', () async {
    await file.writeAsBytes(epubConversionFixture());
    for (final key in ['epub:text/b.xhtml#target', 'epub:OPS/text/b.xhtml#']) {
      await converter.useWebChapter(file, 0, (chapter) async {
        expect(chapter.location.path, '/OPS/text/b.xhtml');
      }, chapterKey: key);
    }
    await file.writeAsBytes(
      epubConversionFixture(spine: '<itemref idref="a"/><itemref idref="a"/>'),
    );
    for (final key in ['epub:text/b.xhtml#', 'epub:text/a.xhtml#']) {
      await expectLater(
        converter.useWebChapter(file, 0, (_) async {}, chapterKey: key),
        throwsFormatException,
      );
    }
  });

  test('fixed scaling respects per-spine reflow override', () async {
    for (final reflow in [false, true]) {
      await file.writeAsBytes(
        epubLayoutFixture(
          globalLayout: 'pre-paginated',
          spineProperties: reflow ? 'rendition:layout-reflowable' : '',
        ),
      );
      await converter.useWebChapter(file, 0, (chapter) async {
        expect(chapter.isFixedLayout, !reflow);
        final markup = utf8.decode(chapter.read(chapter.location)!.bytes);
        expect(markup.contains('name="viewport"'), reflow);
        if (reflow) {
          expect(markup, contains('width=device-width, initial-scale=1'));
        }
      });
    }
  });

  test(
    'author heading and styles survive without active markup or redirects',
    () async {
      await file.writeAsBytes(
        epubConversionFixture(
          first: '''
    <html><head><base href="https://invalid.example"/><meta http-equiv="refresh" content="0"/>
    <meta name="viewport" content="width=600"/><link rel="stylesheet" href="../styles/main.css"/>
    <link rel="preconnect" href="https://invalid.example"/></head>
    <body><h1>書名</h1><p onclick="bad()" style="writing-mode:vertical-rl">文</p>
    <script>bad()</script><iframe>bad()</iframe><a ping="bad()">頁</a></body></html>''',
        ),
      );
      await converter.useWebChapter(file, 0, (chapter) async {
        final page = chapter.read(chapter.location)!;
        final markup = utf8.decode(page.bytes);
        expect(markup, contains('<h1>書名</h1>'));
        expect(markup, contains('writing-mode:vertical-rl'));
        expect(markup, contains('width=600'));
        expect(markup, isNot(contains('width=device-width')));
        expect(markup, contains('../styles/main.css'));
        for (final token in [
          'bad()',
          'refresh',
          'invalid.example',
          'onclick',
        ]) {
          expect(markup, isNot(contains(token)));
        }
      });
    },
  );

  test(
    'only current spine and declared local resources are served until close',
    () async {
      await file.writeAsBytes(epubConversionFixture());
      final old = await converter.useWebChapter(file, 0, (chapter) async {
        final url = chapter.location;
        for (final ref in [
          'b.xhtml',
          '../book.opf',
          '../../unused.txt',
          '../images/pixel.gif?other',
          'https://example.invalid/a',
          'file:///tmp/a',
          '//other/OPS/images/pixel.gif',
          '../images/%252fpixel.gif',
        ]) {
          expect(chapter.read(url.resolve(ref)), isNull, reason: ref);
        }
        final css = chapter.read(url.resolve('../styles/main.css'))!;
        expect(utf8.decode(css.bytes), contains('display:grid'));
        final image = url.resolve('../images/pixel.gif');
        expect(chapter.read(image)!.mimeType, 'image/gif');
        expect(chapter.read(image)!.bytes.take(3), ascii.encode('GIF'));
        return chapter;
      });
      expect(() => old.read(old.location), throwsStateError);
      await converter.useWebChapter(file, 1, (chapter) async {
        expect(
          chapter.read(old.location.resolve('../images/pixel.gif')),
          isNull,
        );
        expect(
          utf8.decode(chapter.read(chapter.location)!.bytes),
          contains('Second target'),
        );
      });
    },
  );

  test('decodes declared fonts with percent-encoded names', () async {
    await file.writeAsBytes(obfuscatedFontFixture(fontName: '書 字.ttf'));
    await converter.useWebChapter(file, 0, (chapter) async {
      final font = chapter.read(
        chapter.location.resolve('../fonts/書%20字.ttf'),
      )!;
      expect(font.bytes.take(containerFont().length), containerFont());
    });
  });

  test(
    'failure releases the chapter and normal reading can reopen the book',
    () async {
      await file.writeAsBytes(epubConversionFixture());
      await expectLater(
        converter.useWebChapter(file, 9, (_) async {}),
        throwsFormatException,
      );
      late EpubWebChapter failed;
      await expectLater(
        converter.useWebChapter(file, 0, (chapter) async {
          failed = chapter;
          throw StateError('view closed');
        }),
        throwsStateError,
      );
      expect(() => failed.read(failed.location), throwsStateError);
      await converter.useFile(file, (conversion) async {
        expect((await conversion.book.chapter(0)).text, contains('First 中文'));
      });
    },
  );
}
