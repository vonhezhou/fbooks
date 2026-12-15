import 'dart:io';

import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/reading/reading_locator.dart' as reading;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/epub_fixed_page.dart';
import '../support/layout_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FlowChapter chapter;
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
    final session = await LocalFlowReadingSessionFactory().open(
      Publication(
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
      ),
    );
    addTearDown(session.close);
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

  for (final (size, scale, origin) in [
    (const Size(390, 844), .325, const Offset(0, 162)),
    (const Size(800, 1000), .625, const Offset(25, 0)),
    (const Size(1280, 800), .5, const Offset(340, 0)),
  ]) {
    testWidgets('fixed page preserves source hits at $size', (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final hits = <reading.TextRange>[];
      final page = fixedPagePreview(chapter, hits.add);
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
      expect(fixedPagePreview(input, (_) {}), isNull, reason: 'y=$y');
    }
  });

  test('unsupported or ambiguous pages leave the whole chapter to reflow', () {
    for (final (viewport, style) in [
      ('', 'left:0'),
      ('width=0,height=800', 'left:0'),
      ('width=800,height=900,width=400', 'left:0'),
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
      expect(
        fixedPagePreview(input, (_) {}),
        isNull,
        reason: '$viewport $style',
      );
    }
  });
}
