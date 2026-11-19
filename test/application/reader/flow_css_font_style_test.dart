import 'package:fbooks/application/reader/flow_css_font_style.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:html/parser.dart' as html;
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final tag in ['i', 'em', 'cite', 'dfn', 'var', 'address']) {
    test('UA $tag italic yields to author normal', () {
      final doc = html.parse(
        '<$tag id="a">Italic</$tag><$tag id="b" style="font-style:normal">Normal</$tag>',
      );
      final styles = resolveFlowCssFontStyles(doc);
      expect(styles[doc.querySelector('#a')], FlowFontStyle.italic);
      expect(styles[doc.querySelector('#b')], FlowFontStyle.normal);
    });
  }

  test('inherit and unset retain italic while initial restores normal', () {
    final doc = html.parse(
      '<p style="font-style:italic"><span id="inherit" style="font-style:inherit">A</span><span id="unset" style="font-style:unset">B</span><span id="initial" style="font-style:initial">C</span></p>',
    );
    final styles = resolveFlowCssFontStyles(doc);
    expect(styles[doc.querySelector('#inherit')], FlowFontStyle.italic);
    expect(styles[doc.querySelector('#unset')], FlowFontStyle.italic);
    expect(styles[doc.querySelector('#initial')], FlowFontStyle.normal);
  });

  test('universal author rule overrides UA and important source order is preserved', () {
    final doc = html.parse(
      '<style>* {font-style:normal} p{font-style:italic!important} p{font-style:oblique!important}</style><em>A</em><p style="font-style:normal">B</p>',
    );
    final styles = resolveFlowCssFontStyles(doc);
    expect(styles[doc.querySelector('em')], FlowFontStyle.normal);
    expect(styles[doc.querySelector('p')], FlowFontStyle.italic);
  });

  for (final value in [
    '0',
    '0.5',
    'bogus',
    'italic normal',
    'oblique 10deg',
    'url(font)',
  ]) {
    test('unsupported style retains previous declaration: $value', () {
      final doc = html.parse(
        '<p style="font-style:italic;font-style:$value">A</p>',
      );
      expect(
        resolveFlowCssFontStyles(doc)[doc.querySelector('p')],
        FlowFontStyle.italic,
      );
    });
  }

  test('case and escaped keyword preserve style inheritance', () {
    final doc = html.parse(
      r'<p style="font-style:ITALIC"><span style="font-style:\6e ormal">A</span></p>',
    );
    final styles = resolveFlowCssFontStyles(doc);
    expect(styles[doc.querySelector('p')], FlowFontStyle.italic);
    expect(styles[doc.querySelector('span')], FlowFontStyle.normal);
  });
}
