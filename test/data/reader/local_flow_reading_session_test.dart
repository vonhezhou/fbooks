import 'package:fbooks/application/reader/flow_link_resolver.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_background_image.dart';
import 'package:fbooks/domain/reading/flow_text_decoration_line.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:fbooks/domain/reading/flow_box_decoration.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_table_grid.dart';
import 'package:fbooks/application/reader/flow_table_caption_group.dart';

import 'dart:convert';
import 'dart:io';

import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';

import '../../support/epub_style_fixture.dart';
import '../../support/minimal_font_fixture.dart';

import 'package:archive/archive.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final oversized in [false, true]) {
    test(
      'empty anchor proof stays scoped to its source chapter oversized=$oversized',
      () async {
        final directory = await Directory.systemTemp.createTemp(
          'fbooks-empty-anchors-',
        );
        addTearDown(() => directory.delete(recursive: true));
        final archive = ZipDecoder().decodeBytes(
          epubStyleFixture(containerFont()),
        );
        archive.addFile(
          _textArchiveFile('OPS/body.xhtml', '''<html><body>
        ${oversized ? ' ' * 40000 : ''}<h1>Title</h1>
        <script>poison</script><style>poison</style>
        <p id="">A<svg><text>hidden</text></svg>B<math><mi>hidden</mi></math></p>
        <a name="">C</a><div name="not-an-anchor">D</div>
      </body></html>'''),
        );
        archive.addFile(
          _textArchiveFile(
            'OPS/second.xhtml',
            '<html><body><h1>Second</h1><p>A<a name="named">B</a></p></body></html>',
          ),
        );
        final file = File('${directory.path}/source.epub');
        await file.writeAsBytes(ZipEncoder().encode(archive));
        final session =
            await LocalFlowReadingSessionFactory(registerFont: (_) async {})
                .open(
                  _publication(
                    id: 'empty-proof',
                    file: file,
                    format: PublicationFormat.epub,
                  ),
                );
        addTearDown(session.close);
        final search = session as FlowSearchReadingSession;
        final anchors = session as FlowAnchorReadingSession;
        expect(await anchors.loadUniqueAnchors(0), isEmpty);
        expect(FlowTextIndex(await search.loadSearchChapter(0)).text, 'ABCD');
        expect(await anchors.loadUniqueAnchors(0), isEmpty);
        await search.loadSearchChapter(0);
        expect(await anchors.loadUniqueAnchors(1), {'named': 1});
        expect(await anchors.loadUniqueAnchors(0), isEmpty);
        await search.loadSearchChapter(0);
        await search.loadSearchChapter(1);
        expect(await anchors.loadUniqueAnchors(1), {'named': 1});
        await search.loadSearchChapter(1);
        expect(await anchors.loadUniqueAnchors(0), isEmpty);
        expect(await anchors.loadUniqueAnchors(1), {'named': 1});
        expect(FlowTextIndex(await session.loadChapter(0)).text, 'ABCD');
      },
    );
  }

  for (final (oversized, nestedMath) in [
    (false, false),
    (true, false),
    (false, true),
  ]) {
    test(
      'adjacent search and anchor reads preserve independent DOM cleanup oversized=$oversized nestedMath=$nestedMath',
      () async {
        final directory = await Directory.systemTemp.createTemp(
          'fbooks-anchor-dom-',
        );
        addTearDown(() => directory.delete(recursive: true));
        final archive = ZipDecoder().decodeBytes(
          epubStyleFixture(containerFont()),
        );
        archive.addFile(
          _textArchiveFile('OPS/body.xhtml', '''<html><body>
        ${oversized ? ' ' * 40000 : ''}
        <h1 id="heading"><svg><text id="heading-hidden">hidden</text>${nestedMath ? '<foreignObject><math id="heading-equation"><mi>y</mi></math></foreignObject>' : ''}</svg>Title</h1>
        <style>p{color:red}</style><script id="script">poison</script>
        <p id="paragraph">A<svg id="svg"><text id="svg-hidden">hidden</text></svg>B</p>
        <math id="equation" display="block"><mi>x</mi></math>
        <p id="duplicate">C</p><p id="duplicate">D</p><a name="legacy">E</a>
      </body></html>'''),
        );
        final file = File('${directory.path}/source.epub');
        await file.writeAsBytes(ZipEncoder().encode(archive));
        final factory = LocalFlowReadingSessionFactory(
          registerFont: (_) async {},
        );
        final reference = await factory.open(
          _publication(
            id: 'reference',
            file: file,
            format: PublicationFormat.epub,
          ),
        );
        addTearDown(reference.close);
        final expected = await (reference as FlowAnchorReadingSession)
            .loadUniqueAnchors(0);
        expect(expected['paragraph'], 0);
        expect(expected['svg'], 1);
        expect(expected['equation'], 2);
        expect(expected['legacy'], 4);
        for (final hidden in [
          'duplicate',
          'heading-hidden',
          'svg-hidden',
          'script',
          'heading-equation',
        ]) {
          expect(expected, isNot(contains(hidden)));
        }
        final session = await factory.open(
          _publication(
            id: 'cached',
            file: file,
            format: PublicationFormat.epub,
          ),
        );
        addTearDown(session.close);
        final search = session as FlowSearchReadingSession;
        final anchors = session as FlowAnchorReadingSession;
        final before = await search.loadSearchChapter(0);
        expect(FlowTextIndex(before).text, nestedMath ? 'TitleABCDE' : 'ABCDE');
        expect(await anchors.loadUniqueAnchors(0), expected);
        expect(await anchors.loadUniqueAnchors(0), expected);
        await search.loadSearchChapter(0);
        await search.loadSearchChapter(1);
        expect(await anchors.loadUniqueAnchors(0), expected);
        expect(
          FlowTextIndex(await session.loadChapter(0)).revision,
          FlowTextIndex(before).revision,
        );
      },
    );
  }

  test('EPUB link styles retain search revisions target ranges and private history', () async {
    final directory = await Directory.systemTemp.createTemp('fbooks-link-css-');
    addTearDown(() => directory.delete(recursive: true));
    final chapters = <FlowChapter>[];
    final links = <FlowLinkContent?>[];
    for (final active in [false, true]) {
      final archive = ZipDecoder().decodeBytes(
        epubStyleFixture(containerFont()),
      );
      final source =
          '<html><head><style>${active ? "@supports selector(:any-link) and selector(:link) and selector(:visited){a:link{font-weight:700}a:visited{font-weight:900}a:not(:any-link){font-weight:900}}" : ""}</style></head><body><p id="target">Before <a href="#target">Link</a> after.</p></body></html>';
      archive.addFile(_textArchiveFile('OPS/body.xhtml', source));
      final file = File('${directory.path}/link-$active.epub');
      await file.writeAsBytes(ZipEncoder().encode(archive));
      final session = await LocalFlowReadingSessionFactory().open(
        _publication(
          id: 'link-$active',
          file: file,
          format: PublicationFormat.epub,
        ),
      );
      addTearDown(session.close);
      final search = await (session as FlowSearchReadingSession)
          .loadSearchChapter(0);
      final chapter = await session.loadChapter(0);
      chapters.add(chapter);
      expect(chapter.text, search.text);
      final projection = parseFlowHtml(
        chapter.transitionalHtml!,
        preserveBlockStyles: true,
        resolveLink: decodeFlowLink,
      );
      final run = projection.blocks.single.inlines.singleWhere(
        (run) => run.text == 'Link',
      );
      expect(run.fontWeight, active ? 700 : 400);
      expect(run.linkTarget, isNotNull);
      expect(run.linkTarget!.chapterIndex, 0);
      expect(run.linkTarget!.anchor, 'target');
      expect(projection.anchors['target'], [0]);
      links.add(
        await (session as FlowLinkReadingSession).loadLinkContent(
          const FlowLinkTarget(chapterIndex: 0, anchor: 'target'),
        ),
      );
    }
    final before = FlowTextIndex(chapters.first);
    final after = FlowTextIndex(chapters.last);
    expect(after.revision, before.revision);
    final start = before.text.indexOf('Link');
    final oldRange = before.range(start, start + 4);
    expect(after.textFor(oldRange), 'Link');
    expect(after.validate(oldRange), TextRangeStatus.resolved);
    expect(
      links.last!.locator.textRange!.start,
      links.first!.locator.textRange!.start,
    );
    expect(
      links.last!.locator.textRange!.end,
      links.first!.locator.textRange!.end,
    );
    expect(
      links.last!.locator.textRange!.revision,
      links.first!.locator.textRange!.revision,
    );
  });
  test('EPUB worker keeps caption alignment direction and old canonical coordinates', () async {
    final directory = await Directory.systemTemp.createTemp('fbooks-caption-');
    addTearDown(() => directory.delete(recursive: true));
    final archive = ZipDecoder().decodeBytes(epubStyleFixture(containerFont()));
    const body =
        '<html><body><table dir="ltr"><caption id="caption" dir="rtl" style="text-align:end">Caption אבג 12.</caption><tr><td id="cell">Cell</td></tr></table></body></html>';
    final bytes = utf8.encode(body);
    archive.addFile(ArchiveFile('OPS/body.xhtml', bytes.length, bytes));
    final file = File('${directory.path}/caption.epub');
    await file.writeAsBytes(ZipEncoder().encode(archive));
    final session = await LocalFlowReadingSessionFactory().open(
      _publication(id: 'caption', file: file, format: PublicationFormat.epub),
    );
    addTearDown(session.close);
    final searchable = await (session as FlowSearchReadingSession)
        .loadSearchChapter(0);
    final chapter = await session.loadChapter(0);
    final projection = parseFlowHtml(
      chapter.transitionalHtml!,
      preserveBlockStyles: true,
    );
    final old = parseFlowHtml(body);
    expect(chapter.text, searchable.text);
    expect(projection.text, old.text);
    expect(projection.anchors, old.anchors);
    expect(
      flowTableCaptionGroup(projection.blocks.first)!.captions.first.alignment,
      FlowBlockAlignment.end,
    );
    expect(
      flowTableCaptionGroup(projection.blocks.first)!
          .captions
          .first
          .rightToLeft,
      isTrue,
    );
    final before = FlowTextIndex(
      FlowChapter(
        index: 0,
        title: chapter.title,
        sourceKey: chapter.sourceKey,
        text: old.text,
        blocks: old.blocks,
      ),
    );
    expect(
      FlowTextIndex(chapter).validate(before.range(0, 7)),
      TextRangeStatus.resolved,
    );
  });
  test('worker applies assessed supports without changing old text, revisions or anchors', () async {
    final directory = await Directory.systemTemp.createTemp(
      'fbooks-supports-worker-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final indexes = <FlowTextIndex>[];
    final chapters = <FlowChapter>[];
    for (final active in [false, true]) {
      final archive = ZipDecoder().decodeBytes(
        epubStyleFixture(containerFont()),
      );
      final conditional = active
          ? '''@supports (font-weight:700.0) and selector(li:is(.entry,#choice-missing):where(li)) and (text-decoration-line:underline) and (background-size:contain) and (background-repeat:no-repeat repeat) and (background-image:URL(probe.png)) and (background:url(probe.png) center/contain no-repeat repeat scroll padding-box border-box) and (not future-tech(url(probe.png))) and (not (future url(probe.png))) and selector(:/* root \\70 */r\\6f ot) and selector(p:/* empty */\\65 mpty) and selector(*/* \\70 : ) url(probe.png) */|/* type */\\6c i#\\62 eta/**/[/**/data-\\72 ole/**/|/**/="\\55 RN:BETA]#FAKE.FAKE" i][data-tags~=W\\4f RD/**/\\69/**/][data-tags^=YES i][data-tags\$=word s][data-tags*=WORD I][*|LANG|=EN]:/* nth head */nth-\\63 hild(-\\6e /* ) url(probe.png) */+1):nth-last-\\63 hild(-\\6e/**/+1):nth-of-\\74 ype(/* before */\\4f DD/* after */):/* not head */n\\6f t(|*):/* not head */n\\6f t(/* before */*/* prefix */|/* type */\\64 iv/* after */):/* not head */n\\6f t(/* before */div/**/>/**/.entry[|lang=EN],#missing.note/* after */):/* not head */n\\6f t(/* before */:nth-last-of-\\74 ype(3\\6e/**/+0)/* after */):/* not head */n\\6f t([/**/data-\\72 ole/**/^/**/="\\55 RN" \\73]):nth-last-of-\\74 ype(2\\6e/**/+1):/* not head */n\\6f t(|*):/* not head */n\\6f t(/* before */*/* prefix */|/* type */\\64 iv/* after */):/* not head */n\\6f t(/* before */div/**/>/**/.entry[|lang=EN],#missing.note/* after */):/* not head */n\\6f t(/* before */:nth-last-of-\\74 ype(3\\6e/**/+0)/* after */):/* not head */n\\6f t([/**/data-\\72 ole/**/^/**/="\\55 RN" \\73])) {
        @media screen {
          @counter-style TextFallback {system:cyclic;symbols:"yes";}
          @counter-style Named {system:cyclic;symbols:URL("images/pic.gif");fallback:TextFallback;suffix:")";}
          @future token{@counter-style Named{system:cyclic;symbols:"bad";}.entry{font-style:normal}}
          @media screen\u000bbad{@counter-style Named{system:cyclic;symbols:"bad";}.entry{font-style:normal}}
          :/* root \\70 */r\\6f ot */* \\70 : ) url(probe.png) */|/* type */\\6c i#\\62 eta/**/[/**/data-\\72 ole/**/|/**/="\\55 RN:BETA]#FAKE.FAKE" i][data-tags~=W\\4f RD/**/\\69/**/][data-tags^=YES i][data-tags\$=word s][data-tags*=WORD I][*|LANG|=EN]:/* nth head */nth-\\63 hild(-\\6e /* ) url(probe.png) */+1):nth-last-\\63 hild(-\\6e/**/+1):nth-of-\\74 ype(/* before */\\4f DD/* after */):/* not head */n\\6f t(|*):/* not head */n\\6f t(/* before */*/* prefix */|/* type */\\64 iv/* after */):/* not head */n\\6f t(/* before */div/**/>/**/.entry[|lang=EN],#missing.note/* after */):/* not head */n\\6f t(/* before */:nth-last-of-\\74 ype(3\\6e/**/+0)/* after */):/* not head */n\\6f t([/**/data-\\72 ole/**/^/**/="\\55 RN" \\73]):nth-last-of-\\74 ype(2\\6e/**/+1):/* not head */n\\6f t(|*):/* not head */n\\6f t(/* before */*/* prefix */|/* type */\\64 iv/* after */):/* not head */n\\6f t(/* before */div/**/>/**/.entry[|lang=EN],#missing.note/* after */):/* not head */n\\6f t(/* before */:nth-last-of-\\74 ype(3\\6e/**/+0)/* after */):/* not head */n\\6f t([/**/data-\\72 ole/**/^/**/="\\55 RN" \\73]):is(li.entry,#choice-missing):where(li){font-weight:bold;text-decoration-line:underline;background:inherit;background-color:rgba(2,4,6,.5);background-attachment:SCROLL;background-origin:PADDING-BOX;background-clip:BORDER-BOX}
          .broken\u000bname{font-style:normal;background-image:url(bad.png)}
          :scope > body .entry{unknown\u0000name:value;font-family:"bad\n;font-style:italic;font-style:normal\u000bitalic;font-\u000bstyle:normal}
        }
      }
      @supports (font-weight:450) {@counter-style Named{system:cyclic;symbols:"bad";}}
      @supports not (display:grid) {@counter-style Named{system:cyclic;symbols:"unknown";}}'''
          : '';
      final controlledCss = utf8.encode('''
        @import "bad.css" screen\u000bbad;
        @counter-style Named {system:cyclic;symbols:"base";suffix:")";}
        $conditional''');
      archive.addFile(
        ArchiveFile('OPS/controlled.css', controlledCss.length, controlledCss),
      );
      final package = utf8.decode(
        archive.findFile('OPS/book.opf')!.content as List<int>,
      );
      archive.addFile(
        _textArchiveFile(
          'OPS/book.opf',
          package.replaceFirst(
            '</manifest>',
            '<item id="controlled" href="controlled.css" media-type="text/css"/></manifest>',
          ),
        ),
      );
      final body = utf8.encode(
        '''<html><head><link rel="stylesheet" href="controlled.css"/></head><body><h1>Body</h1><p>Alpha</p>
        <ol style="list-style-type:Named;background:URL(&quot;images/pic.gif&quot;) center/contain no-repeat repeat scroll padding-box border-box"><li id="beta" class="other\tentry" data-role="urn:beta]#fake.fake-part" data-tags="yes\tword" lang="en">Beta</li></ol><p>Omega</p></body></html>''',
      );
      archive.addFile(ArchiveFile('OPS/body.xhtml', body.length, body));
      final file = File('${directory.path}/supports-$active.epub');
      await file.writeAsBytes(ZipEncoder().encode(archive));
      final session = await LocalFlowReadingSessionFactory().open(
        _publication(
          id: 'supports-$active',
          file: file,
          format: PublicationFormat.epub,
        ),
      );
      addTearDown(session.close);
      final chapter = await session.loadChapter(0);
      chapters.add(chapter);
      final index = FlowTextIndex(chapter);
      indexes.add(index);
      final projection = parseFlowHtml(
        chapter.transitionalHtml!,
        preserveBlockStyles: true,
        listMarkerMode: FlowListMarkerMode.decoration,
      );
      Iterable<FlowBlock> descend(List<FlowBlock> blocks) sync* {
        for (final block in blocks) {
          yield block;
          yield* descend(block.children);
        }
      }

      final item = descend(projection.blocks)
          .singleWhere((b) => b.kind == FlowBlockKind.listItem);
      expect(item.marker, active ? 'yes)' : 'base)');
      expect(item.markerParts != null, active);
      if (active) {
        expect(item.fontWeight, 700);
        expect(item.fontStyle, FlowFontStyle.italic);
        expect(item.inlines.single.decorationLines, {
          FlowTextDecorationLine.underline,
        });
        final decoratedItem = descend(projection.blocks).singleWhere(
          (block) =>
              block.boxKind == FlowBlockKind.listItem &&
              block.background != null,
        );
        expect(decoratedItem.background!.fit, FlowBackgroundFit.contain);
        expect(decoratedItem.background!.repeat, FlowBackgroundRepeat.vertical);
        expect(
          item.markerParts!.whereType<FlowListMarkerRaster>().single.bytes,
          decoratedItem.background!.bytes,
        );
        expect(
          descend(projection.blocks).any((b) => b.background != null),
          isTrue,
        );
      }
      final projected = FlowTextIndex(
        FlowChapter(
          index: chapter.index,
          title: chapter.title,
          text: chapter.text,
          sourceKey: chapter.sourceKey,
          blocks: projection.blocks,
        ),
      );
      expect(projected.revision, index.revision);
      expect(projected.text, index.text);
      final search = await (session as FlowSearchReadingSession)
          .loadSearchChapter(0);
      expect(search.text, chapter.text);
      final link = await (session as FlowLinkReadingSession).loadLinkContent(
        const FlowLinkTarget(chapterIndex: 0, anchor: 'beta'),
      );
      expect(
        index.validate(link!.locator.textRange!),
        TextRangeStatus.resolved,
      );
      expect(link.locator.textRange!.start, index.text.indexOf('Beta'));
    }
    expect(indexes[1].text, indexes[0].text);
    expect(indexes[1].revision, indexes[0].revision);
    expect(chapters[1].sourceKey, chapters[0].sourceKey);
  });
  test('EPUB decorative boxes preserve search revisions and old link ranges', () async {
    final directory = await Directory.systemTemp.createTemp(
      'fbooks-numbered-epub-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final indexes = <FlowTextIndex>[];
    final links = <FlowLinkContent?>[];
    for (final (style, numbered, expected) in [
      ('upper-roman', false, ['I.', 'II.']),
      ('upper-roman', true, ['IV.', 'IX.']),
      ('cjk-decimal', true, ['四、', '九、']),
      ('lower-greek', true, ['δ.', 'ι.']),
      ('hiragana-iroha', true, ['に、', 'り、']),
      ('arabic-indic', true, ['٤.', '٩.']),
      ('armenian', true, ['Դ.', 'Թ.']),
      ('georgian', true, ['დ.', 'თ.']),
      ('hebrew', true, ['ד.', 'ט.']),
      ('cjk-heavenly-stem', true, ['丁、', '壬、']),
      ('simp-chinese-formal', true, ['肆、', '玖、']),
      ('japanese-formal', true, ['四、', '九、']),
      ('korean-hangul-formal', true, ['사,', '구,']),
      ('ethiopic-numeric', true, ['፬/', '፱/']),
      ('Binary', true, ['[100]', '[1001]']),
      ('Padded', true, ['000100) ', '001001) ']),
      ('Extended', true, ['[000100]', '[001001]']),
      ('Media', true, ['[000100]', '[001001]']),
      ('Missing', true, ['4.', '9.']),
      (r'\45 scaped', true, ['(000100)', '(001001)']),
    ]) {
      final archive = ZipDecoder().decodeBytes(
        epubStyleFixture(containerFont()),
      );
      final body =
          '<html><head><style>'
          '@counter-style Binary {system:numeric;symbols:"0" "1";prefix:"[";suffix:"]";}'
          '@counter-style Padded {system:numeric;symbols:"0" "1";pad:6 "0";suffix:") ";}'
          '@counter-style Extended {system:extends Padded;prefix:"[";suffix:"]";}'
          '@media screen {@media all {@counter-style Media {system:extends Extended;}}}'
          '@media print {@counter-style Media {system:cyclic;symbols:"bad";}}'
          r'@counter-style \45 scaped {system:extends Padded;prefix:"(";suffix:")";}'
          '</style></head><body><h1>Body</h1>'
          '<ol type="a" dir="rtl" style="list-style-type:$style;font:italic 5e2 1e0em/1.2e0em BookMissing,serif;font-weight:9e2\u00a0;font-weight:5e2!\\69 mportant;font-weight:600;list-style-position:outside;margin-block:15px -5%;margin-inline:auto 2em;padding-block:12px 5%;padding-inline:1em 2em;border-inline:2px solid #1234;border-inline-end-width:4px;border-block:3px solid #1234;background-color:rgba(2,4,6,.5);background-image:url(images/pic.gif);list-style-image:url(images/pic.gif)" ${numbered ? 'start="4" reversed="reversed"' : ''}>'
          '<li style="text-decoration:underline"><span style="text-decoration:none">Alpha one.</span></li><li id="beta" style="font:18px serif;text-decoration-line:overline" ${numbered ? 'value="9"' : ''}>Beta two.</li>'
          '</ol></body></html>';
      final bytes = utf8.encode(body);
      archive.addFile(ArchiveFile('OPS/body.xhtml', bytes.length, bytes));
      final file = File('${directory.path}/${indexes.length}-$numbered.epub');
      await file.writeAsBytes(ZipEncoder().encode(archive));
      final session = await LocalFlowReadingSessionFactory().open(
        _publication(id: 'lists', file: file, format: PublicationFormat.epub),
      );
      addTearDown(session.close);
      final chapter = await session.loadChapter(0);
      final search = await (session as FlowSearchReadingSession)
          .loadSearchChapter(0);
      indexes.add(FlowTextIndex(chapter));
      expect(search.text, chapter.text);
      expect(indexes.last.text, 'Alphaone.Betatwo.');
      final projected = parseFlowHtml(
        chapter.transitionalHtml!,
        listMarkerMode: FlowListMarkerMode.decoration,
        preserveBlockStyles: true,
      );
      expect(
        projected.blocks.single.children.where(
          (block) => block.markerImage != null,
        ),
        hasLength(2),
      );
      expect(
        projected.blocks.single.children.map((block) => block.marker),
        expected,
      );
      expect(
        projected.blocks.single.children.every(
          (block) => block.markerOutside == true,
        ),
        isTrue,
      );
      expect(
        projected.blocks.single.children.map((block) => block.fontWeight),
        [500, 400],
      );
      expect(
        projected.blocks.single.children.map(
          (block) => block.inlines.first.fontWeight,
        ),
        [500, 400],
      );
      expect(projected.blocks.single.children.map((block) => block.fontStyle), [
        FlowFontStyle.italic,
        FlowFontStyle.normal,
      ]);
      expect(
        projected.blocks.single.children.map(
          (block) => block.inlines.first.fontStyle,
        ),
        [FlowFontStyle.italic, FlowFontStyle.normal],
      );
      expect(projected.blocks.single.background, isNotNull);
      expect(
        projected.blocks.single.children.map(
          (block) => block.inlines.first.decorationLines,
        ),
        [
          {FlowTextDecorationLine.underline},
          {FlowTextDecorationLine.overline},
        ],
      );
      expect(
        projected.blocks.single.children.map((block) => block.fontFamilies),
        [
          ['BookMissing', 'serif'],
          ['serif'],
        ],
      );
      expect(
        projected.blocks.single.children.map(
          (block) => block.inlines.first.fontFamilies,
        ),
        [
          ['BookMissing', 'serif'],
          ['serif'],
        ],
      );
      expect(
        projected.blocks.single.decoration!.leftToRight.backgroundColor!.argb,
        0x80020406,
      );
      expect(
        projected.blocks.single.decoration!.leftToRight.top.color.argb,
        0x44112233,
      );
      expect(
        projected.blocks.single.decoration!.leftToRight.top.width.value,
        3,
      );
      expect(
        projected.blocks.single.decoration!.leftToRight.left.width.value,
        4,
      );
      expect(
        projected.blocks.single.decoration!.rightToLeft.left.width.value,
        4,
      );
      expect(
        projected.blocks.single.decoration!.rightToLeft.right.width.value,
        2,
      );
      expect(projected.blocks.single.margin!.leftToRight.top.value, 15);
      expect(projected.blocks.single.margin!.leftToRight.bottom.value, -5);
      expect(projected.blocks.single.margin!.leftToRight.right, isNull);
      expect(projected.blocks.single.margin!.leftToRight.left!.value, 2);
      expect(projected.blocks.single.margin!.rightToLeft.right, isNull);
      expect(projected.blocks.single.margin!.rightToLeft.left!.value, 2);
      expect(projected.blocks.single.padding!.leftToRight.top.value, 12);
      expect(projected.blocks.single.padding!.leftToRight.right.value, 1);
      expect(projected.blocks.single.padding!.rightToLeft.right.value, 1);
      expect(projected.blocks.single.padding!.leftToRight.left.value, 2);
      final projectedIndex = FlowTextIndex(
        FlowChapter(
          index: chapter.index,
          title: chapter.title,
          sourceKey: chapter.sourceKey,
          text: projected.text,
          blocks: projected.blocks,
        ),
      );
      expect(projectedIndex.revision, indexes.last.revision);
      expect(projectedIndex.textFor(indexes.last.range(9, 17)), 'Beta two.');
      expect(projected.anchors['beta'], [9]);

      if (numbered) {
        expect(chapter.transitionalHtml, contains('start="4"'));
        expect(chapter.transitionalHtml, contains('value="9"'));
      }
      links.add(
        await (session as FlowLinkReadingSession).loadLinkContent(
          const FlowLinkTarget(chapterIndex: 0, anchor: 'beta'),
        ),
      );
    }
    expect(indexes.last.revision, indexes.first.revision);
    final oldRange = indexes.first.range(9, 17);
    expect(indexes.last.textFor(oldRange), 'Beta two.');
    final oldLink = links.first!.locator.textRange!;
    final newLink = links.last!.locator.textRange!;
    expect(
      (
        newLink.chapterKey,
        newLink.revision,
        newLink.start,
        newLink.end,
        newLink.version,
      ),
      (
        oldLink.chapterKey,
        oldLink.revision,
        oldLink.start,
        oldLink.end,
        oldLink.version,
      ),
    );
    expect(links.last!.locator.textRange!.start, 9);
  });
  test(
    'worker preserves table cell boxes, direction and old link ranges',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'fbooks-cell-boxes-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final archive = ZipDecoder().decodeBytes(
        epubStyleFixture(containerFont()),
      );
      final body = utf8.encode(
        '<html><head><style>colgroup{width:8em}col{width:6em}tr{height:4em}th {width:6e0em;width:0..5px;height:6e0em;height:0..5px;padding-block:4\\Q;padding-inline:2em 4e0%;border-inline:2px solid #1234;background:rgba(2,4,6,.5) url(images/pic.gif) right bottom/contain no-repeat}</style></head>'
        '<body><h1>Body</h1><table dir="ltr" style="direction:\\72 tl;border-spacing:1em 3pt;border-collapse:collapse;background:#112233 url(images/pic.gif) center/cover"><colgroup style="border-top:1px dotted red"><col span="2" style="border-bottom:3px double blue"></colgroup><tbody style="border-bottom:2px dashed green;vertical-align:bottom"><tr style="text-align:right"><th colspan="2" rowspan="0">Alpha</th><td id="beta" dir="ltr" style="padding:0;border:none;text-align:unset">Beta</td><td style="empty-cells:hide;padding:4px;border:2px hidden red"></td></tr></tbody></table></body></html>',
      );
      archive.addFile(ArchiveFile('OPS/body.xhtml', body.length, body));
      final file = File('${directory.path}/table.epub');
      await file.writeAsBytes(ZipEncoder().encode(archive));
      final session = await LocalFlowReadingSessionFactory().open(
        _publication(id: 'cells', file: file, format: PublicationFormat.epub),
      );
      addTearDown(session.close);
      final chapter = await session.loadChapter(0);
      final search = await (session as FlowSearchReadingSession)
          .loadSearchChapter(0);
      final projection = parseFlowHtml(
        chapter.transitionalHtml!,
        preserveBlockStyles: true,
      );
      final wrapper = projection.blocks.single;
      expect(wrapper.boxKind, FlowBlockKind.table);
      final table = wrapper.children.single.table!;
      expect(table.background!.bytes, isNotEmpty);
      expect(table.decoration!.leftToRight.backgroundColor!.argb, 0xff112233);
      final first = table.cellStyles.single.first;
      expect(first.minimumHeight!.value, 6);
      expect(first.minimumWidth!.value, 6);
      expect(first.minimumWidth!.unit, FlowLengthUnit.em);
      expect(first.minimumHeight!.unit, FlowLengthUnit.em);
      final second = table.cellStyles.single[1];
      expect(table.rows.single, ['Alpha', 'Beta', '']);
      expect(
        table.cellStyles.single.map((cell) => cell.verticalAlignment),
        everyElement(FlowTableCellVerticalAlignment.bottom),
      );
      expect(table.collapsedBorders, isTrue);
      expect(table.declaredColumns, 2);
      expect(table.columnGroups.single.span, 2);
      expect(table.columnGroups.single.minimumWidth!.value, 8);
      expect(table.columnLayout.single.minimumWidth!.value, 6);
      expect(table.columnLayout.single.minimumWidth!.unit, FlowLengthUnit.em);
      expect(
        table.columnLayout.single.decoration!.leftToRight.bottom.style,
        FlowBoxBorderStyle.double,
      );
      expect(
        table.rowGroups.single.decoration!.leftToRight.bottom.style,
        FlowBoxBorderStyle.dashed,
      );
      expect(table.cellStyles.single.last.hideEmptyDecoration, isTrue);
      expect(
        table.cellStyles.single.last.decoration!.leftToRight.top.style,
        FlowBoxBorderStyle.hidden,
      );
      expect(table.spacing!.horizontal.unit, FlowLengthUnit.em);
      expect(table.spacing!.horizontal.value, 1);
      expect(table.spacing!.vertical.value, 4);
      expect(table.rowLayout.single.sourceIndex, 0);
      expect(table.rowLayout.single.minimumHeight!.value, 4);
      expect(table.rowLayout.single.minimumHeight!.unit, FlowLengthUnit.em);
      expect(table.rowLayout.single.cells.first.columnSpan, 2);
      expect(table.rowLayout.single.cells.first.rowSpan, 0);
      final grid = buildFlowTableGrid(table)!;
      expect(grid.columns, 4);
      expect(grid.cells.first.rowSpan, 1);
      expect(grid.cells.last.column, 3);
      expect(first.padding!.leftToRight.right.unit, FlowLengthUnit.em);
      expect(first.padding!.leftToRight.right.value, 2);
      expect(first.padding!.leftToRight.top.unit, FlowLengthUnit.pixels);
      expect(first.padding!.leftToRight.top.value, closeTo(96 / 25.4, 1e-10));
      expect(first.padding!.rightToLeft.left.unit, FlowLengthUnit.percent);
      expect(first.padding!.rightToLeft.left.value, 4);
      expect(first.decoration!.leftToRight.left.color.argb, 0x44112233);
      expect(first.decoration!.leftToRight.backgroundColor!.argb, 0x80020406);
      expect(first.background!.bytes, isNotEmpty);
      expect(first.rightToLeft, isTrue);
      expect(first.alignment, FlowBlockAlignment.right);
      expect(second.padding!.leftToRight.left.value, 0);
      expect(second.decoration!.hasPaint, isFalse);
      expect(second.rightToLeft, isFalse);
      expect(second.alignment, FlowBlockAlignment.right);
      expect(search.text, chapter.text);
      final projectedChapter = FlowChapter(
        index: chapter.index,
        title: chapter.title,
        text: chapter.text,
        sourceKey: chapter.sourceKey,
        blocks: projection.blocks,
      );
      final index = FlowTextIndex(chapter);
      expect(FlowTextIndex(projectedChapter).revision, index.revision);
      final link = await (session as FlowLinkReadingSession).loadLinkContent(
        const FlowLinkTarget(chapterIndex: 0, anchor: 'beta'),
      );
      expect(
        index.validate(link!.locator.textRange!),
        TextRangeStatus.resolved,
      );
      expect(link.locator.textRange!.start, 5);
    },
  );

  test('worker resolves nested styles and packaged fonts without changing search or link coordinates', () async {
    final directory = await Directory.systemTemp.createTemp(
      'fbooks-styled-epub-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/styled.epub');
    await file.writeAsBytes(epubStyleFixture(containerFont()));
    var registrations = 0;
    final session =
        await LocalFlowReadingSessionFactory(
          registerFont: (font) async {
            registrations++;
            throw StateError('engine unavailable');
          },
        ).open(
          _publication(
            id: 'styled',
            file: file,
            format: PublicationFormat.epub,
          ),
        );
    addTearDown(session.close);
    final searchable = await (session as FlowSearchReadingSession)
        .loadSearchChapter(0);
    expect(registrations, 0);
    expect(searchable.embeddedFonts, isEmpty);
    expect(searchable.text, isNot(contains('letter-spacing')));
    final chapter = await session.loadChapter(0);
    expect(registrations, 1);
    expect(chapter.text, searchable.text);
    expect(chapter.embeddedFonts, hasLength(1));
    expect(chapter.embeddedFonts.single.faces.single, containerFont());
    expect(
      chapter.transitionalHtml,
      contains(chapter.embeddedFonts.single.family),
    );
    expect(chapter.transitionalHtml, isNot(contains('@import')));
    expect(chapter.transitionalHtml, isNot(contains('https:')));
    expect(chapter.transitionalHtml, contains('data:image/gif;base64,'));
    expect(identical(await session.loadChapter(0), chapter), isTrue);
    expect(registrations, 1);
    final second = await session.loadChapter(1);
    expect(registrations, 1);
    expect(
      identical(second.embeddedFonts.single, chapter.embeddedFonts.single),
      isTrue,
    );
    final link = await (session as FlowLinkReadingSession).loadLinkContent(
      const FlowLinkTarget(chapterIndex: 0, anchor: 'anchor'),
    );
    expect(link, isNotNull);
    expect(
      FlowTextIndex(chapter).validate(link!.locator.textRange!),
      TextRangeStatus.resolved,
    );
  });

  test(
    'loads an EPUB chapter on demand with packaged resources and CSS',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'fbooks-epub-test-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}/sample.epub');

      final archive = Archive()
        ..addFile(
          _textArchiveFile(
            'META-INF/container.xml',
            '''<?xml version="1.0"?>
            <container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OEBPS/book.opf" /></rootfiles></container>''',
          ),
        )
        ..addFile(
          _textArchiveFile('OEBPS/book.opf', '''<package xmlns="http://www.idpf.org/2007/opf" version="2.0"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>Sample</dc:title></metadata><manifest>
              <item id="first" href="first.xhtml" media-type="application/xhtml+xml" />
              <item id="second" href="second.xhtml" media-type="application/xhtml+xml" />
              <item id="pixel" href="images/pixel.gif" media-type="image/gif" />
              <item id="style" href="styles/book.css" media-type="text/css" />
              <item id="nav" href="nav.ncx" media-type="application/x-dtbncx+xml" />
            </manifest><spine toc="nav">
              <itemref idref="first" />
              <itemref idref="second" />
            </spine></package>'''),
        )
        ..addFile(
          _textArchiveFile(
            'OEBPS/nav.ncx',
            '<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/"><head></head><docTitle><text>Sample</text></docTitle><navMap><navPoint id="first" playOrder="1"><navLabel><text>Beginning</text></navLabel><content src="first.xhtml" /></navPoint><navPoint id="second" playOrder="2"><navLabel><text>Ending</text></navLabel><content src="second.xhtml" /></navPoint></navMap></ncx>',
          ),
        )
        ..addFile(
          _textArchiveFile(
            'OEBPS/styles/book.css',
            'p { color: #123456; font-style: italic; }',
          ),
        )
        ..addFile(
          _textArchiveFile(
            'OEBPS/first.xhtml',
            '<html><head><link rel="stylesheet" href="styles/book.css" /></head><body><h1>First</h1><p>Hello <em>world</em>.</p><p><img src="images/pixel.gif" alt="A pixel" /></p><table><tr><th>Year</th><th>Sales</th></tr><tr><td>2025</td><td>42</td></tr></table><p><a href="second.xhtml#afterword">Read the next chapter</a></p><p>Second paragraph.</p></body></html>',
          ),
        )
        ..addFile(
          ArchiveFile('OEBPS/images/pixel.gif', _pixelGif.length, _pixelGif),
        )
        ..addFile(
          _textArchiveFile(
            'OEBPS/second.xhtml',
            '<html><body><h1>Second</h1><p id="afterword">Goodbye world.</p></body></html>',
          ),
        );
      await file.writeAsBytes(ZipEncoder().encode(archive));

      final session = await LocalFlowReadingSessionFactory().open(
        _publication(id: 'epub', file: file, format: PublicationFormat.epub),
      );
      addTearDown(session.close);

      expect(session.document.chapters.map((chapter) => chapter.title), [
        'Beginning',
        'Ending',
      ]);
      expect(session.document.chapters.first.transitionalHtml, isNull);

      await file.delete();

      final searchable = await (session as FlowSearchReadingSession)
          .loadSearchChapter(0);
      expect(searchable.transitionalHtml, isNull);
      expect(searchable.inlines, isEmpty);
      final first = await session.loadChapter(0);
      final cachedFirst = await session.loadChapter(0);

      expect(searchable.text, first.text);
      expect(searchable.sourceKey, first.sourceKey);
      expect(first.hasTransitionalHtml, isTrue);
      expect(identical(first, cachedFirst), isTrue);
      expect(first.title, 'First');
      expect(first.sourceKey, session.document.chapters.first.sourceKey);
      expect(first.sourceKey, contains('first.xhtml#'));
      expect(first.sourceKey, isNot((await session.loadChapter(1)).sourceKey));
      expect(first.transitionalHtml, contains('color: #123456'));
      expect(
        session.document.chapters.first.estimatedCharacterCount,
        greaterThan(0),
      );
      expect(first.transitionalHtml, contains('<em>world</em>'));
      expect(first.transitionalHtml, contains('data:image/gif;base64,'));
      expect(first.transitionalHtml, contains('<table>'));
      expect(first.transitionalHtml, contains('fbooks://chapter/1'));
      expect(session.document.tableOfContents.map((entry) => entry.title), [
        'Beginning',
        'Ending',
      ]);
    },
  );

  test('managed TXT uses publication title and retains its canonical range after file renaming', () async {
    final directory = await Directory.systemTemp.createTemp(
      'fbooks-text-test-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/notes.txt');
    await file.writeAsString('A plain-text chapter.');

    final session = await LocalFlowReadingSessionFactory().open(
      _publication(id: 'text', file: file, format: PublicationFormat.text),
    );

    addTearDown(session.close);
    expect(session.document.chapters.single.title, 'text');
    expect(session.document.chapters.single.text, 'A plain-text chapter.');
    final range = FlowTextIndex(await session.loadChapter(0)).range(2, 8);
    final managed = await file.rename(
      '${directory.path}/be2da5df-5e07-4f3c-a72f-247bdc6ae34a.txt',
    );
    final reopened = await LocalFlowReadingSessionFactory().open(
      _publication(id: 'text', file: managed, format: PublicationFormat.text),
    );
    addTearDown(reopened.close);
    expect(reopened.document.chapters.single.title, 'text');
    expect(
      FlowTextIndex(await reopened.loadChapter(0)).validate(range),
      TextRangeStatus.resolved,
    );
  });

  test('EPUB3 NAV chapters use the shared reflowable reading path', () async {
    final directory = await Directory.systemTemp.createTemp('fbooks-epub3-');
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/sample.epub');
    final text = List.filled(200, '同一章节内的流式文字应随窗口重新分页。').join();
    final archive = Archive()
      ..addFile(
        _textArchiveFile(
          'META-INF/container.xml',
          '<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container">'
              '<rootfiles><rootfile full-path="book.opf" /></rootfiles></container>',
        ),
      )
      ..addFile(
        _textArchiveFile(
          'book.opf',
          '<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="id">'
              '<metadata xmlns:dc="http://purl.org/dc/elements/1.1/">'
              '<dc:identifier id="id">sample</dc:identifier><dc:title>Sample</dc:title>'
              '<dc:language>zh</dc:language>'
              '<meta property="dcterms:modified">2026-10-28T00:00:00Z</meta>'
              '</metadata><manifest>'
              '<item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav" />'
              '<item id="chapter" href="chapter.xhtml" media-type="application/xhtml+xml" />'
              '</manifest><spine><itemref idref="chapter" /></spine></package>',
        ),
      )
      ..addFile(
        _textArchiveFile(
          'nav.xhtml',
          '<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops">'
              '<head><title>Contents</title></head><body><nav epub:type="toc"><ol>'
              '<li><a href="chapter.xhtml">Chapter</a></li>'
              '</ol></nav></body></html>',
        ),
      )
      ..addFile(
        _textArchiveFile(
          'chapter.xhtml',
          '<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops">'
              '<head><title>Chapter</title></head>'
              '<body><section epub:type="chapter"><h1>Chapter</h1><p>$text</p>'
              '</section></body></html>',
        ),
      );
    await file.writeAsBytes(ZipEncoder().encode(archive));
    final session = await LocalFlowReadingSessionFactory().open(
      _publication(id: 'epub3', file: file, format: PublicationFormat.epub),
    );
    addTearDown(session.close);
    expect(session.document.chapters, hasLength(1));
    expect(session.document.tableOfContents.single.title, 'Chapter');
    final chapter = await session.loadChapter(0);
    expect(chapter.title, 'Chapter');
    expect(chapter.text, text);
    expect(chapter.transitionalHtml, contains('<p>$text</p>'));
  });
}

final _pixelGif = base64Decode(
  'R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==',
);

ArchiveFile _textArchiveFile(String name, String text) {
  final bytes = utf8.encode(text);
  return ArchiveFile(name, bytes.length, bytes);
}

Publication _publication({
  required String id,
  required File file,
  required PublicationFormat format,
}) {
  return Publication(
    id: id,
    source: const LibrarySource(
      id: 'local-library',
      kind: LibrarySourceKind.local,
      name: 'Local library',
    ),
    title: id,
    format: format,
    assets: [
      PublicationAsset(
        id: '$id-file',
        publicationId: id,
        kind: PublicationAssetKind.localFile,
        location: Uri.file(file.path),
      ),
    ],
  );
}
