import 'dart:io';

import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/local_document_bundle.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/layout_fixture.dart';

void main() {
  late Directory directory;
  setUp(
    () async => directory = await Directory.systemTemp.createTemp(
      'fbooks-layout-session-',
    ),
  );
  tearDown(() => directory.delete(recursive: true));

  Future<FlowReadingSession> open(
    String name,
    PublicationFormat format,
    String filePath,
  ) => LocalFlowReadingSessionFactory().open(
    Publication(
      id: name,
      title: name,
      format: format,
      source: const LibrarySource(
        id: 'local',
        name: 'Local',
        kind: LibrarySourceKind.local,
      ),
      assets: [
        PublicationAsset(
          id: 'asset',
          publicationId: name,
          kind: PublicationAssetKind.managedFile,
          location: File(filePath).uri,
        ),
      ],
    ),
  );

  test('positioned EPUB text keeps source order for search and links', () async {
    // 两段在画布上的上下顺序与源码相反，坐标变化不能重排已有选文。
    final file = await File('${directory.path}/positioned.epub').writeAsBytes(
      epubLayoutFixture(
        globalLayout: 'pre-paginated',
        head: '<meta name="viewport" content="width=1200,height=1600"/>',
        body:
            '<p style="position:absolute;left:100px;top:1200px">Lower</p>'
            '<p id="upper" style="position:absolute;left:100px;top:50px">Upper</p>',
      ),
    );
    final session = await open('positioned', PublicationFormat.epub, file.path);
    addTearDown(session.close);
    final chapter = await session.loadChapter(0);
    expect(chapter.layoutFeatures, {FlowLayoutFeature.fixedLayout});
    final index = FlowTextIndex(chapter);
    expect(index.text, 'LowerUpper');
    final search = await (session as FlowSearchReadingSession)
        .loadSearchChapter(0);
    expect(search.text, chapter.text);
    final link = await (session as FlowLinkReadingSession).loadLinkContent(
      const FlowLinkTarget(chapterIndex: 0, anchor: 'upper'),
    );
    final range = link!.locator.textRange!;
    expect(index.validate(range), TextRangeStatus.resolved);
    expect(range.start, 5);
  });

  test(
    'fixed image preview only resolves one unconditional packaged sheet',
    () async {
      const css = 'body{margin:0} img{position:absolute}';
      for (final (name, link, supported) in [
        ('local', 'href="styles/main.css"', true),
        ('missing', 'href="styles/other.css"', false),
        ('large', 'href="styles/large.css"', false),
        ('remote', 'href="https://example.org/styles/main.css"', false),
        ('conditional', 'href="styles/main.css" media="print"', false),
      ]) {
        final file = await File('${directory.path}/$name.epub').writeAsBytes(
          epubLayoutFixture(
            globalLayout: 'pre-paginated',
            head: '<link rel="stylesheet" $link/>',
            body: '<img src="page.jpg"/>',
            styles: {'styles/main.css': css, 'styles/large.css': ' ' * 16385},
          ),
        );
        final session = await open(name, PublicationFormat.epub, file.path);
        addTearDown(session.close);
        final markup = await (session as FlowFixedLayoutSource)
            .loadFixedLayoutHtml(0);
        expect(
          markup,
          supported ? contains('<style>$css</style>') : isNull,
          reason: name,
        );
      }
    },
  );

  for (final missingCss in [false, true]) {
    test(
      'EPUB fixed layout and nested CSS declarations survive the worker and font adapter, missingCss=$missingCss',
      () async {
        final file = await File('${directory.path}/book.epub').writeAsBytes(
          epubLayoutFixture(
            globalLayout: 'pre-paginated',
            body: '<h1>Layout</h1><p>Before</p><p id="after">Stable text.</p>',
            head: '<link rel="stylesheet" href="styles/main.css"/>',
            styles: {
              'styles/main.css': '@import "nested/vertical.css";',
              if (!missingCss)
                'styles/nested/vertical.css': 'body{writing-mode:vertical-rl}',
            },
          ),
        );
        final session = await open('epub', PublicationFormat.epub, file.path);
        addTearDown(session.close);
        final chapter = await session.loadChapter(0);
        expect(chapter.layoutFeatures, {
          FlowLayoutFeature.fixedLayout,
          if (!missingCss) FlowLayoutFeature.verticalWriting,
        });
        expect(
          chapter.text,
          (await (session as FlowSearchReadingSession).loadSearchChapter(0))
              .text,
        );
        final link = await (session as FlowLinkReadingSession).loadLinkContent(
          const FlowLinkTarget(chapterIndex: 0, anchor: 'after'),
        );
        final index = FlowTextIndex(chapter);
        expect(
          index.validate(link!.locator.textRange!),
          TextRangeStatus.resolved,
        );
        expect(
          link.locator.textRange!.start,
          index.text.indexOf('Stabletext.'),
        );
      },
    );
  }

  test('managed HTML retains the vertical declaration and canonical text after original folder deletion', () async {
    final folder = await Directory('${directory.path}/source').create();
    await File('${folder.path}/main.css')
        .writeAsString('@import "vertical.css";');
    await File('${folder.path}/vertical.css')
        .writeAsString('body{-epub-writing-mode:vertical-rl}');
    final entry = await File('${folder.path}/index.html').writeAsString(
      '<title>Layout</title><link rel="stylesheet" href="main.css"><p>Stable text.</p>',
    );
    final output = await createLocalDocumentBundle(
      rootPath: folder.path,
      entryPath: entry.path,
      temporaryPath: '${directory.path}/staging',
    );
    await folder.delete(recursive: true);
    final session = await open('html', PublicationFormat.html, output);
    addTearDown(session.close);
    final chapter = await session.loadChapter(0);
    expect(chapter.layoutFeatures, {FlowLayoutFeature.verticalWriting});
    expect(
      chapter.text,
      (await (session as FlowSearchReadingSession).loadSearchChapter(0)).text,
    );
  });
}
