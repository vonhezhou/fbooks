import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/data/reader/epub_style_resolver.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  test('link support queries gate resources independently of private visited state', () async {
    final document = html.parse('''<style>
      @supports selector(:link) and selector(:visited) and selector(:any-link) {
        a:link{font-weight:700;background-image:url(real.png)}
      }
      @supports not selector(:link){a{background-image:url(blocked.png)}}
      @supports selector(:visited()) {a{background-image:url(function.png)}}
      a:visited{font-weight:900;background-image:url(ordinary.png)}
      a:not(:visited){font-style:italic}
    </style><a href="#target">Link</a>''');
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        reads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/real.png', 'OPS/ordinary.png']);
    expect(
      resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      )[document.querySelector('a')],
      {'font-weight': '700', 'font-style': 'italic'},
    );
    expect(document.body!.text, 'Link');
    expect(document.querySelector('a')!.attributes['href'], '#target');
  });
}
