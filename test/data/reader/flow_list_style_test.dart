import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  test(
    'nested media markers preserve canonical text, anchors and old mode',
    () {
      const source = '''<style media="print, screen">
      @counter-style Named {system:cyclic;symbols:"old";suffix:"!";}
      @media screen {@media all {@counter-style Named {system:cyclic;symbols:"new";suffix:")";} ol{list-style:Named inside}}}
      @media print {@counter-style Named {symbols:"bad";} ol{list-style:decimal}}
    </style><ol start="4"><li id="a">Alpha</li><li id="b">Beta</li></ol>''';
      final full = parseFlowHtml(
        source,
        listMarkerMode: FlowListMarkerMode.decoration,
        preserveBlockStyles: true,
      );
      final lightweight = parseFlowHtml(
        source,
        listMarkerMode: FlowListMarkerMode.decoration,
      );
      expect(full.blocks.single.children.map((b) => b.marker), [
        'new)',
        'new)',
      ]);
      expect(lightweight.blocks.map((b) => b.marker), ['new)', 'new)']);
      expect(
        full.blocks.single.children.every((b) => b.markerOutside == false),
        isTrue,
      );
      expect(FlowTextIndex.normalize(full.text), 'AlphaBeta');
      expect(full.anchors, lightweight.anchors);
      final old = parseFlowHtml(source);
      expect(old.blocks.map((b) => b.marker), ['4.', '5.']);
    },
  );
  test('escaped rule names and inline shorthand references share decoded identities', () {
    const source = r'''<style>
      @counter-style \4e amed {system:cyclic;symbols:"x";suffix:")";}
      @counter-style A\20 B {system:extends \4e amed;prefix:"[";suffix:"]";}
      @counter-style \31 23 {system:cyclic;symbols:"digit name";suffix:"";}
    </style><ol style="list-style:\4e amed inside"><li>A</li><li style="list-style:A\20 B outside">B</li>
      <li style="list-style-type:\31 23">C</li><li style="list-style-type:\69 nitial">D</li></ol>''';
    final parsed = parseFlowHtml(
      source,
      listMarkerMode: FlowListMarkerMode.decoration,
    );
    expect(parsed.blocks.map((block) => block.marker), [
      'x)',
      '[x]',
      'digit name',
      '•',
    ]);
    expect(FlowTextIndex.normalize(parsed.text), 'ABCD');
  });
  test('custom text rules resolve signed counters, exact suffixes and old canonical positions', () {
    const source = '''<style>
      @counter-style Binary {system:numeric;symbols:"0" "1";prefix:"[";suffix:"]";}
      @counter-style binary {system:cyclic;symbols:"other";}
    </style><ol start="7" style="list-style:Binary inside"><li id="first">A</li><li value="-2">B</li></ol>''';
    final result = parseFlowHtml(
      source,
      listMarkerMode: FlowListMarkerMode.decoration,
    );
    expect(result.blocks.map((block) => block.marker), ['[111]', '[-10]']);
    expect(result.blocks.map((block) => block.markerSeparator), ['', '']);
    expect(result.text, 'A\nB');
    expect(result.anchors['first'], [0]);
    final old = parseFlowHtml(source);
    expect(old.blocks.map((block) => block.marker), ['7.', '-2.']);
    expect(old.blocks.every((block) => block.markerSeparator == ' '), isTrue);
  });
  FlowHtmlContent parse(String source) =>
      parseFlowHtml(source, listMarkerMode: FlowListMarkerMode.decoration);
  test('counter type hints, reversed steps and item overrides preserve anchors and old text mode', () {
    const source =
        '<ol type="A" start="28" reversed><li id="one">First</li><li value="4" type="i">Second</li><li>Third</li></ol>';
    final parsed = parse(source);
    expect(parsed.blocks.map((b) => b.marker), ['AB.', 'iv.', 'C.']);
    expect(parsed.anchors, {
      'one': [0],
    });
    expect(FlowTextIndex.normalize(parsed.text), html.parse(source).body!.text);
    final old = parseFlowHtml(source);
    expect(old.blocks.map((b) => b.marker), ['28.', '4.', '3.']);
    expect(FlowTextIndex.normalize(old.text), '28.First4.Second3.Third');
  });
  test('CSS list styles cascade above hints, reset at nested list defaults and support explicit inheritance', () {
    const source = '''<style>
      ol {list-style-type:upper-roman!important}
      li.reset {list-style-type:initial}
    </style><ol type="a" style="list-style-type:lower-alpha"><li>One
      <ul type="CIRCLE"><li>Nested</li><li style="list-style-type:inherit">Inherited</li></ul>
      <ol style="list-style-type:inherit!important"><li>Ordered nested</li></ol>
    </li><li class="reset">Reset</li></ol>''';
    final result = parse(source);
    expect(result.blocks.map((b) => b.marker), ['I.', '◦', '◦', 'I.', '•']);
  });
  test('shorthand resolves type, image and position without replacing a prior valid declaration with invalid syntax', () {
    const source = '''<ol style="list-style:upper-alpha inside;list-style:upper-alpha lower-roman">
      <li>A</li><li style="list-style:none">B</li><li style="list-style:initial">C</li>
      <li style="list-style:inherit">D</li><li style="list-style-type:upper-roman;list-style-type:url(bad)">E</li>
    </ol>''';
    expect(parse(source).blocks.map((b) => b.marker), [
      'A.',
      null,
      '•',
      'D.',
      'V.',
    ]);
  });
  test('valid undefined names override earlier styles and hints with decimal fallback', () {
    const source = '''<style>ol{list-style:upper-roman} @counter-style Named{system:cyclic;symbols:"x";}</style>
      <ol type="A" start="7"><li style="list-style-type:Missing">A</li><li style="list-style:Another inside">B</li><li>C</li></ol>
      <ol style="list-style:Named"><li style="list-style-type:named">D</li><li>E</li></ol>''';
    final parsed = parseFlowHtml(
      source,
      listMarkerMode: FlowListMarkerMode.decoration,
    );
    expect(parsed.blocks.map((block) => block.marker), [
      '7.',
      '8.',
      'IX.',
      '1.',
      'x. ',
    ]);
    expect(FlowTextIndex.normalize(parsed.text), 'ABCDE');
    expect(parseFlowHtml(source).blocks.map((block) => block.marker), [
      '7.',
      '8.',
      '9.',
      '1.',
      '2.',
    ]);
  });
  test(
    'none with a list image keeps image precedence and empty error fallback',
    () {
      final result = parseFlowHtml(
        '<ul style="list-style:none url(marker.png) inside"><li>Body</li></ul>',
        listMarkerMode: FlowListMarkerMode.decoration,
        resolveImage: (_) => Uint8List.fromList([1, 2, 3]),
      );
      expect(result.blocks.single.marker, isNull);
      expect(result.blocks.single.markerImage!.inside, isTrue);
      expect(result.text, 'Body');
    },
  );
  test('unavailable ranges use decimal without adding markers to canonical offsets', () {
    final result = parse(
      '<ol start="0" style="list-style-type:lower-alpha"><li>A</li><li value="-2">B</li></ol><ol start="4000" type="I"><li>C</li></ol>',
    );
    expect(result.blocks.map((b) => b.marker), ['0.', '-2.', '4000.']);
    expect(FlowTextIndex.normalize(result.text), 'ABC');
  });
  test('invalid list type attributes keep ordered and unordered defaults', () {
    final result = parse(
      '<ul type="A"><li>A</li></ul><ol type="disc"><li>B</li></ol>',
    );
    expect(result.blocks.map((b) => b.marker), ['•', '1.']);
  });
  test('complex numeral styles preserve signed reverse counters and default text mode', () {
    const source =
        '<ol start="102" reversed style="list-style:simp-chinese-informal inside"><li>A</li><li value="-12">B</li><li>C</li></ol>';
    expect(parse(source).blocks.map((b) => b.marker), [
      '一百零二、',
      '负十二、',
      '负十三、',
    ]);
    expect(parse(source).text, 'A\nB\nC');
    expect(parseFlowHtml(source).blocks.map((b) => b.marker), [
      '102.',
      '-12.',
      '-13.',
    ]);
  });

  test('international styles survive cascade, inheritance and numeric overrides while old text remains unchanged', () {
    const source = '''<style>
      ol {list-style:LOWER-GREEK inside!important}
      li.east {list-style-type:cjk-decimal!important}
    </style><ol start="24" reversed type="A"><li id="one">One</li>
    <li class="east" value="102">Two</li>
    <li style="list-style-type:inherit">Three</li></ol>
    <ul style="list-style:hiragana-iroha"><li>Four</li></ul>''';
    final result = parse(source);
    expect(result.blocks.map((b) => b.marker), ['ω.', '一〇二、', 'δε.', 'い、']);
    expect(result.anchors['one'], [0]);
    expect(FlowTextIndex.normalize(result.text), 'OneTwoThreeFour');
    final old = parseFlowHtml(source);
    expect(old.blocks.map((b) => b.marker), ['24.', '102.', '101.', '•']);
  });

  test('unordered numeric styling ignores ordered-only HTML attributes', () {
    final result = parse(
      '<ul start="9" reversed style="list-style-type:decimal"><li value="8">A</li><li>B</li></ul>',
    );
    expect(result.blocks.map((b) => b.marker), ['1.', '2.']);
  });

  test('image and position keywords are case insensitive and invalid values retain prior declarations', () {
    final result = parseFlowHtml(
      '<ol style="list-style-image:url(marker.png);list-style-position:INSIDE"><li style="list-style-image:INHERIT;list-style-position:INHERIT;list-style-position:invalid">A</li></ol>',
      listMarkerMode: FlowListMarkerMode.decoration,
      resolveImage: (_) => Uint8List.fromList([1, 2, 3]),
    );
    expect(result.blocks.single.markerImage!.inside, isTrue);
    expect(result.blocks.single.marker, '1.');
  });
}
