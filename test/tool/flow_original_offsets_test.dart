import 'dart:io';

import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/data/reader/mobi_flow_book.dart';
import 'package:fbooks/data/reader/mobi_parser.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

import '../../tool/flow_original_offsets.dart';

void main() {
  test('保留首标题和手写圆点，自动编号、空白和低代理项不能作为落点', () {
    final parsed = parseFlowHtml(
      '<h2>首</h2><ul><li>•甲</li></ul>'
      '<ol start="12"><li>𠮷</li><li value="5">甲</li></ol>',
    );
    final chapter = FlowChapter(
      index: 0,
      title: '',
      sourceKey: 'html:book.html',
      text: parsed.text,
      blocks: parsed.blocks,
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
