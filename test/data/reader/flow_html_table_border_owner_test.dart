import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/application/reader/flow_collapsed_table_layout.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_box_decoration.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';

Iterable<FlowTable> tables(List<FlowBlock> blocks) sync* {
  for (final block in blocks) {
    if (block.table case final value?) yield value;
    yield* tables(block.children);
  }
}
FlowTable table(FlowHtmlContent content) => tables(content.blocks).single;

void main() {
  test('table backgrounds stay on the actual table and its wrapper keeps table identity', () {
    final full = parseFlowHtml(
      '<div style="border:5px solid purple"><table style="border-collapse:collapse;padding:40px;background:#112233 url(bg.png)"><caption>Caption</caption><tr><td>A</td></tr></table></div>',
      preserveBlockStyles: true,
      resolveImage: (_) => Uint8List.fromList([1, 2, 3]),
    );
    final outer = full.blocks.single;
    expect(outer.boxKind, isNull);
    final wrapper = outer.children.single;
    expect(wrapper.boxKind, FlowBlockKind.table);
    final value = tables(wrapper.children).single;
    expect(value.background, isNotNull);
    expect(value.background!.bytes, [1, 2, 3]);
    expect(value.decoration!.leftToRight.backgroundColor!.argb, 0xff112233);
    expect(
      wrapper.background,
      isNotNull,
    ); // retained for unsupported-layout fallback.
    expect(
      buildFlowCollapsedTableLayout(
        value,
        fontSize: 18,
        rootRightToLeft: false,
      ),
      isNotNull,
    );
  });
  test('collapsed mode is gated by grid and font validation without changing wrapper styles', () {
    final parsed = parseFlowHtml(
      '<table style="border-collapse:collapse;border:4px solid red;padding:8px"><tr><td>A</td><td rowspan="2">B</td></tr><tr><td colspan="2">C</td></tr></table>',
      preserveBlockStyles: true,
    );
    final wrapper = parsed.blocks.single;
    final value = wrapper.children.single.table!;
    expect(
      buildFlowCollapsedTableLayout(
        value,
        fontSize: 18,
        rootRightToLeft: false,
      ),
      isNull,
    );
    expect(wrapper.decoration!.leftToRight.top.visible, isTrue);
    expect(wrapper.padding, isNotNull);
    final valid = parseFlowHtml(
      '<table style="border-collapse:collapse"><tr><td>A</td></tr></table>',
      preserveBlockStyles: true,
    );
    expect(
      buildFlowCollapsedTableLayout(
        table(valid),
        fontSize: double.nan,
        rootRightToLeft: false,
      ),
      isNull,
    );
  });
  const source = '''<table dir="rtl" style="border-collapse:collapse;border-inline-start:5px hidden red">
    <caption id="caption">Title</caption>
    <colgroup id="columns" span="9999999" style="border-inline-end:3px dotted blue">
      <col id="one" span="2" style="border-inline-start:4px double green"><col span="0" style="border-bottom:6px dashed red">
    </colgroup><colgroup span="2" style="border-top:1px solid blue"></colgroup>
    <thead style="border-bottom:1px solid red"><tr style="border-top:2px ridge green"><th id="head">A</th></tr></thead>
    <tbody style="border-inline:2px outset blue"><tr style="border-bottom:3px groove red"><td id="body">B</td></tr><tr id="empty"></tr></tbody>
    <tfoot style="border-top:4px dotted green"><tr><td>C</td></tr></tfoot></table>''';
  test('all border owners retain logical edges and actual track ranges without changing text', () {
    final full = parseFlowHtml(source, preserveBlockStyles: true);
    final legacy = parseFlowHtml(source);
    final value = table(full);
    expect(value.collapsedBorders, isTrue);
    expect(value.decoration!.hasPaint, isFalse);
    for (final rtl in [false, true]) {
      expect(
        value.decoration!.resolve(rtl).right.style,
        FlowBoxBorderStyle.hidden,
      );
      expect(
        value.columnGroups.first.decoration!.resolve(rtl).left.style,
        FlowBoxBorderStyle.dotted,
      );
      expect(
        value.columnLayout.first.decoration!.resolve(rtl).right.style,
        FlowBoxBorderStyle.double,
      );
    }
    expect(value.declaredColumns, 5);
    expect(value.columnLayout.map((c) => (c.start, c.span)), [(0, 2), (2, 1)]);
    expect(value.columnGroups.map((c) => (c.start, c.span)), [(0, 3), (3, 2)]);
    expect(value.rowGroups.map((r) => (r.start, r.span)), [
      (0, 1),
      (1, 2),
      (3, 1),
    ]);
    expect(value.rowLayout.map((r) => r.sourceIndex), [0, 1, null, 2]);
    expect(
      value.rowLayout.first.decoration!.leftToRight.top.style,
      FlowBoxBorderStyle.ridge,
    );
    expect(
      value.rowLayout[1].decoration!.leftToRight.bottom.style,
      FlowBoxBorderStyle.groove,
    );
    expect(
      value.rowGroups.last.decoration!.leftToRight.top.style,
      FlowBoxBorderStyle.dotted,
    );
    expect(value.rows, table(legacy).rows);
    expect(full.anchors, legacy.anchors);
    expect(full.anchors['one'], [5]);
    expect(
      FlowTextIndex.normalize(full.text),
      FlowTextIndex.normalize(legacy.text),
    );
  });
  test('legacy mode omits owner metadata and exposes no computed model', () {
    final value = table(parseFlowHtml(source));
    expect(value.collapsedBorders, isFalse);
    expect(value.decoration, isNull);
    expect(value.declaredColumns, 0);
    expect(value.columnLayout, isEmpty);
    expect(value.columnGroups, isEmpty);
    expect(value.rowGroups, isEmpty);
    expect(value.rowLayout, isEmpty);
  });
  test(
    'track span limits stay compact and ignore group span when columns exist',
    () {
      final value = table(
        parseFlowHtml(
          '<table><colgroup span="99999999999999999999"></colgroup><colgroup span="9999999"><col span="3"></colgroup><tr><td>A</td></tr></table>',
          preserveBlockStyles: true,
        ),
      );
      expect(value.declaredColumns, 1003);
      expect(value.columnGroups.map((c) => c.span), [1000, 3]);
      expect(value.columnLayout, hasLength(1));
      expect(value.columnLayout.single.start, 1000);
      expect(
        () => value.columnGroups.add(value.columnGroups.first),
        throwsUnsupportedError,
      );
    },
  );
  test('nested table tracks and empty row groups do not leak into outer owner ranges', () {
    final value = table(
      parseFlowHtml(
        '<table><colgroup span="1"></colgroup><thead></thead><tbody><tr><td>Outer<table><colgroup span="1000"></colgroup><tr><td>Inner</td></tr></table></td></tr></tbody></table>',
        preserveBlockStyles: true,
      ),
    );
    expect(value.declaredColumns, 1);
    expect(value.columnGroups, hasLength(1));
    expect(value.rowGroups.map((r) => (r.start, r.span)), [(0, 1)]);
    expect(value.rows.single.single, 'OuterInner');
  });
}
