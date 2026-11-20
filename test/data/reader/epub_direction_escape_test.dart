import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_counter_registry.dart';
import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_direction.dart';
import 'package:fbooks/application/reader/flow_css_padding.dart';
import 'package:fbooks/data/reader/epub_style_resolver.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  test(
    'escaped direction gates resources and retains priority and logical edges',
    () async {
      final document = html.parse(r'''<style>
      @supports (direction:\72 tl) {
        p{direction:\72 tl!\69 mportant;direction:ltr;padding-inline-start:1em;background-image:url(real.png)}
        @counter-style Named{system:cyclic;symbols:"good";suffix:""}
      }
      @supports (direction:rtl\20) {p{background-image:url(blocked.png)}}
      @supports not (direction:rtl\20) {p{font-style:italic}}
      p{direction:unknown(url(ordinary.png))}
    </style><p dir="ltr">Text</p>''');
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/real.png', 'OPS/ordinary.png']);
      final element = document.querySelector('p')!;
      expect(
        FlowCssDirection(document).rightToLeft(element, rootRightToLeft: false),
        isTrue,
      );
      final padding = resolveFlowCssPadding(document)[element]!;
      expect(padding.leftToRight.right.value, 1);
      expect(padding.leftToRight.left.value, 0);
      expect(padding.rightToLeft.right.value, 1);
      expect(resolveFlowCss(document, properties: {'font-style'})[element], {
        'font-style': 'italic',
      });
      expect(
        FlowCounterRegistry(
          document.querySelectorAll('style').map((e) => e.text),
        ).marker(1, 'Named'),
        'good',
      );
      expect(document.body!.text, 'Text');
    },
  );
}
