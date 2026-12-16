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
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;

import 'package:fbooks/features/reader/presentation/epub_fixed_page.dart';

import '../../../support/layout_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FlowChapter chapter;
  late FlowChapter convertedChapter;
  late int upperOffset;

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
    final publication = Publication(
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
    final session = await LocalFlowReadingSessionFactory().open(publication);
    addTearDown(session.close);
    final converted = await ConvertingFlowReadingSessionFactory(
      legacy: LocalFlowReadingSessionFactory(),
      converter: () async => LocalEpubFlowConversion(
        LocalFlowConversionArtifacts(Directory('${directory.path}/cache')),
      ),
      loadRecords: (_) async => const FlowReadingCompatibilityRecords(),
    ).open(publication);
    addTearDown(converted.close);
    convertedChapter = await converted.loadChapter(0);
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

  final png = image.encodePng(image.Image(width: 60, height: 80));
  FlowChapter singleImage({
    String head = '',
    String body = '<img src="../images/page.png" alt="Page"/>',
    Uint8List? bytes,
  }) => FlowChapter(
    index: 1,
    title: 'Page',
    text: '',
    layoutFeatures: const {FlowLayoutFeature.fixedLayout},
    fixedLayoutHtml:
        '<html><head><meta name="viewport" content="width=60,height=80"/>$head</head><body>$body</body></html>',
    blocks: [FlowBlock.image(bytes ?? png, alternativeText: 'Page')],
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
    Future<void> magnify() async {
      final center = tester.getCenter(upper);
      final left = await tester.startGesture(center - const Offset(12, 0));
      final right = await tester.startGesture(center + const Offset(12, 0));
      await left.moveTo(center - const Offset(40, 0));
      await right.moveTo(center + const Offset(40, 0));
      await tester.pump();
      await left.up();
      await right.up();
      await tester.pumpAndSettle();
    }

    await open();
    final initial = tester.getRect(upper);
    final top = tester.getBottomLeft(find.byType(AppBar)).dy;
    final center = Offset(195, (844 + top) / 2);
    expect(
      (initial.topLeft - center - const Offset(-500, -750) * .325).distance,
      lessThan(.01),
    );
    await magnify();
    expect(tester.getRect(upper).width, greaterThan(initial.width));
    final beforePan = tester.getCenter(upper);
    await tester.dragFrom(const Offset(190, 415), const Offset(0, 60));
    await tester.pumpAndSettle();
    expect(tester.getCenter(upper).dy, greaterThan(beforePan.dy));
    await tester.tap(find.byTooltip('Reset zoom'));
    await tester.pumpAndSettle();
    expect(tester.getRect(upper), initial);
    await magnify();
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
      await magnify();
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
    await magnify();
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
