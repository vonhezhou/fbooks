import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('caption alignment and direction use author cascade without changing legacy defaults', () {
    for (final (value, alignment) in [
      ('left', FlowBlockAlignment.left),
      ('right', FlowBlockAlignment.right),
      ('center', FlowBlockAlignment.center),
      ('justify', FlowBlockAlignment.justify),
      ('start', FlowBlockAlignment.start),
      ('end', FlowBlockAlignment.end),
      ('inherit', FlowBlockAlignment.center),
      ('unset', FlowBlockAlignment.center),
      ('initial', FlowBlockAlignment.start),
      ('bogus', FlowBlockAlignment.center),
    ]) {
      for (final direction in ['ltr', 'rtl']) {
        final source =
            '<table style="text-align:center" dir="$direction"><caption style="text-align:$value">Caption</caption><tr><td>Cell</td></tr></table>';
        final full = parseFlowHtml(source, preserveBlockStyles: true);
        final caption = full.blocks.first;
        expect(caption.alignment, alignment, reason: value);
        expect(caption.rightToLeft, direction == 'rtl');
        final old = parseFlowHtml(source);
        expect(old.blocks.first.alignment, isNull);
        expect(old.blocks.first.rightToLeft, isNull);
        expect(full.text, old.text);
      }
    }
    final content = parseFlowHtml(
      '<table dir="rtl"><caption dir="ltr" style="text-align:end">Caption</caption><tr><td>Cell</td></tr></table>',
      preserveBlockStyles: true,
    );
    expect(content.blocks.first.rightToLeft, isFalse);
    expect(content.blocks.first.alignment, FlowBlockAlignment.end);
  });

  test('caption styling preserves canonical text images links anchors revision and old ranges', () {
    const source =
        '<table id="table" dir="rtl"><caption id="caption" style="text-align:end"><a id="link" href="#cell">Caption</a><img src="img.png"></caption><tbody id="rows"><tr><td id="cell">Cell</td></tr></tbody></table>';
    FlowHtmlContent parse(bool styled) => parseFlowHtml(
      source,
      preserveBlockStyles: styled,
      resolveImage: (_) => Uint8List.fromList([1]),
      resolveLink: (_) => const FlowLinkTarget(chapterIndex: 0, anchor: 'cell'),
    );
    final old = parse(false), full = parse(true);
    FlowTextIndex index(FlowHtmlContent value) => FlowTextIndex(
      FlowChapter(
        index: 0,
        title: 'Caption',
        text: value.text,
        blocks: value.blocks,
      ),
    );
    expect(full.text, old.text);
    expect(full.anchors, old.anchors);
    expect(full.blocks.map((b) => b.kind), old.blocks.map((b) => b.kind));
    expect(full.blocks.last.imageBytes, [1]);
    expect(full.blocks.first.inlines.first.linkTarget!.anchor, 'cell');
    expect(index(full).revision, index(old).revision);
    expect(
      index(full).validate(index(old).range(0, 7)),
      TextRangeStatus.resolved,
    );
  });
}
