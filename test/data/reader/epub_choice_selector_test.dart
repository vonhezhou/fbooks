import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_counter_registry.dart';
import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/data/reader/epub_style_resolver.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  test(
    'choice selector queries gate I O without changing ordinary prefetch',
    () async {
      final document = html.parse('''<style>
      @supports selector(p:is(.entry,#missing):where(p)) {
        p:is(.entry,#missing):where(p){font-weight:700;background-image:url(real.png)}
      }
      @supports selector(p:is(.entry,:future)){p{background-image:url(blocked.png)}}
      @supports not selector(p:is(.entry,:future)){p{font-style:italic}}
      @supports not selector(p:is(p,prefix|p)){p{background-image:url(ns-blocked.png)}}
      p:is(:future){background-image:url(ordinary.png)}
      p:is(.entry,:future(url(hidden.png))){text-decoration-line:underline}
    </style><p class="entry">Text</p>''');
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
          properties: {'font-weight', 'font-style', 'text-decoration-line'},
        )[document.querySelector('p')],
        {
          'font-weight': '700',
          'font-style': 'italic',
          'text-decoration-line': 'underline',
        },
      );
      expect(document.body!.text, 'Text');
    },
  );

  test(
    'choice conditions preserve counter identities through cleanup',
    () async {
      final document = html.parse('''<style>
      @supports selector(li:is(.entry,#missing):where(li)) {
        @counter-style Named{system:cyclic;symbols:"good";suffix:""}
      }
      @supports selector(li:is(.entry,:future)) {
        @counter-style Named{system:cyclic;symbols:"bad";suffix:""}
      }
      li:where(.entry){list-style-type:Named}
    </style><ul><li class="entry">Item</li></ul>''');
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (_) async => null,
      ).resolve(document, 'OPS/body.xhtml');
      final registry = FlowCounterRegistry(
        document.querySelectorAll('style').map((e) => e.text),
      );
      expect(registry.marker(1, 'Named'), 'good');
      expect(
        resolveFlowCss(document, properties: {'list-style-type'})[document
            .querySelector('li')],
        {'list-style-type': 'Named'},
      );
      expect(document.body!.text, 'Item');
    },
  );
}
