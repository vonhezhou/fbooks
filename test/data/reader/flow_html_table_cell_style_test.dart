import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_box_decoration.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('header default centering depends on computed parent alignment', () {
    for (final (value, expected) in [
      ('', FlowBlockAlignment.center), ('start', FlowBlockAlignment.center),
      ('initial', FlowBlockAlignment.center), ('inherit', FlowBlockAlignment.center),
      ('left', FlowBlockAlignment.left), ('right', FlowBlockAlignment.right),
      ('end', FlowBlockAlignment.end), ('center', FlowBlockAlignment.center),
      ('justify', FlowBlockAlignment.justify),
    ]) {
      for (final dir in ['ltr', 'rtl']) {
        final table = parseFlowHtml('<table dir="$dir" style="text-align:$value"><tr><th>Header</th><td>Cell</td></tr></table>', preserveBlockStyles: true).blocks.single.table!;
        expect(table.cellStyles.single.first.alignment, expected, reason: '$value $dir');
      }
    }
    final table = parseFlowHtml('<table style="text-align:right"><tr><th style="text-align:center">Center</th><th style="text-align:initial">Start</th><th align="left">Left</th></tr></table>', preserveBlockStyles: true).blocks.single.table!;
    expect(table.cellStyles.single.map((cell) => cell.alignment).toList(), [FlowBlockAlignment.center, FlowBlockAlignment.start, FlowBlockAlignment.left]);
  });
  test(
    'invisible cell borders retain hidden versus none for later conflicts',
    () {
      final table = parseFlowHtml(
        '<table><tr><td style="border:2px hidden red"></td><td style="border:2px none blue"></td></tr></table>',
        preserveBlockStyles: true,
      ).blocks.single.table!;
      final hidden = table.cellStyles.single.first.decoration!.leftToRight;
      final none = table.cellStyles.single.last.decoration!.leftToRight;
      expect(hidden.top.style, FlowBoxBorderStyle.hidden);
      expect(none.top.style, FlowBoxBorderStyle.none);
      expect(hidden.hasPaint, isFalse);
      expect(none.hasPaint, isFalse);
    },
  );
  test('full tables retain computed spacing while legacy tables omit it', () {
    const source =
        '<div style="border-spacing:1em 2rem"><table style="border-spacing:inherit"><tr><td id="a">Alpha</td><td>Beta</td></tr></table></div>';
    final full = parseFlowHtml(source, preserveBlockStyles: true);
    final table = full.blocks.single.table!;
    expect(table.spacing!.horizontal.value, 1);
    expect(table.spacing!.horizontal.unit, FlowLengthUnit.em);
    expect(table.spacing!.vertical.value, 2);
    expect(table.spacing!.vertical.unit, FlowLengthUnit.rootEm);
    final legacy = parseFlowHtml(source);
    expect(legacy.blocks.single.table!.spacing, isNull);
    expect(
      FlowTextIndex.normalize(full.text),
      FlowTextIndex.normalize(legacy.text),
    );
    expect(full.anchors, legacy.anchors);
  });
  test('default, initial and explicit zero spacing remain distinct', () {
    for (final (style, expected) in [
      ('', 2.0),
      ('border-spacing:initial', 0.0),
      ('border-spacing:0', 0.0),
    ]) {
      final table = parseFlowHtml(
        '<table style="$style"><tr><td>A</td></tr></table>',
        preserveBlockStyles: true,
      ).blocks.single.table!;
      expect(table.spacing!.horizontal.value, expected);
      expect(table.spacing!.vertical.value, expected);
    }
  });
  for (final entry in {
    'left': FlowBlockAlignment.left,
    'right': FlowBlockAlignment.right,
    'start': FlowBlockAlignment.start,
    'end': FlowBlockAlignment.end,
    'center': FlowBlockAlignment.center,
    'justify': FlowBlockAlignment.justify,
  }.entries) {
    test(
      'physical and logical text alignment remain distinct: ${entry.key}',
      () {
        final content = parseFlowHtml(
          '<p dir="rtl" style="text-align:${entry.key}">Text</p>',
        );
        expect(content.blocks.single.alignment, entry.value);
      },
    );
  }
  for (final keyword in ['inherit', 'unset', 'initial']) {
    test('text alignment $keyword resolves inherited or initial value', () {
      final content = parseFlowHtml(
        '<div style="text-align:center"><p style="text-align:$keyword">Text</p></div>',
      );
      expect(
        content.blocks.single.alignment,
        keyword == 'initial'
            ? FlowBlockAlignment.start
            : FlowBlockAlignment.center,
      );
    });
  }
  for (final value in ['bogus', 'left right', '0', 'url(align)']) {
    test('unsupported alignment retains earlier declaration: $value', () {
      final content = parseFlowHtml(
        '<p style="text-align:left;text-align:$value">Text</p>',
      );
      expect(content.blocks.single.alignment, FlowBlockAlignment.left);
    });
  }
  test('case, escaped CSS and valid presentation hints preserve alignment', () {
    expect(
      parseFlowHtml('<p dir="rtl" align="RIGHT">Text</p>')
          .blocks
          .single
          .alignment,
      FlowBlockAlignment.right,
    );
    expect(
      parseFlowHtml(r'<p style="text-align:\6c eft">Text</p>')
          .blocks
          .single
          .alignment,
      FlowBlockAlignment.left,
    );
    expect(
      parseFlowHtml(
        '<div style="text-align:center"><p align="bogus">Text</p></div>',
      ).blocks.single.alignment,
      FlowBlockAlignment.center,
    );
  });
  const source =
      '<table dir="rtl" style="text-align:center"><tr style="text-align:right">'
      '<th id="a" style="padding-block:1em 2em;padding-inline:5% 3px;border-inline:2px solid #1234;'
      'background:rgba(2,4,6,.5) url(art.png) right bottom/contain no-repeat">Alpha</th>'
      '<td id="b" dir="ltr" style="padding:0;border:none;background:transparent;text-align:unset"></td>'
      '</tr></table>';
  test(
    'cell projection preserves directional lengths, paint and empty cells',
    () {
      final bytes = Uint8List.fromList([1, 2, 3]);
      final content = parseFlowHtml(
        source,
        preserveBlockStyles: true,
        resolveImage: (_) => bytes,
      );
      final table = content.blocks.single.table!;
      expect(table.rows.single, ['Alpha', '']);
      final first = table.cellStyles.single.first;
      final second = table.cellStyles.single.last;
      expect(first.padding!.leftToRight.top.unit, FlowLengthUnit.em);
      expect(first.padding!.leftToRight.top.value, 1);
      expect(first.padding!.leftToRight.bottom.value, 2);
      expect(first.padding!.leftToRight.right.unit, FlowLengthUnit.percent);
      expect(first.padding!.leftToRight.right.value, 5);
      expect(first.padding!.rightToLeft.right.value, 5);
      expect(first.padding!.leftToRight.left.value, 3);
      expect(first.decoration!.leftToRight.right.visible, isTrue);
      expect(first.decoration!.leftToRight.right.width.value, 2);
      expect(first.decoration!.leftToRight.right.color.argb, 0x44112233);
      expect(first.decoration!.leftToRight.backgroundColor!.argb, 0x80020406);
      expect(first.background!.bytes, bytes);
      expect(first.alignment, FlowBlockAlignment.right);
      expect(first.rightToLeft, isTrue);
      expect(second.padding!.leftToRight.left.value, 0);
      expect(second.decoration, isNotNull);
      expect(second.decoration!.hasPaint, isFalse);
      expect(second.background, isNull);
      expect(second.alignment, FlowBlockAlignment.right);
      expect(second.rightToLeft, isFalse);
    },
  );
  test(
    'cell boxes do not inherit row padding or border without explicit inherit',
    () {
      final content = parseFlowHtml(
        '<table><tr style="padding:9px;border:3px solid #1234"><td>A</td>'
        '<td style="padding:inherit;border:inherit">B</td></tr></table>',
        preserveBlockStyles: true,
      );
      final cells = content.blocks.single.table!.cellStyles.single;
      expect(cells.first.padding, isNull);
      expect(cells.first.decoration, isNull);
      expect(cells.last.padding!.leftToRight.top.value, 9);
      expect(cells.last.decoration!.leftToRight.top.width.value, 3);
    },
  );
  test('missing cell background resource preserves text and color', () {
    final content = parseFlowHtml(
      source,
      preserveBlockStyles: true,
      resolveImage: (_) => null,
    );
    final cell = content.blocks.single.table!.cellStyles.single.first;
    expect(cell.background, isNull);
    expect(cell.decoration!.leftToRight.backgroundColor!.argb, 0x80020406);
    expect(content.blocks.single.table!.rows.single.first, 'Alpha');
  });
  test('lightweight and legacy projection do not request cell background resources', () {
    for (final preserve in [false, true]) {
      final content = parseFlowHtml(
        source,
        preserveBlockStyles: preserve,
        includeImages: !preserve,
        resolveImage: (_) => throw StateError('unexpected read'),
      );
      expect(content.text, 'Alpha\t');
      if (!preserve) expect(content.blocks.single.table!.cellStyles, isEmpty);
    }
  });
  test('cell styles retain old text, anchors, revision and range', () {
    final old = parseFlowHtml(source);
    final styled = parseFlowHtml(source, preserveBlockStyles: true);
    FlowTextIndex index(FlowHtmlContent value) => FlowTextIndex(
      FlowChapter(index: 0, title: '', text: value.text, blocks: value.blocks),
    );
    expect(styled.text, old.text);
    expect(styled.anchors, old.anchors);
    expect(index(styled).revision, index(old).revision);
    expect(index(styled).textFor(index(old).range(0, 5)), 'Alpha');
  });

  FlowTable styledTable(String source) =>
      parseFlowHtml(source, preserveBlockStyles: true).blocks.single.table!;
  test(
    'table UA middle alignment does not override authored row text alignment',
    () {
      final table = styledTable(
        '<table dir="rtl"><tr style="text-align:right"><th>A</th><td>B</td></tr></table>',
      );
      expect(table.rightToLeft, isTrue);
      expect(
        table.cellStyles.single.first.alignment,
        FlowBlockAlignment.right,
      );
      expect(table.cellStyles.single.last.alignment, FlowBlockAlignment.right);
      expect(
        table.cellStyles.single.every(
          (cell) =>
              cell.verticalAlignment == FlowTableCellVerticalAlignment.middle,
        ),
        isTrue,
      );
    },
  );
  test('table row groups and rows supply the default cell vertical alignment', () {
    for (final group in ['thead', 'tbody', 'tfoot']) {
      for (final (value, expected) in [
        ('top', FlowTableCellVerticalAlignment.top),
        ('middle', FlowTableCellVerticalAlignment.middle),
        ('bottom', FlowTableCellVerticalAlignment.bottom),
        ('baseline', FlowTableCellVerticalAlignment.baseline),
      ]) {
        final table = styledTable(
          '<table><$group style="vertical-align:$value"><tr><th>A</th><td>B</td></tr></$group></table>',
        );
        expect(table.cellStyles.single.map((cell) => cell.verticalAlignment), [
          expected,
          expected,
        ], reason: '$group $value');
      }
    }
    final table = styledTable(
      '<table><tbody style="vertical-align:bottom"><tr style="vertical-align:top"><th>A</th><td>B</td></tr></tbody></table>',
    );
    expect(table.cellStyles.single.map((cell) => cell.verticalAlignment), [
      FlowTableCellVerticalAlignment.top,
      FlowTableCellVerticalAlignment.top,
    ]);
  });
  test(
    'table vertical defaults keep group boundaries author overrides and resets',
    () {
      final table = styledTable(
        '<table style="vertical-align:top"><tbody><tr><td>A</td></tr></tbody><tbody style="vertical-align:inherit"><tr><td>B</td></tr><tr style="vertical-align:bottom"><td style="vertical-align:unset">C</td></tr><tr style="vertical-align:initial"><td>D</td></tr><tr valign="BOTTOM"><td>E</td></tr><tr valign="BOTTOM" style="vertical-align:top"><td valign="MIDDLE">F</td></tr><tr style="vertical-align:bottom"><td valign="MIDDLE" style="vertical-align:top">G</td></tr></tbody></table>',
      );
      expect(table.cellStyles.map((row) => row.single.verticalAlignment), [
        FlowTableCellVerticalAlignment.middle,
        FlowTableCellVerticalAlignment.top,
        FlowTableCellVerticalAlignment.baseline,
        FlowTableCellVerticalAlignment.baseline,
        FlowTableCellVerticalAlignment.bottom,
        FlowTableCellVerticalAlignment.middle,
        FlowTableCellVerticalAlignment.top,
      ]);
    },
  );
  test('cell hints override UA and yield to author styles', () {
    final table = styledTable(
      '<table><tr><th align="RIGHT" valign="TOP">A</th><td align="right" valign="top" style="text-align:left;vertical-align:bottom">B</td></tr></table>',
    );
    expect(table.cellStyles.single.first.alignment, FlowBlockAlignment.right);
    expect(
      table.cellStyles.single.first.verticalAlignment,
      FlowTableCellVerticalAlignment.top,
    );
    expect(table.cellStyles.single.last.alignment, FlowBlockAlignment.left);
    expect(
      table.cellStyles.single.last.verticalAlignment,
      FlowTableCellVerticalAlignment.bottom,
    );
  });
  test('cell explicit inheritance reads row values instead of UA defaults', () {
    final table = styledTable(
      '<table><tr style="text-align:right;vertical-align:bottom"><th style="text-align:inherit;vertical-align:inherit">A</th></tr></table>',
    );
    expect(table.cellStyles.single.single.alignment, FlowBlockAlignment.right);
    expect(
      table.cellStyles.single.single.verticalAlignment,
      FlowTableCellVerticalAlignment.bottom,
    );
  });
  for (final value in ['initial', 'unset']) {
    test('cell non-inherited vertical alignment $value resets to baseline', () {
      final table = styledTable(
        '<table><tr><td style="vertical-align:$value">A</td></tr></table>',
      );
      expect(
        table.cellStyles.single.single.verticalAlignment,
        FlowTableCellVerticalAlignment.baseline,
      );
    });
  }
}
