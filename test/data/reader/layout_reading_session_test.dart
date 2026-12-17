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

  test('vertical preview reads only the active packaged style', () async {
    const css = 'html{-epub-writing-mode:vertical-rl}';
    for (final missing in [false, true]) {
      final file = await File('${directory.path}/vertical-$missing.epub')
          .writeAsBytes(
            epubLayoutFixture(
              head:
                  '<link rel="license" href="https://example.org/license"/>'
                  '<link rel="alternate stylesheet" href="other.css" title="H"/>'
                  '<link rel="stylesheet" href="main.css" title="V" class="v"/>',
              body: '<p><ruby>山<rt>やま</rt></ruby></p>',
              styles: {
                if (!missing) 'main.css': css,
                'other.css': 'body{writing-mode:horizontal-tb}',
              },
            ),
          );
      final session = await open('vertical', PublicationFormat.epub, file.path);
      addTearDown(session.close);
      final markup = await (session as FlowFixedLayoutSource)
          .loadFixedLayoutHtml(0, vertical: true);
      if (missing) {
        expect(markup, isNull);
      } else {
        expect(markup, contains('<style>$css</style>'));
        expect(markup, contains('<ruby>山<rt>やま</rt></ruby>'));
        expect(markup, isNot(contains('<link')));
      }
      expect(FlowTextIndex(await session.loadChapter(0)).text, '山やま');
    }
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

  test(
    'only bounded image layers can load a large shared stylesheet',
    () async {
      const pair = '<div><img src="a.png"/></div><div><img src="b.png"/></div>';
      for (final (name, body, length, allowed) in [
        ('layers', pair, 393481, true),
        ('over', pair, fixedLayerCssLimit + 1, false),
        ('many', pair * 9, 393481, false),
        ('direct', '<img src="a.png"/><img src="b.png"/>', 393481, false),
      ]) {
        final file = await File('${directory.path}/$name.epub').writeAsBytes(
          epubLayoutFixture(
            globalLayout: 'pre-paginated',
            head: '<link rel="stylesheet" href="style.css"/>',
            body: body,
            styles: {'style.css': ' ' * length},
          ),
        );
        final session = await open(name, PublicationFormat.epub, file.path);
        addTearDown(session.close);
        final source = session as FlowFixedLayoutSource;
        expect(
          await source.loadFixedLayoutHtml(0),
          allowed ? isNotNull : isNull,
          reason: name,
        );
        expect(await source.loadFixedLayoutHtml(0, vertical: true), isNull);
      }
    },
  );

  test(
    'grouped fixed text loads packaged CSS without changing link offsets',
    () async {
      const css = '.prose{position:absolute;top:90px;left:10px}';
      final file = await File('${directory.path}/grouped.epub').writeAsBytes(
        epubLayoutFixture(
          globalLayout: 'pre-paginated',
          head: '<link rel="stylesheet" href="page.css"/>',
          styles: {'page.css': css},
          body:
              '<div><div class="prose"><p>First</p><p>Second</p></div>'
              '<p id="folio">4</p></div>',
        ),
      );
      final session = await open('grouped', PublicationFormat.epub, file.path);
      addTearDown(session.close);
      final markup = await (session as FlowFixedLayoutSource)
          .loadFixedLayoutHtml(0);
      expect(markup, contains('<style>$css</style>'));
      final index = FlowTextIndex(await session.loadChapter(0));
      final link = await (session as FlowLinkReadingSession).loadLinkContent(
        const FlowLinkTarget(chapterIndex: 0, anchor: 'folio'),
      );
      expect(index.text, 'FirstSecond4');
      expect(link!.locator.textRange!.start, 11);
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
