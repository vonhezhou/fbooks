import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_reading_migration.dart';
import 'package:fbooks/data/reader/converting_flow_reading_session.dart';
import 'package:fbooks/data/reader/local_epub_flow_conversion.dart';
import 'package:fbooks/data/reader/local_flow_conversion_artifacts.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/reading/reading_locator.dart' as reading;
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;

import 'package:fbooks/features/reader/presentation/epub_fixed_page.dart';

import '../../../support/layout_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FlowChapter chapter;
  late FlowChapter convertedChapter;
  late int upperOffset;

  Publication publicationFor(File file) => Publication(
    id: 'fixed',
    title: 'Fixed page',
    format: PublicationFormat.epub,
    source: const LibrarySource(
      id: 'local',
      name: 'Local',
      kind: LibrarySourceKind.local,
    ),
    assets: [
      PublicationAsset(
        id: 'file',
        publicationId: 'fixed',
        kind: PublicationAssetKind.localFile,
        location: file.uri,
      ),
    ],
  );

  Future<FlowReadingSession> openConverted(
    Publication publication,
    Directory directory,
  ) async {
    final converted = await ConvertingFlowReadingSessionFactory(
      legacy: LocalFlowReadingSessionFactory(),
      converter: () async => LocalEpubFlowConversion(
        LocalFlowConversionArtifacts(Directory('${directory.path}/cache')),
      ),
      loadRecords: (_) async => const FlowReadingCompatibilityRecords(),
    ).open(publication);
    addTearDown(converted.close);
    return converted;
  }

  Future<FlowChapter> readConverted(
    Publication publication,
    Directory directory,
  ) async => (await openConverted(publication, directory)).loadChapter(0);

  setUpAll(() async {
    final directory = await Directory.systemTemp.createTemp('fixed-page-');
    addTearDown(() => directory.delete(recursive: true));
    final file = await File('${directory.path}/page.epub').writeAsBytes(
      epubLayoutFixture(
        globalLayout: 'pre-paginated',
        head: '<meta name="viewport" content="width=1200,height=1600"/>',
        body:
            '<p style="position:absolute;left:100px;top:1200px">Same</p>'
            '<p id="upper" style="position:absolute;left:100px;top:50px">Same</p>',
      ),
    );
    final publication = publicationFor(file);
    final session = await LocalFlowReadingSessionFactory().open(publication);
    addTearDown(session.close);
    convertedChapter = await readConverted(publication, directory);
    chapter = await session.loadChapter(0);
    final search = await (session as FlowSearchReadingSession)
        .loadSearchChapter(0);
    expect(search.text, chapter.text);
    final link = await (session as FlowLinkReadingSession).loadLinkContent(
      const FlowLinkTarget(chapterIndex: 0, anchor: 'upper'),
    );
    upperOffset = link!.locator.textRange!.start;
    expect(upperOffset, 4);
  });

  test('converted EPUB retains layout without replacing semantic text', () {
    expect(convertedChapter.hasTransitionalHtml, isFalse);
    expect(convertedChapter.blocks, isNotEmpty);
    expect(FlowTextIndex(convertedChapter).text, FlowTextIndex(chapter).text);
    expect(FixedPageLayout.parse(convertedChapter), isNotNull);
  });

  test(
    'intentional empty sheet survives conversion without masking lost content',
    () async {
      final directory = await Directory.systemTemp.createTemp('fixed-blank-');
      addTearDown(() => directory.delete(recursive: true));
      final file = await File('${directory.path}/blank.epub').writeAsBytes(
        epubLayoutFixture(
          globalLayout: 'pre-paginated',
          head:
              '<meta name="viewport" content="width=800,height=900"/>'
              '<link rel="stylesheet" href="page.css"/>',
          body: '<div class="page"></div>',
          styles: const {
            'page.css':
                'body{width:800px;height:900px;margin:0}img{position:absolute}',
          },
        ),
      );
      final input = await readConverted(publicationFor(file), directory);
      expect(input.fixedLayoutHtml, isNotNull);
      final layout = FixedPageLayout.parse(input)!;
      expect(layout.size, const Size(800, 900));
      expect(layout.canSelect, isFalse);
      expect(layout.canPair, isFalse);
      for (final change in [
        ('</div>', '<img src="missing.jpg"/></div>'),
        ('</div>', '<span hidden>text</span></div>'),
        ('</style>', '.page{background:red}</style>'),
        ('</style>', 'body{display:none}</style>'),
      ]) {
        final source = input.fixedLayoutHtml!;
        expect(source, contains(change.$1));
        expect(
          FixedPageLayout.parse(
            FlowChapter(
              index: 0,
              title: 'Blank',
              text: '',
              layoutFeatures: input.layoutFeatures,
              fixedLayoutHtml: source.replaceFirst(change.$1, change.$2),
            ),
          ),
          isNull,
        );
      }
    },
  );

  for (final (name, transform, supported) in [
    ('mixed', 'translate(30px,20px)', true),
    ('scaled', 'translate(30px,20px) scale(1.5,1.5)', true),
    ('overflow', 'translate(30px,20px) scale(2,2)', false),
    ('rotation', 'rotate(30deg)', false),
  ]) {
    test('packaged fixed layer matrix: $name', () async {
      final directory = await Directory.systemTemp.createTemp('fixed-layer-');
      addTearDown(() => directory.delete(recursive: true));
      final file = await File('${directory.path}/layers.epub').writeAsBytes(
        epubLayoutFixture(
          globalLayout: 'pre-paginated',
          head:
              '<meta name="viewport" content="width=120,height=90"/>'
              '<link rel="stylesheet" href="layer.css"/>',
          bodyStyle: 'width:120px;height:90px',
          body: '<div id="a"><img src="base.jpg"/></div><div id="b"><img src="overlay.png"/></div>',
          styles: {
            'layer.css':
                'body,div{margin:0;padding:0}'
                '#a,#b{position:absolute;left:0px;top:0px;width:60px;height:40px}'
                '#b{z-index:2;transform-origin:0% 0%;transform:$transform}'
                'img{position:absolute;left:0px;top:0px;width:100%;height:100%}',
          },
          images: {
            'base.jpg': image.encodeJpg(image.Image(width: 60, height: 40)),
            'overlay.png': image.encodePng(image.Image(width: 60, height: 40)),
          },
        ),
      );
      final input = await readConverted(publicationFor(file), directory);
      expect(input.fixedLayoutHtml, isNotNull);
      expect(input.blocks, hasLength(2));
      expect(
        await FixedPageLayout.prepare(input),
        supported ? isNotNull : isNull,
      );
    });
  }

  final png = image.encodePng(image.Image(width: 60, height: 80));
  const wordLayers =
      '<div><img src="base.png" alt=""/></div>'
      '<div><div style="position:absolute;transform-origin:0% 0%;transform:translate(0px,1px) rotate(0deg) scale(0.05)">'
      '<p><span style="position:absolute;top:201.33px;left:0px">East </span>'
      '<span style="position:absolute;top:201.33px;left:748.05px">and </span>'
      '<span id="second" style="position:absolute;top:601.33px;left:0px">East</span></p>'
      '</div></div><div><img src="label.png" alt=""/></div>';
  test(
    'scaled word layers reflow with spaces and the second word anchor intact',
    () async {
      final directory = await Directory.systemTemp.createTemp('fixed-words-');
      addTearDown(() => directory.delete(recursive: true));
      final file = await File('${directory.path}/words.epub').writeAsBytes(
        epubLayoutFixture(
          globalLayout: 'pre-paginated',
          head: '<meta name="viewport" content="width=768,height=1024"/>',
          images: {'base.png': png, 'label.png': png},
          body: wordLayers,
        ),
      );
      final session = await openConverted(publicationFor(file), directory);
      final input = await session.loadChapter(0);
      expect(input.fixedLayoutHtml, isNotNull);
      expect(await FixedPageLayout.prepare(input), isNull);
      expect(input.text, contains('East and East'));
      final link = await (session as FlowLinkReadingSession).loadLinkContent(
        const FlowLinkTarget(chapterIndex: 0, anchor: 'second'),
      );
      final range = link!.locator.textRange!;
      expect(range.start, 7);
      // 链接锚点只记录插入位置，原文必须从该位置起读。
      final index = FlowTextIndex(input);
      expect(range.revision, index.revision);
      expect(index.text.substring(range.start), 'East');
    },
  );

  test('reflow keeps word fonts declared in a separate stylesheet', () async {
    final directory = await Directory.systemTemp.createTemp('fixed-words-');
    addTearDown(() => directory.delete(recursive: true));
    final file = await File('${directory.path}/words.epub').writeAsBytes(
      epubLayoutFixture(
        globalLayout: 'pre-paginated',
        head:
            '<meta name="viewport" content="width=768,height=1024"/>'
            '<link rel="stylesheet" href="css/fonts.css"/>'
            '<link rel="stylesheet" href="css/page.css"/>',
        styles: const {
          'css/fonts.css':
              '@font-face{font-family:Book;src:url(../font/counter.ttf)}',
          'css/page.css': 'span{font-family:Book,sans-serif;font-size:400px}',
        },
        fonts: {
          'font/counter.ttf': await File(
            'test/fixtures/fonts/counter-width.ttf',
          ).readAsBytes(),
        },
        images: {'base.png': png, 'label.png': png},
        body: wordLayers,
      ),
    );
    final input = await readConverted(publicationFor(file), directory);
    expect(input.fixedLayoutHtml, isNull);
    final family = input.embeddedFonts.single.family;
    final words = input.blocks
        .expand((block) => block.inlines)
        .where((run) => run.text.trim().isNotEmpty);
    expect(words.map((run) => run.text).join(), 'East and East');
    expect(words.map((run) => run.fontFamilies?.first), everyElement(family));
  });

  FlowChapter singleImage({
    String head = '',
    String body = '<img src="../images/page.png" alt="Page"/>',
    Uint8List? bytes,
    int index = 1,
  }) => FlowChapter(
    index: index,
    title: 'Page',
    text: '',
    layoutFeatures: const {FlowLayoutFeature.fixedLayout},
    fixedLayoutHtml:
        '<html><head><meta name="viewport" content="width=60,height=80"/>$head</head><body>$body</body></html>',
    blocks: [FlowBlock.image(bytes ?? png, alternativeText: 'Page')],
  );

  FlowChapter styledPage({
    bool cover = false,
    String color = '#010203',
    String title = 'Book',
    String extra = '',
    String first = 'One',
    String gap = '4px',
    int footer = 60,
  }) {
    final content = cover
        ? '<img src="book.png"/><h1 class="text title">Book</h1>'
        : '<div class="text"><p>$first</p><p>Two</p></div>';
    return FlowChapter(
      index: 0,
      title: title,
      text: cover ? 'Sub' : 'One\nTwo\n7',
      layoutFeatures: const {FlowLayoutFeature.fixedLayout},
      fixedLayoutHtml:
          '''
<html><head><meta name="viewport" content="width=60,height=80"/>
<style>
body {margin:0}
.page {position:relative;width:60px;height:80px}
img {position:absolute;left:0;top:0;width:60px;height:80px}
.text,.footer {position:absolute;margin:0;left:0;width:60px;font-size:10px;color:$color}
.text {top:0;line-height:1.4}
.title {line-height:1.2}
.text p {margin:0 0 $gap;text-indent:0}
.footer {top:${footer}px;text-align:center;line-height:1.2}
$extra
</style></head><body><div class="page" ${cover ? 'epub:type="cover"' : ''}>
$content<p class="footer">${cover ? 'Sub' : '7'}</p></div></body></html>''',
      blocks: cover
          ? [
              FlowBlock.image(png),
              const FlowBlock.text([FlowInline(text: 'Sub')]),
            ]
          : const [
              FlowBlock.group([
                FlowBlock.text([FlowInline(text: 'One')]),
                FlowBlock.text([FlowInline(text: 'Two')]),
              ]),
              FlowBlock.text([FlowInline(text: '7')]),
            ],
    );
  }

  test(
    'rejects stale titles, hidden prose, unsupported offsets and collisions',
    () async {
      for (final page in [
        styledPage(cover: true, title: 'Old'),
        styledPage(cover: true, footer: 8),
        styledPage(cover: true, extra: 'h1{line-height:2}'),
        styledPage(first: 'Different'),
        styledPage(first: '<span>One</span>'),
        styledPage(extra: '.text p{display:none}'),
        styledPage(extra: '.text p{left:0}'),
        styledPage(gap: '-2px'),
        styledPage(gap: '60px'),
        styledPage(footer: 25),
      ]) {
        expect(
          await FixedPageLayout.prepare(page),
          isNull,
          reason: page.fixedLayoutHtml,
        );
      }
    },
  );

  testWidgets('cover title is display only while subtitle starts at zero', (
    tester,
  ) async {
    final layout = (await tester.runAsync(
      () async => await FixedPageLayout.prepare(styledPage(cover: true)),
    ))!;
    final hits = <reading.TextRange>[];
    await tester.pumpWidget(MaterialApp(home: layout.buildPage(hits.add)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Book', findRichText: true));
    expect(hits, isEmpty);
    await tester.tap(find.text('Sub', findRichText: true));
    expect((hits.single.start, hits.single.end), (0, 3));
  });

  testWidgets(
    'grouped prose uses measured heights and preserves footer range',
    (tester) async {
      final layout = FixedPageLayout.parse(styledPage())!;
      final hits = <reading.TextRange>[];
      await tester.pumpWidget(MaterialApp(home: layout.buildPage(hits.add)));
      final first = find.text('One', findRichText: true);
      final second = find.text('Two', findRichText: true);
      final scale = tester.getRect(first).width / 60;
      expect(
        tester.getTopLeft(second).dy - tester.getBottomLeft(first).dy,
        closeTo(4 * scale, 0.01),
      );
      await tester.tapAt(tester.getTopLeft(second) + Offset(8, 6) * scale);
      await tester.tap(find.text('7', findRichText: true));
      expect(hits.map((r) => (r.start, r.end)), [(3, 6), (6, 7)]);
    },
  );

  FlowChapter illustrated({
    String extra = '',
    String attributes = '',
    String first = 'Same same',
    String blockText = 'Same same',
    FlowEmbeddedFont? face,
    String color = '#010203',
    Uint8List? background,
    int top = 46,
    int height = 80,
  }) => FlowChapter(
    index: 1,
    title: 'Illustration',
    embeddedFonts: [?face],
    text: '$blockText\nSame same',
    layoutFeatures: const {FlowLayoutFeature.fixedLayout},
    fixedLayoutHtml:
        '''
<html><head><meta name="viewport" content="width=60,height=$height"/>
<style>
body {margin:0}
.page {position:relative;width:60px;height:${height}px;overflow:hidden}
img {position:absolute;width:60px;height:${height}px;left:0;top:0}
p {position:absolute;left:4px;width:50px;margin:0;font-size:10px;line-height:1.2;color:$color;text-align:right}
.a {top:2px}
.b {top:${top}px}
$extra
</style></head><body><div class="page"><img src="local.png"/>
<p class="a" $attributes>$first</p><p class="b">Same same</p></div></body></html>''',
    blocks: [
      FlowBlock.image(background ?? png),
      FlowBlock.group([
        FlowBlock.text([
          FlowInline(text: blockText),
        ], fontFamilies: face == null ? null : [face.family]),
      ]),
      const FlowBlock.text([FlowInline(text: 'Same same')]),
    ],
  );

  test('white grouped prose cannot expose invisible positions', () {
    expect(FixedPageLayout.parse(styledPage(color: '#fFfFfF')), isNull);
  });

  test(
    'each wrapped caption line must change pixels on its backdrop',
    () async {
      final bitmap = image.Image(width: 60, height: 80);
      FlowChapter page() =>
          illustrated(color: '#ffffff', background: image.encodePng(bitmap));
      expect(await FixedPageLayout.prepare(page()), isNotNull);
      // 只遮掉第一段的第二行，第一行和下一段仍在黑底上。
      for (var y = 14; y < 26; y++) {
        for (var x = 0; x < 60; x++) {
          bitmap.setPixelRgb(x, y, 255, 255, 255);
        }
      }
      expect(await FixedPageLayout.prepare(page()), isNull);
    },
  );

  test('transparent art uses the white page beneath scaled captions', () async {
    const height = 2051;
    final transparent = image.encodePng(
      image.Image(width: 60, height: height, numChannels: 4),
    );
    FlowChapter page(String color) => illustrated(
      color: color,
      background: transparent,
      height: height,
      top: height - 30,
    );
    expect(await FixedPageLayout.prepare(page('#ffffff')), isNull);
    expect(await FixedPageLayout.prepare(page('#000000')), isNotNull);
  });

  test('packaged caption resolves a quoted embedded family before measuring', () async {
    final directory = await Directory.systemTemp.createTemp('fixed-font-');
    addTearDown(() => directory.delete(recursive: true));
    final file = await File('${directory.path}/caption.epub').writeAsBytes(
      epubLayoutFixture(
        globalLayout: 'pre-paginated',
        head:
            '<meta name="viewport" content="width=60,height=80"/>'
            '<link rel="stylesheet" href="page.css"/>',
        body:
            '<div class="page"><img src="base.png" alt=""/>'
            '<p class="first">88888888</p><p class="next">88</p></div>',
        images: {'base.png': png},
        fonts: {
          'counter.ttf': await File('test/fixtures/fonts/counter-width.ttf')
              .readAsBytes(),
        },
        styles: const {
          'page.css':
              '@font-face{font-family:"Book 8";src:url(counter.ttf)}'
              'body{margin:0}.page{position:relative;width:60px;height:80px}'
              'img{position:absolute;left:0;top:0;width:60px;height:80px}'
              'p{position:absolute;left:4px;width:50px;margin:0;font-size:10px;'
              'line-height:1.2;color:#010203;font-family:"Book 8",serif}'
              '.first{top:2px}.next{top:18px}',
        },
      ),
    );
    final input = await readConverted(publicationFor(file), directory);
    expect(input.embeddedFonts, hasLength(1));
    expect(input.fixedLayoutHtml, contains('"Book 8"'));
    expect(await FixedPageLayout.prepare(input), isNotNull);
  });

  test(
    'registered font and fallback use their own bounds for the same caption',
    () async {
      const family = 'FbooksEpub_FixedCounter';
      final bytes = await File('test/fixtures/fonts/counter-width.ttf')
          .readAsBytes();
      await (FontLoader(
        family,
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
      FlowChapter caption(String name) => illustrated(
        first: '88888888',
        blockText: '88888888',
        top: 18,
        face: FlowEmbeddedFont(family: name, faces: [bytes]),
        extra: '@font-face{font-family:Counter;src:url(counter.ttf)} .a{font-family:Counter}',
      );
      // 半字宽字体一行放得下，替代字形折成两行后与第二段相交。
      expect(await FixedPageLayout.prepare(caption(family)), isNotNull);
      expect(
        await FixedPageLayout.prepare(caption('UnavailableCounter')),
        isNull,
      );
    },
  );

  test('embedded families allow paired quotes only on font names', () async {
    final face = FlowEmbeddedFont(
      family: 'Book 8',
      faces: [
        await File('test/fixtures/fonts/counter-width.ttf').readAsBytes(),
      ],
    );
    Future<FixedPageLayout?> parse(String rule) async =>
        await FixedPageLayout.prepare(
          illustrated(face: face, extra: '.a { $rule }'),
        );
    expect(await parse("font-family:'Book 8', serif"), isNotNull);
    expect(await parse("font-family:'Book 8\""), isNull);
    expect(await parse("font-family:'Book 8"), isNull);
    expect(await parse('padding:"0"'), isNull);
  });

  Future<void> magnify(WidgetTester tester, Finder target) async {
    final center = tester.getCenter(target);
    final left = await tester.startGesture(center - const Offset(12, 0));
    final right = await tester.startGesture(center + const Offset(12, 0));
    await left.moveTo(center - const Offset(40, 0));
    await right.moveTo(center + const Offset(40, 0));
    await tester.pump();
    await left.up();
    await right.up();
    await tester.pumpAndSettle();
  }

  testWidgets(
    'nearby text needs zoom before a tap can commit an original range',
    (tester) async {
      const input = FlowChapter(
        index: 0,
        title: 'Tiny',
        text: 'AB',
        layoutFeatures: {FlowLayoutFeature.fixedLayout},
        fixedLayoutHtml:
            '<meta name="viewport" content="width=800,height=600">'
            '<p style="position:absolute;left:383px;top:292px">A</p>'
            '<p style="position:absolute;left:400px;top:292px">B</p>',
      );
      final layout = FixedPageLayout.parse(input)!;
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(body: SizedBox.expand()),
        ),
      );
      final context = tester.element(find.byType(Scaffold));
      final result = showFixedPagePreview(context, layout);
      await tester.pumpAndSettle();
      final target = find.text('B', findRichText: true);
      final initial = tester.getRect(target);
      await tester.tapAt(initial.centerLeft + const Offset(1, 0));
      await tester.pumpAndSettle();
      expect(
        find.text(AppLocalizations.of(context).epubZoomToSelect),
        findsOneWidget,
      );
      await tester.tapAt(initial.centerLeft - const Offset(.4, 0));
      await tester.pumpAndSettle();
      expect(target, findsOneWidget);
      await magnify(tester, target);
      expect(tester.getRect(target).width, greaterThan(initial.width));
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(target, findsNothing);
      final range = (await result)!.textRange!;
      expect(range.start, 1);
      expect(FlowTextIndex(input).textFor(range), 'B');
    },
  );

  test(
    'illustrated pages reject ambiguous, hidden or unmapped paragraphs',
    () async {
      expect(FixedPageLayout.parse(illustrated()), isNull);
      expect(await FixedPageLayout.prepare(illustrated()), isNotNull);
      for (final page in [
        illustrated(top: 18),
        illustrated(top: 60),
        illustrated(extra: '.a {left:0}'),
        illustrated(extra: 'img {opacity:0}'),
        illustrated(extra: 'p {clip-path:inset(50%)}'),
        illustrated(extra: '.page {transform:scale(0)}'),
        illustrated(extra: 'p {display:none}'),
        illustrated(attributes: 'aria-hidden="true"'),
        illustrated(attributes: 'onclick="act()"'),
        illustrated(first: '<span>Same same</span>'),
        illustrated(blockText: 'Changed'),
      ]) {
        expect(
          await FixedPageLayout.prepare(page),
          isNull,
          reason: page.fixedLayoutHtml,
        );
      }
    },
  );

  testWidgets(
    'wrapped captions hit only their own lines and never form spreads',
    (tester) async {
      final page = illustrated();
      final layout = (await tester.runAsync(
        () async => await FixedPageLayout.prepare(page),
      ))!;
      final session = _SpreadSession(singleImage(index: 2));
      final results = <reading.TextOffsetLocator?>[];
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                results.add(
                  await showFixedPagePreview(context, layout, session: session),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );
      Future<void> open() async {
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Double page'), findsNothing);
        expect(session.loads, 0);
      }

      await open();
      final imageRect = tester.getRect(find.byType(Image));
      Future<void> tap(double x, double y) async {
        await tester.tapAt(
          imageRect.topLeft + Offset(x, y) * (imageRect.width / 60),
        );
        await tester.pumpAndSettle();
      }

      await tap(30, 38);
      await tap(6, 52);
      expect(results, isEmpty);
      await tap(30, 64);
      final target = results.single!;
      expect(target.textRange!.start, 8);
      expect(layout.canNavigate(page, target), isTrue);
      expect(
        layout.canNavigate(illustrated(blockText: 'Different'), target),
        isFalse,
      );
      await open();
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(results.last, isNull);
    },
  );

  // Sous le vent 的整页 SVG 使用点数尺寸、百分比外框和独立的页面样式。
  for (final hasTitle in [true, false]) {
    test(
      'packaged SVG distinguishes positioned text from an empty sheet: $hasTitle',
      () async {
        final directory = await Directory.systemTemp.createTemp('fixed-svg-');
        addTearDown(() => directory.delete(recursive: true));
        final content = hasTitle
            ? '<g><text transform="matrix(1 0 0 1 20 50)">'
                  '<tspan x="0,10,20" y="0" class="ink">ABC</tspan></text></g>'
            : '';
        final file = await File('${directory.path}/page.epub').writeAsBytes(
          epubLayoutFixture(
            globalLayout: 'pre-paginated',
            head:
                '<meta name="viewport" content="width=1474,height=2324"/>'
                '<link rel="stylesheet" href="page.css"/>',
            styles: const {
              'page.css':
                  'body{margin:0;width:1474px;height:2324px}'
                  '.page,svg{position:absolute;left:0;top:0;width:100%;height:100%}',
            },
            body:
                '<div class="page">'
                '<svg xmlns="http://www.w3.org/2000/svg" width="368.5pt" height="581.1pt" viewBox="0 0 368.5 581.1">'
                '<style type="text/css"><![CDATA[.ink{fill:#221f1f;font-size:18px}]]></style>'
                '$content</svg></div>',
          ),
        );
        final input = await readConverted(publicationFor(file), directory);
        expect(input.fixedLayoutHtml, isNotNull);
        final layout = await FixedPageLayout.prepare(input);
        if (!hasTitle) {
          expect(layout, isNull);
          return;
        }
        expect(layout!.size, const Size(1474, 2324));
        expect(layout.canSelect, isFalse);
        expect(FlowTextIndex(input).text, isEmpty);
      },
    );
  }

  const drawing = '<rect width="60" height="80" fill="blue"/>';
  const sheet =
      'body {margin:0;width:60px;height:80px} '
      '.page,svg {position:absolute;top:0;left:0;width:100%;height:100%}';
  FlowChapter vector({
    String content = drawing,
    String css = sheet,
    String extra = '',
    double height = 40,
    bool sibling = false,
  }) {
    final svg =
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 60 80">$content</svg>';
    return FlowChapter(
      index: 1,
      title: 'SVG',
      text: '',
      layoutFeatures: const {FlowLayoutFeature.fixedLayout},
      fixedLayoutHtml:
          '<html><head><meta name="viewport" content="width=60,height=80"/><style>$css</style></head>'
          '<body><div class="page">$svg$extra</div></body></html>',
      blocks: [
        FlowBlock.group([
          FlowBlock.image(
            utf8.encode(svg),
            imageMediaType: 'image/svg+xml',
            imageWidth: 30,
            imageHeight: height,
          ),
          if (sibling) const FlowBlock.divider(),
        ]),
      ],
    );
  }

  test(
    'SVG requires one visible full-page graphic and unambiguous geometry',
    () {
      expect(FixedPageLayout.parse(vector()), isNotNull);
      for (final c in [
        vector(content: '<defs>$drawing</defs>'),
        vector(content: '<script>run()</script>$drawing'),
        vector(content: '<g onclick="run()">$drawing</g>'),
        vector(content: '<style>rect {display:none}</style>$drawing'),
        vector(content: '<rect style="display:none" width="60" height="80"/>'),
        vector(
          content: '<style>.a {transform:translateX(4px)}</style>$drawing',
        ),
        vector(extra: '<p>Overlay</p>'),
        vector(extra: 'caption'),
        vector(height: 50),
        vector(sibling: true),
        vector(css: '$sheet svg{top:3px}'),
        vector(css: '$sheet @import "unknown.css";'),
      ]) {
        expect(FixedPageLayout.parse(c), isNull, reason: c.fixedLayoutHtml);
      }
    },
  );

  testWidgets(
    'SVG preview renders the prepared block without entering a spread',
    (tester) async {
      final chapter = vector();
      final layout = FixedPageLayout.parse(chapter)!;
      final session = _SpreadSession(singleImage(index: 2));
      final results = <reading.TextOffsetLocator?>[];
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                results.add(
                  await showFixedPagePreview(context, layout, session: session),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byType(SvgPicture), findsOneWidget);
      expect(find.byTooltip('Double page'), findsNothing);
      expect(session.loads, 0);
      await tester.tap(find.byType(SvgPicture));
      await tester.pumpAndSettle();
      expect(results, isEmpty);
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(results, [null]);
    },
  );

  test('fixed image styles must leave the entire page visible at the origin', () {
    const body =
        '<div class="page"><img id="p1" class="full" src="page.png"/></div>';
    const css =
        'body{margin:0;width:60px;height:80px} img.full{position:absolute;left:0px;top:0}';
    FixedPageLayout? parse(String sheet, {String markup = body}) =>
        FixedPageLayout.parse(
          singleImage(head: '<style>$sheet</style>', body: markup),
        );
    expect(parse('/* page */ $css #other { display:none }'), isNotNull);
    for (final rule in [
      '#p1 {display:none}',
      'img.full {left:1px} img {left:0}',
      '.page {transform:rotate(90deg)}',
      'body, img {width:61px}',
      'div img {opacity:0}',
      'img::after {content:"overlay"}',
      '@import "extra.css";',
      '@media screen { img {top:1px} }',
      'img {height:80%}',
    ]) {
      expect(parse('$css $rule'), isNull, reason: rule);
    }
    expect(parse('body {margin:0}'), isNull);
    expect(
      parse(
        css,
        markup:
            '<div style="opacity:0"><img class="full" src="page.png"/></div>',
      ),
      isNull,
    );
  });

  test(
    'single image requires an unambiguous local page and matching pixels',
    () {
      final jpeg = image.encodeJpg(image.Image(width: 60, height: 80));
      expect(FixedPageLayout.parse(singleImage(bytes: jpeg)), isNotNull);
      for (final input in [
        singleImage(bytes: Uint8List.fromList([0xff, 0xd8])),
        singleImage(bytes: image.encodePng(image.Image(width: 80, height: 60))),
        singleImage(head: '<script src="a.js"></script>'),
        singleImage(head: '<link rel="stylesheet" href="page.css"/>'),
        singleImage(body: '<img src="a.png" style="opacity:0"/>'),
        singleImage(body: '<img src="a.png" onload="run()"/>'),
        singleImage(body: '<img src="a.png"/><img src="b.png"/>'),
        singleImage(body: '<img src="a.png"/><p>Overlay</p>'),
        singleImage(body: '<img src="https://example.org/page.png"/>'),
      ]) {
        expect(
          FixedPageLayout.parse(input),
          isNull,
          reason: input.fixedLayoutHtml,
        );
      }
    },
  );

  testWidgets(
    'single image fits the viewport and never returns a text target',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final layout = FixedPageLayout.parse(singleImage())!;
      final results = <reading.TextOffsetLocator?>[];
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  results.add(await showFixedPagePreview(context, layout)),
              child: const Text('Preview'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Preview'));
      await tester.pumpAndSettle();
      for (final size in const [
        Size(390, 844),
        Size(800, 1000),
        Size(1280, 800),
      ]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpAndSettle();
        final page = find.byType(Image);
        final viewer = tester.getRect(find.byType(InteractiveViewer));
        final expected = applyBoxFit(
          BoxFit.contain,
          layout.size,
          viewer.size,
        ).destination;
        final bounds = Rect.fromPoints(
          tester.getTopLeft(page),
          tester.getBottomRight(page),
        );
        expect(bounds.width, closeTo(expected.width, 0.01));
        expect(bounds.height, closeTo(expected.height, 0.01));
        expect((bounds.center - viewer.center).distance, lessThan(0.01));
        await tester.tap(page);
        await tester.pumpAndSettle();
        expect(results, isEmpty);
      }
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(results, [null]);
    },
  );

  Future<void> openSpread(WidgetTester tester, _SpreadSession session) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showFixedPagePreview(
              context,
              FixedPageLayout.parse(singleImage())!,
              session: session,
            ),
            child: const Text('Preview'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Preview'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'landscape spread is opt-in, respects physical sides and resets on rotation',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      final other = image.encodeJpg(image.Image(width: 60, height: 80));
      final session = _SpreadSession(singleImage(index: 2, bytes: other));
      await openSpread(tester, session);
      expect(session.loads, 0);
      expect(find.byTooltip('Double page'), findsNothing);
      Future<void> rotate(Size size) async {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpAndSettle();
      }

      await rotate(const Size(1024, 600));
      expect(find.byType(Image), findsOneWidget);
      await tester.tap(find.byTooltip('Double page'));
      await tester.pumpAndSettle();
      final pages = find.byType(Image);
      expect(pages, findsNWidgets(2));
      expect(
        (tester.widget<Image>(pages.first).image as MemoryImage).bytes,
        same(other),
      );
      expect(tester.getTopRight(pages.first).dx, closeTo(512, 0.01));
      expect(tester.getTopLeft(pages.last).dx, closeTo(512, 0.01));
      await tester.tap(find.byTooltip('Single page'));
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsOneWidget);
      await tester.tap(find.byTooltip('Double page'));
      await tester.pumpAndSettle();
      await rotate(const Size(390, 844));
      expect(pages, findsOneWidget);
      expect(find.byTooltip('Double page'), findsNothing);
      await rotate(const Size(1024, 600));
      expect(pages, findsOneWidget);
      expect(session.loads, 1);
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(find.text('Preview'), findsOneWidget);
    },
  );

  for (final failed in [false, true]) {
    testWidgets(
      'unavailable spread preserves the current page, read failure=$failed',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1024, 600));
        final session = _SpreadSession(
          failed
              ? null
              : singleImage(index: 2, body: '<img hidden src="x.png"/>'),
        );
        await openSpread(tester, session);
        expect(session.loads, 1);
        expect(find.byTooltip('Double page'), findsNothing);
        expect(find.byType(Image), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  test('fixed preview rejects replaced chapters and changed text', () {
    final layout = FixedPageLayout.parse(convertedChapter)!;
    final target = reading.TextOffsetLocator(
      chapterIndex: 0,
      offset: 0,
      textRange: FlowTextIndex(convertedChapter).range(4, 8),
    );
    expect(layout.canNavigate(convertedChapter, target), isTrue);
    for (final (index, text) in [(1, convertedChapter.text), (0, 'SameEdit')]) {
      final changed = FlowChapter(
        index: index,
        title: '',
        sourceKey: convertedChapter.sourceKey,
        text: text,
        layoutFeatures: convertedChapter.layoutFeatures,
      );
      expect(layout.canNavigate(changed, target), isFalse);
    }
  });

  for (final (size, scale, origin) in [
    (const Size(390, 844), .325, const Offset(0, 162)),
    (const Size(800, 1000), .625, const Offset(25, 0)),
    (const Size(1280, 800), .5, const Offset(340, 0)),
  ]) {
    testWidgets('fixed page preserves source hits at $size', (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final hits = <reading.TextRange>[];
      final page = FixedPageLayout.parse(chapter)?.buildPage(hits.add);
      expect(page, isNotNull);
      await tester.pumpWidget(
        Directionality(textDirection: TextDirection.ltr, child: page!),
      );
      final labels = find.text('Same', findRichText: true);
      expect(labels, findsNWidgets(2));
      await tester.tapAt(const Offset(5, 5));
      expect(hits, isEmpty);
      for (final (label, y, start) in [
        (labels.last, 50.0, upperOffset),
        (labels.first, 1200.0, 0),
      ]) {
        final corner = origin + Offset(100, y) * scale;
        expect((tester.getTopLeft(label) - corner).distance, lessThan(.01));
        await tester.tapAt(corner + Offset(4, 4) * scale);
        expect(hits.last.start, start);
        expect(FlowTextIndex(chapter).textFor(hits.last), 'Same');
      }
      expect(hits, hasLength(2));
    });
  }

  testWidgets('zoom, pan and dismiss preserve the original reading position', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final scroll = ScrollController(initialScrollOffset: 320);
    addTearDown(scroll.dispose);
    final results = <reading.TextOffsetLocator?>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ListView(
            controller: scroll,
            children: [
              const SizedBox(height: 400),
              Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    results.add(
                      await showFixedPagePreview(
                        context,
                        FixedPageLayout.parse(chapter)!,
                      ),
                    );
                  },
                  child: const Text('Preview'),
                ),
              ),
              const SizedBox(height: 1200),
            ],
          ),
        ),
      ),
    );
    Future<void> open() async {
      await tester.tap(find.text('Preview'));
      await tester.pumpAndSettle();
    }

    final upper = find.text('Same', findRichText: true).last;
    await open();
    final initial = tester.getRect(upper);
    final top = tester.getBottomLeft(find.byType(AppBar)).dy;
    final center = Offset(195, (844 + top) / 2);
    expect(
      (initial.topLeft - center - const Offset(-500, -750) * .325).distance,
      lessThan(.01),
    );
    await magnify(tester, upper);
    expect(tester.getRect(upper).width, greaterThan(initial.width));
    final beforePan = tester.getCenter(upper);
    await tester.dragFrom(const Offset(190, 415), const Offset(0, 60));
    await tester.pumpAndSettle();
    expect(tester.getCenter(upper).dy, greaterThan(beforePan.dy));
    await tester.tap(find.byTooltip('Reset zoom'));
    await tester.pumpAndSettle();
    expect(tester.getRect(upper), initial);
    await magnify(tester, upper);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(results, [null]);
    expect(scroll.offset, 320);

    await open();
    expect(tester.getRect(upper), initial);
    for (final size in const [
      Size(844, 390),
      Size(800, 1000),
      Size(1280, 800),
    ]) {
      await magnify(tester, upper);
      await tester.binding.setSurfaceSize(size);
      await tester.pumpAndSettle();
      final frame = Rect.fromLTRB(
        0,
        tester.getBottomLeft(find.byType(AppBar)).dy,
        size.width,
        size.height,
      );
      expect(tester.getRect(find.byType(InteractiveViewer)), frame);
      final scale = (frame.width / 1200).clamp(0.0, frame.height / 1600);
      final expected = frame.center + const Offset(-500, -750) * scale;
      expect((tester.getTopLeft(upper) - expected).distance, lessThan(.01));
    }
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(results, [null, null]);
    expect(scroll.offset, 320);

    await open();
    await magnify(tester, upper);
    await tester.tap(upper);
    await tester.pumpAndSettle();
    final target = results.last!;
    expect(target.chapterIndex, chapter.index);
    expect(target.chapterId, chapter.sourceKey);
    expect(target.textRange!.start, upperOffset);
    expect(FlowTextIndex(chapter).textFor(target.textRange!), 'Same');
  });

  test('overlap or vertical clipping rejects the entire page', () {
    for (final y in [5, 899]) {
      final input = FlowChapter(
        index: 0,
        title: '',
        text: 'AB',
        layoutFeatures: const {FlowLayoutFeature.fixedLayout},
        transitionalHtml:
            '<meta name="viewport" content="height=900,width=800">'
            '<p style="position:absolute;top:0;left:0">A</p>'
            '<p style="position:absolute;top:${y}px;left:0">B</p>',
      );
      expect(FixedPageLayout.parse(input), isNull, reason: 'y=$y');
    }
  });

  test('unsupported or ambiguous pages leave the whole chapter to reflow', () {
    for (final (viewport, style) in [
      ('', 'left:0'),
      ('width=0,height=800', 'left:0'),
      ('width=800,height=900,width=400', 'left:0'),
      ('width=800,height=900', 'left:-1px'),
      ('width=800,height=900', 'left:50%'),
      ('width=800,height=900', 'left:900px'),
      ('width=800,height=900', 'left:799px'),
      ('width=800,height=900', 'left:0;transform:rotate(90deg)'),
    ]) {
      final input = FlowChapter(
        title: '',
        index: 0,
        text: 'A',
        layoutFeatures: const {FlowLayoutFeature.fixedLayout},
        transitionalHtml:
            '<meta name="viewport" content="$viewport">'
            '<p style="position:absolute;top:0;$style">A</p>',
      );
      expect(FixedPageLayout.parse(input), isNull, reason: '$viewport $style');
    }
  });
}

class _SpreadSession implements FlowFixedSpreadSource {
  _SpreadSession(this.other);
  final FlowChapter? other;
  int loads = 0;
  @override
  Future<FixedSpreadPartner?> fixedSpreadPartner(int index) async =>
      (index: 2, onLeft: true);
  @override
  Future<FlowChapter> loadChapter(int index) async {
    loads++;
    return other ?? (throw const FileSystemException('missing page'));
  }

  @override
  FlowDocument get document =>
      throw UnsupportedError('No book access expected');
  @override
  Future<void> close() async {}
}
