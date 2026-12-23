import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:fbooks/application/reader/flow_reading_migration.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/data/reader/converting_flow_reading_session.dart';
import 'package:fbooks/data/reader/epub_book_opener.dart';
import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:fbooks/data/reader/epub_publication_inspector.dart';
import 'package:fbooks/data/reader/local_epub_flow_conversion.dart';
import 'package:fbooks/data/reader/local_flow_conversion_artifacts.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/epub_conversion_fixture.dart';
import '../../support/epub_nav_properties_fixture.dart';
import '../../support/epub_obfuscated_font_fixture.dart';
import '../../support/minimal_font_fixture.dart';

void main() {
  for (final properties in [
    'nav scripted',
    'scripted nav',
    ' nav\t scripted ',
  ]) {
    test(
      'valid navigation tokens preserve original metadata and package bytes: $properties',
      () async {
        final bytes = epubNavPropertiesFixture(properties: properties);
        final original = Uint8List.fromList(bytes);
        final opf = ZipDecoder()
            .decodeBytes(bytes)
            .findFile('OPS/book.opf')!
            .content;
        final book = await openEpubBook(bytes);
        addTearDown(book.epubArchive.clear);
        final archive = ZipDecoder().decodeBytes(bytes);
        final originalEntry = archive.findFile('OPS/book.opf');
        final fromArchive = await openEpubArchive(archive);
        addTearDown(archive.clear);
        expect(identical(fromArchive.epubArchive, archive), isTrue);
        expect(
          identical(archive.findFile('OPS/book.opf'), originalEntry),
          isTrue,
        );
        expect(
          fromArchive.schema!.package!.manifest!.items
              .singleWhere((item) => item.id == 'nav')
              .properties,
          properties,
        );
        expect(archive.findFile('OPS/book.opf')!.content, opf);
        expect(
          book.schema!.package!.manifest!.items
              .singleWhere((item) => item.id == 'nav')
              .properties,
          properties,
        );
        expect(book.epubArchive.findFile('OPS/book.opf')!.content, opf);
        expect(book.getChapters(), isNotEmpty);
        final converted = await EpubFlowConverter().convert(bytes);
        expect(
          converted.book
              .document('book')
              .tableOfContents
              .map((entry) => entry.title),
          ['First', 'Second'],
        );
        expect(bytes, original);
      },
    );
  }
  test(
    'import inspection and formal reading share navigation token handling',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'fbooks-nav-properties-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}/source.epub');
      final bytes = epubNavPropertiesFixture();
      await file.writeAsBytes(bytes);
      final inspected = await EpubPublicationInspector().inspect(
        format: PublicationFormat.epub,
        location: file.uri,
      );
      expect(inspected!.metadata!.title, 'Conversion');
      final publication = Publication(
        id: 'book',
        title: 'Book',
        format: PublicationFormat.epub,
        source: const LibrarySource(
          id: 'local',
          kind: LibrarySourceKind.local,
          name: 'Local',
        ),
        assets: [
          PublicationAsset(
            id: 'asset',
            publicationId: 'book',
            kind: PublicationAssetKind.localFile,
            location: file.uri,
          ),
        ],
      );
      final session = await ConvertingFlowReadingSessionFactory(
        legacy: LocalFlowReadingSessionFactory(),
        converter: () async => LocalEpubFlowConversion(
          LocalFlowConversionArtifacts(Directory('${directory.path}/cache')),
        ),
        loadRecords: (_) async => const FlowReadingCompatibilityRecords(),
      ).open(publication);
      addTearDown(session.close);
      expect(
        (session as FlowCompatibilityReadingSession).compatibilityReason,
        isNull,
      );
      expect((await session.loadChapter(0)).hasTransitionalHtml, isFalse);
      expect(await file.readAsBytes(), bytes);
    },
  );
  test(
    'navigation parser view does not change an obfuscated font identifier',
    () async {
      final font = Uint8List(1500)..setAll(0, containerFont());
      final bytes = epubNavPropertiesFixture(
        base: obfuscatedFontFixture(font: font),
      );
      final conversion = await EpubFlowConverter().convert(bytes);
      expect(
        (await conversion.book.chapter(0)).embeddedFonts.single.faces.single,
        font,
      );
    },
  );
  test(
    '不猜测未知或重复的 nav 声明，改用正文顺序',
    () async {
      Future<void> checkSpine(Uint8List bytes) async {
        final book = await openEpubBook(bytes);
        addTearDown(book.epubArchive.clear);
        expect(book.schema!.navigation, isNull);
        final converted = await EpubFlowConverter().convert(bytes);
        expect(
          converted.book.document('book').tableOfContents.map((e) => e.title),
          ['a', 'b'],
        );
      }

      await checkSpine(epubNavPropertiesFixture(properties: 'navx scripted'));
      final archive = ZipDecoder().decodeBytes(epubNavPropertiesFixture());
      archive.addFile(
        ArchiveFile.string(
          'OPS/book.opf',
          utf8
              .decode(archive.findFile('OPS/book.opf')!.content)
              .replaceFirst(
                '</manifest>',
                '<item id="other-nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav remote-resources"/></manifest>',
              ),
        ),
      );
      await checkSpine(Uint8List.fromList(ZipEncoder().encode(archive)));
    },
  );

  test('损坏的 NCX 按 spine 顺序生成标题，原版可按同一来源键定位', () async {
    final bytes = epubConversionFixture(
      first: '<html><body><h1>开篇</h1><p>第一段</p></body></html>',
      spine: '<itemref idref="b"/><itemref idref="a"/>',
      extraFiles: {'OPS/toc.ncx': '<ncx><broken></ncx>'},
    );
    final dir = await Directory.systemTemp.createTemp('fbooks-bad-ncx-');
    addTearDown(() => dir.delete(recursive: true));
    final file = await File('${dir.path}/sample.epub').writeAsBytes(bytes);
    final converter = EpubFlowConverter();
    final converted = await converter.convert(bytes);
    final document = converted.book.document('book');
    expect(document.tableOfContents.map((e) => e.title), ['b', '开篇']);
    expect((await converted.book.chapter(1)).text, contains('第一段'));
    final key = document.chapters.last.sourceKey;
    expect(key, 'epub:OPS/text/a.xhtml#');
    await converter.useWebChapter(file, 0, (chapter) async {
      expect(chapter.location.path, '/OPS/text/a.xhtml');
      expect(utf8.decode(chapter.read(chapter.location)!.bytes), contains('第一段'));
    }, chapterKey: key);
    expect(await file.readAsBytes(), bytes);
  });

  test('没有目录文件且部分正文缺失时，只保留 spine 中可读的章节', () async {
    final archive = ZipDecoder().decodeBytes(
      epubConversionFixture(
        first: '<html><head><title>第一卷</title></head><body>正文</body></html>',
        extraManifest: '<item id="other" href="extra.xhtml" media-type="application/xhtml+xml"/>',
        extraFiles: {'OPS/extra.xhtml': '<p>不可猜测为正文</p>'},
      ),
    );
    archive.removeFile(archive.findFile('OPS/toc.ncx')!);
    archive.removeFile(archive.findFile('OPS/text/b.xhtml')!);
    final bytes = Uint8List.fromList(ZipEncoder().encode(archive));
    final converted = await EpubFlowConverter().convert(bytes);
    final document = converted.book.document('book');
    expect(document.tableOfContents.single.title, '第一卷');
    expect(document.chapters.single.sourceKey, 'epub:OPS/text/a.xhtml#');
    expect((await converted.book.chapter(0)).text, '正文');
  });

  test('目录链接均失效时不采用错误锚点，正文仍按 spine 打开', () async {
    final bytes = epubConversionFixture(
      extraFiles: {
        'OPS/toc.ncx': '<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/">'
            '<head/><docTitle><text>Book</text></docTitle><navMap>'
            '<navPoint id="bad"><navLabel><text>Missing</text></navLabel>'
            '<content src="missing.xhtml#lost"/></navPoint></navMap></ncx>',
      },
    );
    final book = await openEpubBook(bytes);
    addTearDown(book.epubArchive.clear);
    expect(book.getChapters().map((c) => c.contentFileName), ['text/a.xhtml','text/b.xhtml']);
    final converted = await EpubFlowConverter().convert(bytes);
    final toc = converted.book.document('book').tableOfContents;
    expect(toc.map((e) => e.chapterIndex), [0,1]);
    expect(toc.every((e) => e.anchor == null), isTrue);
  });

  test('损坏的目录仍受 XML 深度预算限制', () async {
    final bytes = epubConversionFixture(
      extraFiles: {'OPS/toc.ncx': '<node>' * (EpubFlowConverter.maxDepth + 1)},
    );
    await expectLater(
      EpubFlowConverter().convert(bytes),
      throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('depth'))),
    );
  });
}
