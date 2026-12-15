import 'dart:convert';
import 'dart:io';

import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/local_document_bundle.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/data/reader/epub_publication_inspector.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;
import 'package:image/image.dart' as image;

import '../../support/svg_fixture.dart';

void main() {
  late Directory directory;
  setUp(
    () async => directory = await Directory.systemTemp.createTemp(
      'fbooks-svg-session-',
    ),
  );
  tearDown(() => directory.delete(recursive: true));

  test('EPUB SVG covers embed packaged raster resources before leaving the source package', () async {
    final file = await File('${directory.path}/cover.epub')
        .writeAsBytes(epubSvgFixture(nestedRasterCover: true));
    final inspection = await EpubPublicationInspector().inspect(
      format: PublicationFormat.epub,
      location: file.uri,
    );
    expect(inspection!.cover!.fileName, 'cover.svg');
    final source = utf8.decode(inspection.cover!.bytes);
    expect(source, contains('data:image/png;base64,'));
    expect(source, isNot(contains('href="pixel.png"')));
  });

  test('EPUB worker embeds SVG resources and keeps reading, search and link coordinates equal', () async {
    final file = await File('${directory.path}/svg.epub')
        .writeAsBytes(epubSvgFixture(malformedInline: true));
    final session = await LocalFlowReadingSessionFactory().open(
      Publication(
        id: 'svg',
        title: 'SVG',
        format: PublicationFormat.epub,
        source: const LibrarySource(
          id: 'local',
          name: 'Local',
          kind: LibrarySourceKind.local,
        ),
        assets: [
          PublicationAsset(
            id: 'file',
            publicationId: 'svg',
            kind: PublicationAssetKind.managedFile,
            location: file.uri,
          ),
        ],
      ),
    );
    addTearDown(session.close);
    final search = await (session as FlowSearchReadingSession)
        .loadSearchChapter(0);
    final chapter = await session.loadChapter(0);
    expect(chapter.text, search.text);
    expect(chapter.text, isNot(contains('Vector-only label')));
    final document = html.parse(chapter.transitionalHtml!);
    expect(document.querySelectorAll('svg'), isEmpty);
    final images = document.querySelectorAll('img');
    expect(images, hasLength(5));
    expect(images.first.attributes['data-fbooks-width'], '384.0');
    expect(images.first.attributes['data-fbooks-height'], '80.0');
    final wrapped = Uri.parse(images[2].attributes['src']!).data!
        .contentAsString();
    expect(wrapped, contains('data:image/png;base64,'));
    expect(wrapped, isNot(contains('href="pixel.png"')));
    expect(
      Uri.parse(images[3].attributes['src']!).data!.contentAsBytes(),
      isEmpty,
    );
    expect(
      Uri.parse(images.last.attributes['src']!).data!.contentAsBytes(),
      isEmpty,
    );
    final content = await (session as FlowLinkReadingSession).loadLinkContent(
      const FlowLinkTarget(chapterIndex: 0, anchor: 'after'),
    );
    final index = FlowTextIndex(chapter);
    expect(
      content!.locator.textRange!.start,
      index.text.indexOf('Afterdiagram'),
    );
    expect(
      index.validate(content.locator.textRange!),
      TextRangeStatus.resolved,
    );
  });

  test('document snapshots include nested SVG raster resources and remain readable after source deletion', () async {
    final folder = await Directory('${directory.path}/folder').create();
    final resources = await Directory('${folder.path}/images').create();
    await File('${resources.path}/figure.svg').writeAsString(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 80 40"><image href="pixel.png" width="80" height="40"/></svg>',
    );
    await File('${resources.path}/pixel.png')
        .writeAsBytes(image.encodePng(image.Image(width: 80, height: 40)));
    final entry = await File('${folder.path}/index.html').writeAsString(
      '<title>SVG bundle</title><p>Before</p><img src="images/figure.svg">$svgFixture<p id="after">After</p>',
    );
    final output = await createLocalDocumentBundle(
      rootPath: folder.path,
      entryPath: entry.path,
      temporaryPath: '${directory.path}/staging',
    );
    await folder.delete(recursive: true);
    final book = await openLocalDocumentBundle(output, isMarkdown: false);
    final chapter = await book.chapter(0);
    final images = chapter.blocks
        .where((block) => block.imageMediaType == 'image/svg+xml')
        .toList();
    expect(images, hasLength(2));
    expect(
      utf8.decode(images.first.imageBytes!),
      contains('data:image/png;base64,'),
    );
    expect(chapter.text, (await book.chapter(0, textOnly: true)).text);
    expect(chapter.text, isNot(contains('SVG 123')));
  });
}
