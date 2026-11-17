import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  test('vertical declarations follow applied selectors, aliases and CSS cascade', () {
    for (final source in [
      '<html style="writing-mode:vertical-rl"><body><p>Text</p></body></html>',
      '<style>.body {writing-mode:vertical-lr}</style><p class="body">Text</p>',
      '<p style="-epub-writing-mode:vertical-rl">Text</p>',
      '<p style="-webkit-writing-mode:vertical-rl">Text</p>',
      '<p style="-ms-writing-mode:tb-rl">Text</p>',
      '<style>p {writing-mode:horizontal-tb !important}</style><p style="writing-mode:vertical-rl !important">Text</p>',
      '<div style="writing-mode:vertical-rl"><span style="writing-mode:inherit">Text</span></div>',
      '<div style="writing-mode:vertical-rl"><img src="local.png"></div>',
    ]) {
      expect(flowHtmlLayoutFeatures(html.parse(source)), {
        FlowLayoutFeature.verticalWriting,
      }, reason: source);
      expect(parseFlowHtml(source).layoutFeatures, {
        FlowLayoutFeature.verticalWriting,
      });
    }
  });

  test('unused, horizontal, overridden and graphic-internal declarations keep normal text free of notices', () {
    for (final source in [
      '<style>.absent {writing-mode:vertical-rl}</style><p>Text</p>',
      '<!-- writing-mode:vertical-rl --><p>Text writing-mode:vertical-rl</p>',
      '<p style="writing-mode:horizontal-tb">Text</p>',
      '<div style="writing-mode:vertical-rl"><p style="writing-mode:horizontal-tb">Text</p></div>',
      '<div style="writing-mode:vertical-rl"><p style="writing-mode:initial">Text</p></div>',
      '<style>p {writing-mode:vertical-rl}p {writing-mode:horizontal-tb}</style><p>Text</p>',
      '<style>p {writing-mode:horizontal-tb !important}</style><p style="writing-mode:vertical-rl">Text</p>',
      '<svg><text style="writing-mode:vertical-rl">Graphic</text></svg><p>Text</p>',
      '<style media="print">p {writing-mode:vertical-rl}</style><p>Text</p>',
      '<html style="writing-mode:vertical-rl"><head><title>Title</title></head><body></body></html>',
    ]) {
      expect(
        flowHtmlLayoutFeatures(html.parse(source)),
        isEmpty,
        reason: source,
      );
    }
  });
}
