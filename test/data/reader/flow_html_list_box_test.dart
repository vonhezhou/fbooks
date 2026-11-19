import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';

FlowHtmlContent full(String source) => parseFlowHtml(
  source,
  preserveBlockStyles: true,
  listMarkerMode: FlowListMarkerMode.decoration,
);
Iterable<FlowBlock> leaves(List<FlowBlock> blocks) sync* {
  for (final block in blocks) {
    if (block.kind == FlowBlockKind.group) {
      yield* leaves(block.children);
    } else {
      yield block;
    }
  }
}

void main() {
  test(
    'full projection retains nested default list boxes and unordered levels',
    () {
      final result = full(
        '<ul><li>A<ul><li id="b">B<ul><li>C</li></ul></li></ul></li></ul>',
      );
      final outer = result.blocks.single;
      final middle = outer.children[1];
      final inner = middle.children[1];
      for (final box in [outer, middle, inner]) {
        expect(box.isListContainer, isTrue);
        expect(box.padding!.leftToRight.left.value, 40);
        expect(box.padding!.rightToLeft.right.value, 40);
      }
      expect(outer.margin!.leftToRight.top.value, 1);
      expect(outer.margin!.leftToRight.bottom.value, 1);
      expect(middle.margin!.leftToRight.top.value, 0);
      expect(inner.margin!.leftToRight.bottom.value, 0);
      expect(leaves(result.blocks).map((b) => b.marker), ['•', '◦', '▪']);
      expect(
        leaves(result.blocks).every((b) => b.markerOutside == true),
        isTrue,
      );
      expect(result.anchors['b'], [1]);
      expect(FlowTextIndex.normalize(result.text), 'ABC');
    },
  );

  test('only full decorative projection enables default boxes', () {
    const source = '<ol><li>Alpha</li></ol>';
    for (final preserve in [false, true]) {
      for (final mode in FlowListMarkerMode.values) {
        final result = parseFlowHtml(
          source,
          preserveBlockStyles: preserve,
          listMarkerMode: mode,
        );
        final enabled = preserve && mode == FlowListMarkerMode.decoration;
        expect(result.blocks.single.isListContainer, enabled);
        expect(
          result.blocks.single.kind,
          enabled ? FlowBlockKind.group : FlowBlockKind.listItem,
        );
        expect(
          leaves(result.blocks).single.markerOutside,
          enabled ? true : null,
        );
      }
    }
  });

  test(
    'partial author edges preserve defaults and explicit RTL physical layout',
    () {
      final box = full(
        '<ol dir="rtl" style="padding-top:5px;padding-inline-end:6px;margin-top:3px"><li>A</li></ol>',
      ).blocks.single;
      expect(box.padding!.leftToRight.top.value, 5);
      expect(box.padding!.leftToRight.left.value, 6);
      expect(box.padding!.leftToRight.right.value, 40);
      expect(box.padding!.rightToLeft.right.value, 40);
      expect(box.margin!.leftToRight.top.value, 3);
      expect(box.margin!.leftToRight.bottom.value, 1);
    },
  );

  test(
    'author zero shorthand clears UA spacing while retaining list semantics',
    () {
      final box = full(
        '<style>* {margin:0;padding:0}</style><ol><li>A</li></ol>',
      ).blocks.single;
      expect(box.isListContainer, isTrue);
      expect(box.margin!.leftToRight.top.value, 0);
      expect(box.margin!.leftToRight.bottom.value, 0);
      expect(box.padding!.leftToRight.left.value, 0);
      expect(box.padding!.rightToLeft.right.value, 0);
    },
  );

  test(
    'inside inherits into nested lists while explicit initial restores outside',
    () {
      final result = full(
        '<ol style="list-style-position:inside"><li>A<ul><li>B<ol style="list-style-position:initial"><li>C</li></ol></li></ul></li></ol>',
      );
      expect(leaves(result.blocks).map((b) => b.markerOutside), [
        false,
        false,
        true,
      ]);
    },
  );

  test(
    'presentational type hints remain between UA defaults and author rules',
    () {
      final result = full(
        '<ol type="A"><li>A</li><li type="i">B</li><li type="i" style="list-style-type:decimal">C</li></ol>',
      );
      expect(leaves(result.blocks).map((b) => b.marker), ['A.', 'ii.', '3.']);
    },
  );

  test('empty list boxes keep canonical anchors and previous semantic ranges', () {
    const source =
        '<p id="a">Alpha</p><ul></ul><ol style="margin:0;padding:0"></ol><p id="b">Beta</p>';
    final result = full(source);
    final previous = parseFlowHtml(
      source,
      listMarkerMode: FlowListMarkerMode.decoration,
    );
    expect(result.blocks.where((b) => b.isListContainer), hasLength(2));
    expect(result.blocks[1].children, isEmpty);
    expect(result.anchors, previous.anchors);
    FlowTextIndex index(FlowHtmlContent content) => FlowTextIndex(
      FlowChapter(
        index: 0,
        title: '',
        text: content.text,
        blocks: content.blocks,
      ),
    );
    expect(index(result).revision, index(previous).revision);
    expect(index(result).textFor(index(previous).range(5, 9)), 'Beta');
  });

  test('definition-list ancestry removes block margins without changing bullet nesting', () {
    final box = full('<dl><dd><ul><li>A</li></ul></dd></dl>').blocks.single;
    expect(box.margin!.leftToRight.top.value, 0);
    expect(box.children.single.marker, '•');
  });
}
