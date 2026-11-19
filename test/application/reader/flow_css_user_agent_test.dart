import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_margin.dart';
import 'package:fbooks/application/reader/flow_css_padding.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;
import 'package:flutter_test/flutter_test.dart';

Map<String, String> listDefaults(dom.Element element) =>
    element.localName == 'ol'
    ? {'padding-inline-start': '40px', 'margin-block': '1em'}
    : const {};

void main() {
  test('normal UA declarations supply only missing allowed properties', () {
    final doc = html.parse('<ol><li>Body</li></ol>');
    final list = doc.querySelector('ol')!;
    final padding = resolveFlowCssPadding(
      doc,
      userAgentDeclarations: listDefaults,
    );
    expect(padding[list]!.leftToRight.left.value, 40);
    expect(padding[list]!.rightToLeft.right.value, 40);
    expect(padding[list]!.leftToRight.right.value, 0);
    expect(padding.containsKey(doc.querySelector('li')), isFalse);
    final values = resolveFlowCss(
      doc,
      properties: {'color'},
      userAgentDeclarations: (_) => {'color': 'red', 'padding': '40px'},
    );
    expect(
      values.values.every((v) => v.length == 1 && v['color'] == 'red'),
      isTrue,
    );
    expect(resolveFlowCssPadding(doc), isEmpty);
  });

  test('universal author shorthand resets all seeded logical edges', () {
    final doc = html.parse(
      '<style>* {padding:0;margin:0}</style><ol dir="rtl"></ol>',
    );
    final list = doc.querySelector('ol')!;
    final padding = resolveFlowCssPadding(
      doc,
      userAgentDeclarations: listDefaults,
    )[list]!;
    final margin = resolveFlowCssMargin(
      doc,
      userAgentDeclarations: listDefaults,
    )[list]!;
    expect(padding.leftToRight.left.value, 0);
    expect(padding.leftToRight.right.value, 0);
    expect(padding.rightToLeft.right.value, 0);
    expect(margin.leftToRight.top.value, 0);
    expect(margin.leftToRight.bottom.value, 0);
  });

  test(
    'partial author rules preserve other UA edges in both root directions',
    () {
      final doc = html.parse(
        '<ol style="padding-top:5px;margin-top:3px"></ol>',
      );
      final list = doc.querySelector('ol')!;
      final padding = resolveFlowCssPadding(
        doc,
        userAgentDeclarations: listDefaults,
      )[list]!;
      final margin = resolveFlowCssMargin(
        doc,
        userAgentDeclarations: listDefaults,
      )[list]!;
      expect(padding.leftToRight.left.value, 40);
      expect(padding.rightToLeft.right.value, 40);
      expect(padding.leftToRight.top.value, 5);
      expect(margin.leftToRight.top.value, 3);
      expect(
        margin.leftToRight.bottom.resolve(
          fontSize: 20,
          rootFontSize: 20,
          containingWidth: 300,
        ),
        20,
      );
    },
  );

  test(
    'explicit initial and unset reset UA defaults to property initial values',
    () {
      final doc = html.parse(
        '<ol style="padding-inline-start:initial;margin-block:unset"></ol>',
      );
      final list = doc.querySelector('ol')!;
      expect(
        resolveFlowCssPadding(
          doc,
          userAgentDeclarations: listDefaults,
        )[list]!.leftToRight.left.value,
        0,
      );
      final margin = resolveFlowCssMargin(
        doc,
        userAgentDeclarations: listDefaults,
      )[list]!;
      expect(margin.leftToRight.top.value, 0);
      expect(margin.leftToRight.bottom.value, 0);
    },
  );

  test('logical inherit resolves the parent edge after its direction and author cascade', () {
    final doc = html.parse(
      '<ol dir="rtl" style="padding-inline-start:22px"><li><ol id="child" dir="ltr" style="padding-inline-start:inherit"></ol></li></ol>',
    );
    final child = doc.querySelector('#child')!;
    // 继承来源是直接父元素，显式让 li 继承 ol 的逻辑边后再传给反向子列表。
    doc.querySelector('li')!.attributes['style'] =
        'padding-inline-start:inherit';
    final padding = resolveFlowCssPadding(
      doc,
      userAgentDeclarations: listDefaults,
    )[child]!;
    expect(padding.leftToRight.left.value, 22);
    expect(padding.rightToLeft.left.value, 22);
    expect(padding.leftToRight.right.value, 0);
  });

  test(
    'invalid author shorthand and negative padding never erase valid defaults',
    () {
      final doc = html.parse(
        '<ol style="padding:bad;padding-inline-start:-5px;margin:bad"></ol>',
      );
      final list = doc.querySelector('ol')!;
      expect(
        resolveFlowCssPadding(
          doc,
          userAgentDeclarations: listDefaults,
        )[list]!.leftToRight.left.value,
        40,
      );
      expect(
        resolveFlowCssMargin(
          doc,
          userAgentDeclarations: listDefaults,
        )[list]!.leftToRight.bottom.value,
        1,
      );
    },
  );

  test('author importance and source order retain priority within the author origin', () {
    final doc = html.parse(
      '<style>ol {padding-left:2px!important} ol {padding-left:4px!important}</style><ol style="padding-left:3px"></ol>',
    );
    final list = doc.querySelector('ol')!;
    expect(
      resolveFlowCssPadding(
        doc,
        userAgentDeclarations: listDefaults,
      )[list]!.leftToRight.left.value,
      4,
    );
  });

  test(
    'winning declaration preserves its logical source after canonical mapping',
    () {
      final doc = html.parse('<ol style="padding-left:4px"></ol>');
      final list = doc.querySelector('ol')!;
      final values = resolveFlowCssDeclarations(
        doc,
        properties: {'padding-left'},
        userAgentDeclarations: (_) => {'padding-inline-start': '40px'},
        canonicalProperty: (_, name) =>
            name == 'padding-inline-start' ? 'padding-left' : name,
      );
      expect(values[list]!['padding-left']!.property, 'padding-left');
      expect(values[list]!['padding-left']!.value, '4px');
    },
  );
}
