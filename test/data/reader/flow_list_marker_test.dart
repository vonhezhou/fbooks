import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  const source =
      '<ol start="7"><li id="first">Alpha <strong id="inline">one</strong>.</li><li value="12" id="second">Beta two.</li><li id="third">Gamma.</li></ol>';
  test('既有语义格式默认保留标记正文及锚点坐标', () {
    final parsed = parseFlowHtml(source);
    expect(parsed.blocks.map((b) => b.marker), ['7.', '12.', '13.']);
    expect(
      FlowTextIndex.normalize(parsed.text),
      '7.Alphaone.12.Betatwo.13.Gamma.',
    );
    expect(parsed.anchors['first'], [0]);
    expect(parsed.anchors['inline'], [7]);
    expect(parsed.anchors['second'], [11]);
    expect(
      parsed.blocks.every((b) => b.markerMode == FlowListMarkerMode.text),
      isTrue,
    );
  });
  test('装饰模式保留编号但正文、锚点与旧 EPUB DOM 坐标一致', () {
    final parsed = parseFlowHtml(
      source,
      listMarkerMode: FlowListMarkerMode.decoration,
    );
    final oldText = html.parse(source).body!.text;
    final oldIndex = FlowTextIndex(
      FlowChapter(
        index: 0,
        title: 'List',
        sourceKey: 'epub:list',
        text: oldText,
      ),
    );
    final newIndex = FlowTextIndex(
      FlowChapter(
        index: 0,
        title: 'List',
        sourceKey: 'epub:list',
        text: parsed.text,
        blocks: parsed.blocks,
      ),
    );
    expect(parsed.blocks.map((b) => b.marker), ['7.', '12.', '13.']);
    expect(newIndex.text, oldIndex.text);
    expect(newIndex.revision, oldIndex.revision);
    expect(parsed.anchors['first'], [0]);
    expect(parsed.anchors['inline'], [5]);
    expect(parsed.anchors['second'], [9]);
    expect(parsed.anchors['third'], [17]);
    final oldRange = oldIndex.range(9, 17);
    expect(newIndex.validate(oldRange), TextRangeStatus.resolved);
    expect(newIndex.textFor(oldRange), 'Beta two.');
  });
  test('嵌套、倒序、空项目与 RTL 装饰均不增加正文偏移', () {
    const input =
        '<ol reversed dir="rtl"><li id="a"><p>A</p><p>B</p><ul><li id="nested">داخل</li></ul></li><li value="6" id="empty"></li><li id="last">End</li></ol>';
    final parsed = parseFlowHtml(
      input,
      listMarkerMode: FlowListMarkerMode.decoration,
    );
    expect(parsed.blocks.map((b) => b.marker), ['3.', null, '•', '6.', '5.']);
    expect(
      FlowTextIndex.normalize(parsed.text),
      FlowTextIndex.normalize(html.parse(input).body!.text),
    );
    expect(parsed.anchors['a'], [0]);
    expect(parsed.anchors['nested'], [2]);
    expect(parsed.anchors['empty'], [6]);
    expect(parsed.anchors['last'], [6]);
    expect(
      parsed.blocks
          .where((b) => b.marker != null)
          .every((b) => b.rightToLeft == true),
      isTrue,
    );
  });
  test('显式标记模式独立于编号长度，普通文本块及无字块行为保持一致', () {
    const text = [FlowInline(text: 'Body')];
    for (final marker in ['•', '123456.', '第十章']) {
      final body = FlowBlock.text(
        text,
        marker: marker,
        markerMode: FlowListMarkerMode.decoration,
      );
      expect(body.text, 'Body');
      expect(FlowBlock.text(text, marker: marker).text, '$marker Body');
    }
    expect(const FlowBlock.text(text).text, 'Body');
    expect(const FlowBlock.divider().text, isEmpty);
  });
}
