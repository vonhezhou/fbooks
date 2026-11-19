import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  FlowTextIndex index(FlowHtmlContent content) => FlowTextIndex(
    FlowChapter(
      index: 0,
      title: '',
      text: content.text,
      blocks: content.blocks,
    ),
  );

  test(
    'nested and empty margin boxes retain canonical text, ranges and anchors',
    () {
      const source = '''<p id="before">Before</p>
      <div style="margin:20px -5px"><p id="alpha">Alpha</p>
      <div style="margin-block:1em -10px"><p id="beta">Beta</p></div></div>
      <div id="empty" style="margin:30px 0 -20px"></div><p id="after">After</p>''';
      final old = parseFlowHtml(source);
      final styled = parseFlowHtml(source, preserveBlockStyles: true);
      expect(styled.blocks, hasLength(4));
      final outer = styled.blocks[1];
      expect(outer.kind, FlowBlockKind.group);
      expect(outer.margin!.leftToRight.top.value, 20);
      expect(outer.margin!.leftToRight.left!.value, -5);
      expect(outer.children.last.margin!.leftToRight.bottom.value, -10);
      expect(styled.blocks[2].children, isEmpty);
      expect(styled.blocks[2].margin!.leftToRight.top.value, 30);
      expect(styled.anchors, old.anchors);
      final previous = index(old);
      final projected = index(styled);
      expect(projected.revision, previous.revision);
      expect(projected.text, previous.text);
      expect(projected.textFor(previous.range(11, 15)), 'Beta');
      expect(old.blocks.every((b) => b.kind != FlowBlockKind.group), isTrue);
    },
  );

  test('logical margins retain root direction, local direction and auto', () {
    final content = parseFlowHtml(
      '''<div style="margin-inline:10% auto">
      <p dir="rtl" style="margin-inline:2em 3em">Reverse</p>
      <p style="margin-inline-start:inherit">Inherited</p></div>''',
      preserveBlockStyles: true,
    );
    final outer = content.blocks.single;
    expect(outer.margin!.leftToRight.right, isNull);
    expect(outer.margin!.rightToLeft.left, isNull);
    expect(
      outer.margin!.leftToRight.left!.resolve(
        fontSize: 20,
        rootFontSize: 20,
        containingWidth: 400,
      ),
      40,
    );
    final reverse = outer.children.first;
    expect(reverse.margin!.leftToRight.left!.value, 3);
    expect(reverse.margin!.rightToLeft.left!.value, 3);
    expect(reverse.children.single.rightToLeft, isTrue);
    expect(
      outer.children.last.margin!.leftToRight.left!.resolve(
        fontSize: 20,
        rootFontSize: 20,
        containingWidth: 400,
      ),
      40,
    );
    expect(
      outer.children.last.margin!.rightToLeft.right!.resolve(
        fontSize: 20,
        rootFontSize: 20,
        containingWidth: 400,
      ),
      40,
    );
  });

  test('margin shares one group with padding, border and background color', () {
    final result = parseFlowHtml(
      '<p style="margin:0;padding:4px;border:2px solid red;background-color:blue">Body</p>',
      preserveBlockStyles: true,
    );
    final box = result.blocks.single;
    expect(box.margin!.leftToRight.top.value, 0);
    expect(box.padding!.leftToRight.top.value, 4);
    expect(box.decoration!.leftToRight.top.width.value, 2);
    expect(box.children.single.kind, FlowBlockKind.paragraph);
  });

  test(
    'unsupported inline and body margins never introduce block boundaries',
    () {
      final result = parseFlowHtml(
        '<body style="margin:99px"><p>A<span style="margin:20px">B</span>C</p></body>',
        preserveBlockStyles: true,
      );
      expect(result.blocks.single.kind, FlowBlockKind.paragraph);
      expect(result.text, 'ABC');
    },
  );

  test('invalid and image-only margins preserve empty default structure', () {
    final result = parseFlowHtml(
      '<div style="margin:-bad"></div><img style="margin:2em" src="missing.png"><p>Body</p>',
      preserveBlockStyles: true,
    );
    expect(result.blocks.map((b) => b.kind), [
      FlowBlockKind.image,
      FlowBlockKind.paragraph,
    ]);
    expect(
      result.text,
      parseFlowHtml('<img src="missing.png"><p>Body</p>').text,
    );
  });

  test('list and table boxes preserve their children and exact old text ranges', () {
    const source =
        '<ol style="margin:5px"><li id="a">One</li><li>Two</li></ol><table style="margin:-2px"><tr><td>Cell</td></tr></table>';
    final old = parseFlowHtml(source);
    final styled = parseFlowHtml(source, preserveBlockStyles: true);
    expect(styled.blocks.first.children.map((b) => b.marker), ['1.', '2.']);
    expect(styled.blocks.last.children.single.kind, FlowBlockKind.table);
    expect(styled.text, old.text);
    expect(styled.anchors, old.anchors);
    expect(index(styled).revision, index(old).revision);
  });
}
