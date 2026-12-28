import 'dart:io';

import 'package:fbooks/application/reader/epub_original_position.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/data/reader/mobi_flow_book.dart';
import 'package:fbooks/data/reader/mobi_parser.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

import '../../tool/flow_original_offsets.dart';

void main() {
  FlowChapter chapterFor(String markup) {
    final parsed = parseFlowHtml(markup);
    return FlowChapter(
      index: 0,
      title: '',
      sourceKey: 'html:book.html',
      text: parsed.text,
      blocks: parsed.blocks,
    );
  }

  test('宿主只跳过首个标题节点，保留前后同名正文和后续标题', () {
    const markup = '<p>春</p><div><h2><b>春</b></h2></div><h3>春</h3><p>𠮷</p>';
    final chapter = chapterFor(markup);
    final body = html.parse(markup).body!;
    final offsets = FlowOriginalOffsets.matchViewport(chapter, body, '春春𠮷')!;
    expect(List.generate(5, offsets.toDom), [0, null, 1, 2, null]);
    expect(List.generate(4, offsets.toSource), [0, 2, 3, null]);
    expect(FlowOriginalOffsets.matchViewport(chapter, body, '春春𠮷甲'), isNull);
    final changed = html.parse(markup.replaceFirst('<b>春', '<b>秋')).body!;
    expect(FlowOriginalOffsets.matchViewport(chapter, changed, '春春𠮷'), isNull);
  });

  test('样式和 SVG 不改变标题位置，仍计入宿主文本预算', () {
    final chapter = chapterFor('<p>甲</p><h1>题</h1><p>𠮷</p>');
    const markup =
        '<style>p{color:red}</style><p>甲</p><h1>题</h1>'
        '<svg><text>图中文字</text></svg><p>𠮷</p>';
    final body = html.parse('<body>$markup</body>').body!;
    final offsets = FlowOriginalOffsets.matchViewport(chapter, body, '甲𠮷')!;
    expect(offsets.toSource(1), 2);
    expect(offsets.toDom(2), 1);
    expect(body.text, contains('图中文字'));
    for (final extra in [
      '<style>${'x' * EpubOriginalPosition.maxLength}</style>',
      '<style>x</style>' * 4096,
    ]) {
      final large = html.parse('<body>$extra$markup</body>').body!;
      expect(FlowOriginalOffsets.matchViewport(chapter, large, '甲𠮷'), isNull);
    }
  });

  test('含公式的首标题仍参与宿主定位，纯标题跳过后无可用位置', () {
    final body = html.parse('<h1><math><mi>x</mi></math></h1><p>山</p>').body!;
    final chapter = chapterFor('<p>x山</p>');
    final offsets = FlowOriginalOffsets.matchViewport(chapter, body, 'x山')!;
    expect(offsets.toSource(0), 0);
    expect(FlowOriginalOffsets.matchViewport(chapter, body, '山'), isNull);
    const title = '<h1>山</h1>';
    expect(
      FlowOriginalOffsets.matchViewport(
        chapterFor(title),
        html.parse(title).body!,
        '',
      ),
      isNull,
    );
  });

  test('保留首标题和手写圆点，自动编号、空白和低代理项不能作为落点', () {
    final chapter = chapterFor(
      '<h2>首</h2><ul><li>•甲</li></ul>'
      '<ol start="12"><li>𠮷</li><li value="5">甲</li></ol>',
    );
    expect(FlowTextIndex(chapter).text, '首••甲12.𠮷5.甲');
    const body = '首\n•甲 𠮷甲';
    final offsets = FlowOriginalOffsets.match(chapter, body)!;
    expect(List.generate(body.length, offsets.toSource), [
      0,
      null,
      2,
      3,
      null,
      7,
      null,
      11,
    ]);
    expect(List.generate(12, offsets.toDom), [
      0,
      null,
      2,
      3,
      null,
      null,
      null,
      5,
      null,
      null,
      null,
      7,
    ]);
    for (final changed in ['首甲𠮷甲', '首••甲𠮷甲', '首•甲𠮷乙', '首•甲𠮷甲乙']) {
      expect(FlowOriginalOffsets.match(chapter, changed), isNull);
    }
  });

  test('KF8 第二章 2191 保留可见首字，像素取整不影响重开位置', () async {
    final bytes = await File('test/fixtures/mobi/kf8-navigation.azw3')
        .readAsBytes();
    final chapter = await MobiFlowBook(bytes).chapter(2);
    final markup = parseMobiForFlow(bytes).files.html[2].content;
    final body = html.parse(markup).body!.text;
    final offsets = FlowOriginalOffsets.match(chapter, body)!;
    expect(offsets.toDom(2191), 2844);
    OriginalViewport view(int y, {int start = 2819}) =>
        (body: body, start: start, scroll: (0, y), size: (402, 778));
    // 回退字体下合成前仍露出上一行，不能用稳定后的回读补作成功。
    expect(
      () => offsets.verifySeek(
        target: 2191,
        moved: view(1577, start: 2756),
        reread: view(1578),
      ),
      throwsA(isA<StateError>().having((e) => e.message, '阶段', '首字不稳定')),
    );
    final first = offsets.verifySeek(
      target: 2191,
      moved: view(1578),
      reread: view(1579),
    );
    expect(first, 2171);
    final stored = ReadingLocatorCodec.encode(
      TextOffsetLocator(
        chapterIndex: 2,
        chapterId: chapter.sourceKey,
        offset: 0,
        textRange: FlowTextIndex(chapter).range(first, first),
      ),
    );
    final restored = ReadingLocatorCodec.decode(
      type: stored.type,
      value: stored.value,
    ) as TextOffsetLocator;
    final reopened = FlowTextIndex(await MobiFlowBook(bytes).chapter(2));
    expect(restored.chapterId, reopened.chapterKey);
    expect(reopened.validate(restored.textRange!), TextRangeStatus.resolved);
    expect(restored.textRange!.start, 2171);
  });

  test('后续回读不能补救首次定位失败、正文不符或首字漂移', () {
    const markup = '<h2>题</h2><p>春 夏秋</p>';
    final offsets = FlowOriginalOffsets.matchViewport(
      chapterFor(markup),
      html.parse(markup).body!,
      '春 夏秋',
    )!;
    OriginalViewport view(int start, {String body = '春 夏秋', int width = 390}) =>
        (body: body, start: start, scroll: (0, 0), size: (width, 800));
    int verify(OriginalViewport? moved, OriginalViewport? reread) =>
        offsets.verifySeek(target: 2, moved: moved, reread: reread);
    expect(verify(view(0), view(0)), 1);
    expect(() => verify(null, view(0)), throwsStateError);
    expect(() => verify(view(0), null), throwsStateError);
    expect(() => verify(view(0, body: '春 夏冬'), view(0)), throwsStateError);
    expect(() => verify(view(0), view(0, body: '春 夏冬')), throwsStateError);
    expect(() => verify(view(0), view(0, width: 800)), throwsStateError);
    expect(() => verify(view(1), view(1)), throwsStateError);
    expect(() => verify(view(3), view(3)), throwsStateError);
  });

  test('KF8 目录的十二个同类列表项均按原文顺序往返', () async {
    final bytes = await File('test/fixtures/mobi/kf8-navigation.azw3')
        .readAsBytes();
    final files = parseMobiForFlow(bytes).files.html;
    final book = MobiFlowBook(bytes);
    final chapter = await book.chapter(13);
    final body = html.parse(files[13].content).body!.text;
    final source = FlowTextIndex(chapter).text;
    final offsets = FlowOriginalOffsets.match(chapter, body)!;
    final markers = '•'.allMatches(source).toList();
    expect(markers, hasLength(12));
    for (final marker in markers) {
      expect(offsets.toDom(marker.start), isNull);
      final raw = offsets.toDom(marker.end)!;
      expect(body[raw], source[marker.end]);
      expect(offsets.toSource(raw), marker.end);
    }
  });
}
