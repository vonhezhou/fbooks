import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  test('双栏逐行对照依赖原版，单行、隐藏、未命中和普通卡片留在标准阅读', () {
    const pairs =
        '<span lang="zh">甲</span><span lang="en">A</span>'
        '<span lang="zh">乙</span><span lang="en">B</span>';
    const terms = '<dt>甲</dt><dd>A</dd><dt>乙</dt><dd>B</dd>';
    const grid = 'display:grid;grid-template-columns:1fr 1fr';
    for (final entry in {
      '<div style="$grid">$pairs</div>': true,
      '<dl style="display:grid;grid-template-columns:auto 1fr">$terms</dl>':
          true,
      '<dl style="display:grid;grid-template-columns:repeat(2, 1fr)">$terms</dl>':
          true,
      '<dl style="$grid"><dt>甲</dt><dd>A</dd></dl>': false,
      '<div style="$grid"><p>甲</p><p>A</p><p>乙</p><p>B</p></div>': false,
      '<dl style="$grid"><dt>甲</dt><dd>A</dd><dt>乙</dt><dd><b hidden>B</b></dd></dl>':
          false,
      '<div style="$grid;grid-auto-flow:column">$pairs</div>': false,
      '<div style="$grid;display:flex">$pairs</div>': false,
      '<div style="$grid;grid-template-columns:1fr 1fr 1fr">$pairs</div>':
          false,
      '<div hidden><div style="$grid">$pairs</div></div>': false,
      '<style>.other{$grid}</style><dl>$terms</dl>': false,
    }.entries) {
      expect(
        parseFlowHtml(entry.key, inlineImages: true).requiresSpatialLayout,
        entry.value,
        reason: entry.key,
      );
    }
  });

  test('只有在同一底图上实际生效的坐标文字才需要原版', () {
    const css =
        '<style>.map{position:relative}.pin{position:absolute;'
        'left:25%;bottom:0}.hidden{display:none}</style>';
    const image = '<img src="map.png">';
    const pin = '<span class="pin"><b>港口</b></span>';
    final cases = {
      '<div class="map">$image$pin</div>': true,
      '<div class="map"><a>$image</a><p>$pin</p></div>': true,
      '<div class="map"><img src="https://example.org/a.png">$pin</div>': false,
      '<div class="map">$image<span>图注</span></div>': false,
      '<div class="map">$image<span class="pin"> </span></div>': false,
      '<div class="map">$image<div class="hidden">$pin</div></div>': false,
      '<div class="map">$image</div><div class="map">$pin</div>': false,
      '<div class="map">$image<span class="pin" style="position:static">港口</span></div>':
          false,
      '<div class="map">$image<span class="pin" style="left:auto">港口</span></div>':
          false,
      '<div class="map"><svg><text class="pin">港口</text></svg></div>': false,
    };
    for (final entry in cases.entries) {
      final source = css + entry.key;
      expect(
        flowHtmlLayout(html.parse(source)).spatial,
        entry.value,
        reason: source,
      );
      expect(
        parseFlowHtml(source, inlineImages: true).requiresSpatialLayout,
        entry.value,
        reason: source,
      );
    }
  });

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
