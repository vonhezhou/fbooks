import 'dart:convert';
import 'dart:typed_data';

import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/data/reader/local_svg_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;

import '../../support/svg_fixture.dart';

void main() {
  LocalSvgImage svg(String source) =>
      LocalSvgImage(Uint8List.fromList(utf8.encode(source)));

  test('local SVG preserves geometry, text, definitions and a deterministic viewport', () {
    final prepared = svg(svgFixture).prepare();
    final output = utf8.decode(prepared.bytes);
    expect(prepared.width, 480);
    expect(prepared.height, 240);
    expect(output, contains('linearGradient'));
    expect(output, contains('url(#clip)'));
    expect(output, contains('SVG 123'));
    expect(output, contains('width="480.0"'));
    final sized = svg(
      '<svg viewBox="0 0 120 60" width="240px"><path d="M0 0"/></svg>',
    ).prepare();
    expect((sized.width, sized.height), (240.0, 120.0));
  });

  test('SVG absolute lengths use CSS pixels and keep viewport limits', () {
    final sized = svg('<svg width="2.54cm" height=".5in"/>').prepare();
    expect(sized.width, closeTo(96, 1e-8));
    expect(sized.height, 48);
    final scaled = svg(
      '<svg width="7.2e1pt" height="100%" viewBox="0 0 40 10"/>',
    ).prepare();
    expect((scaled.width, scaled.height), (96.0, 24.0));
    expect(() => svg('<svg width="2000in"/>').prepare(), throwsFormatException);
  });

  test('SVG scripts and event attributes are removed without retaining executable content', () {
    final prepared = svg(
      '<!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN" "http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd"><svg onload="run()"><script>secret()</script><a href="https://example.org"><rect onclick="run()" width="20" height="10"/></a></svg>',
    ).prepare();
    final text = utf8.decode(prepared.bytes);
    expect(text, isNot(contains('script')));
    expect(text, isNot(contains('onload')));
    expect(text, isNot(contains('onclick')));
    expect(text, isNot(contains('href=')));
    expect(text, isNot(contains('DOCTYPE')));
    expect(text, contains('rect'));
  });

  test('packaged raster images are embedded and remote references fail without a resolver call', () {
    final bytes = image.encodePng(image.Image(width: 12, height: 6));
    final source = svg(
      '<svg viewBox="0 0 12 6"><image href="../image.png" width="12" height="6"/></svg>',
    );
    expect(source.rasterReferences, ['../image.png']);
    final prepared = source.prepare(
      resolveRaster: (reference) => reference == '../image.png' ? bytes : null,
    );
    expect(
      utf8.decode(prepared.bytes),
      contains('data:image/png;base64,${base64Encode(bytes)}'),
    );
    var calls = 0;
    expect(
      () =>
          svg('<svg><image href="https://example.org/private.png"/></svg>')
              .prepare(
                resolveRaster: (_) {
                  calls++;
                  return bytes;
                },
              ),
      throwsFormatException,
    );
    expect(calls, 0);
    expect(
      () => svg('<svg><image href="missing.png"/></svg>').prepare(),
      throwsFormatException,
    );
  });

  test('external definitions, styles, unsupported effects and invalid structure fail explicitly', () {
    for (final source in [
      '<svg><use href="file:///tmp/secret.svg#id"/></svg>',
      '<svg><use href="other.svg#id"/></svg>',
      '<svg><image href="#image"/></svg>',
      '<svg><style>@import "https://example.org/theme.css";</style></svg>',
      '<svg><rect fill="url(https://example.org/theme.svg#paint)"/></svg>',
      '<svg><foreignObject><p>HTML</p></foreignObject></svg>',
      '<svg><svg viewBox="0 0 10 10"/></svg>',
      '<svg><filter id="blur"/></svg>',
      '<html/>',
      '<svg>',
    ]) {
      expect(
        () => svg(source).prepare(),
        throwsFormatException,
        reason: source,
      );
    }
  });

  test('SVG images retain graphic semantics without changing canonical text or link positions', () {
    final source =
        '<p id="before">Before</p>$svgFixture<p id="after">After</p>';
    final content = parseFlowHtml(source);
    final searchable = parseFlowHtml(
      source,
      includeImages: false,
      resolveImage: (_) => throw StateError('No image reads during search'),
    );
    final block = content.blocks.singleWhere(
      (block) => block.imageMediaType == 'image/svg+xml',
    );
    expect(block.imageWidth, 480);
    expect(block.alternativeText, 'Vector diagram');
    expect(content.text, searchable.text);
    expect(content.text, isNot(contains('SVG 123')));
    expect(content.anchors['after'], [6]);
  });

  test('unsupported SVG uses a missing-image block while preserving text and alternative text', () {
    final result = parseFlowHtml(
      '<p>Before</p><svg><title>Unsupported</title><foreignObject/></svg><p>After</p>',
    );
    expect(result.blocks[1].imageBytes, isNull);
    expect(result.blocks[1].alternativeText, 'Unsupported');
    expect(result.text, contains('After'));
  });
}
