import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_counter_registry.dart';
import 'package:fbooks/application/reader/flow_counter_symbols.dart';
import 'package:fbooks/data/reader/epub_style_resolver.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  test(
    'missing descriptor winners never revive previous text or padding',
    () async {
      final document = html.parse('''<style>@counter-style N {
      system:numeric;symbols:"0" "1";
      prefix:"old";prefix:url(p.png);suffix:"old";suffix:url(s.png);
      negative:"old";negative:url(n.png);pad:4 "Z";pad:0 url(d.png);
    }</style>''');
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return null;
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/p.png', 'OPS/s.png', 'OPS/n.png', 'OPS/d.png']);
      final registry = FlowCounterRegistry(
        document.querySelectorAll('style').map((s) => s.text),
      );
      expect(registry.marker(-1, 'N'), '-1. ');
      final symbols = registry.symbolMarker(-1, 'N').symbols;
      expect(
        symbols.whereType<FlowCounterImageSymbol>().map((s) => s.reference),
        List.filled(3, 'data:,'),
      );
      expect(symbols.whereType<FlowCounterTextSymbol>().map((s) => s.text), [
        '1',
      ]);
    },
  );

  test(
    'inherited descriptors retain each declaring stylesheet origin',
    () async {
      final document = html.parse(
        '<link rel="stylesheet" href="styles/main.css">',
      );
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (path) async => path.endsWith('main.css')
            ? '@import "base/base.css"; @counter-style Child {system:extends Base;suffix:url(child.png);negative:"";}'
            : '@counter-style Base {system:numeric;symbols:"0" "1";prefix:url(p.png);suffix:url(s.png);negative:url(n.png);pad:3 url(d.png);}',
        readResource: (path) async {
          reads.add(path);
          return (
            bytes: Uint8List.fromList([reads.length]),
            mimeType: 'image/png',
          );
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, [
        'OPS/styles/base/p.png',
        'OPS/styles/base/s.png',
        'OPS/styles/base/n.png',
        'OPS/styles/base/d.png',
        'OPS/styles/child.png',
      ]);
      final registry = FlowCounterRegistry(
        document.querySelectorAll('style').map((s) => s.text),
      );
      expect(
        registry
            .symbolMarker(-1, 'Child')
            .symbols
            .whereType<FlowCounterImageSymbol>()
            .map((s) => s.reference),
        [
          'data:image/png;base64,AQ==',
          'data:image/png;base64,BA==',
          'data:image/png;base64,BA==',
          'data:image/png;base64,BQ==',
        ],
      );
    },
  );

  test(
    'imported winning symbols load relative to their own stylesheet',
    () async {
      final document = html.parse(
        '<link rel="stylesheet" href="styles/main.css"><p>Body</p>',
      );
      final reads = <String>[];
      final cssReads = <String>[];
      await EpubStyleResolver(
        readCss: (path) async {
          cssReads.add(path);
          return path.endsWith('main.css')
              ? '''@import "base.css";
          @supports (font-weight:bold) {@counter-style N {
            system:numeric;symbols:url(old.png) "A";
            symbols:URL("pics/a.png") "B";symbols:linear-gradient(red,blue);
            additive-symbols:1 url(unused.png);prefix:url(prefix.png);
          }}
          @supports (display:grid) {@counter-style Hidden {symbols:url(hidden.png)}}
          @media print {@counter-style Print {symbols:url(print.png)}}'''
              : '@counter-style Base {symbols:"base";}';
        },
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1, 2]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(cssReads, ['OPS/styles/main.css', 'OPS/styles/base.css']);
      expect(reads, ['OPS/styles/pics/a.png', 'OPS/styles/prefix.png']);
      final registry = FlowCounterRegistry(
        document.querySelectorAll('style').map((style) => style.text),
      );
      final images = registry
          .symbolMarker(2, 'N')
          .symbols
          .whereType<FlowCounterImageSymbol>();
      expect(images.map((image) => image.reference), [
        'data:image/png;base64,AQI=',
        'data:image/png;base64,AQI=',
      ]);
      expect(registry.marker(1, 'N'), 'B. ');
      expect(registry.marker(2, 'N'), '2. ');
      expect(document.body!.text, 'Body');
    },
  );

  test('missing resources keep the winning identity instead of reviving old symbols', () async {
    for (final reference in [
      'missing.png',
      'wrong.bin',
      'throw.png',
      'https://remote.test/a.png',
      '../../escape.png',
    ]) {
      final document = html.parse('''<style>@counter-style N {
        system:cyclic;symbols:"old";symbols:url("$reference");suffix:")";
      }</style><p>Text</p>''');
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          if (path.endsWith('throw.png')) throw StateError('unavailable');
          return path.endsWith('wrong.bin')
              ? (bytes: Uint8List.fromList([1]), mimeType: 'font/ttf')
              : null;
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, reference.contains('/') ? isEmpty : ['OPS/$reference']);
      final registry = FlowCounterRegistry(
        document.querySelectorAll('style').map((style) => style.text),
      );
      expect(registry.marker(1, 'N'), '1)');
      expect(
        registry
            .symbolMarker(1, 'N')
            .symbols
            .whereType<FlowCounterImageSymbol>()
            .single
            .reference,
        'data:,',
      );
      expect(document.body!.text, 'Text');
    }
  });

  test('invalid rules cannot become valid after resource cleanup removes a descriptor', () async {
    final document = html.parse('''<style>
      @counter-style N {symbols:"kept";suffix:"!";}
      @counter-style N {system:numeric;symbols:url(one.png);}
      @counter-style Bad {system:extends N;symbols:url(own.png);}
      @counter-style decimal {symbols:url(reserved.png);}
      @counter-style Text {symbols:"text";prefix:"P";prefix:linear-gradient(url(prefix.png),red);}
    </style><p>Body</p>''');
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        reads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, isEmpty);
    final registry = FlowCounterRegistry(
      document.querySelectorAll('style').map((style) => style.text),
    );
    expect(registry.marker(1, 'N'), 'kept!');
    expect(registry.marker(1, 'Text'), 'Ptext. ');
    expect(registry.contains('Bad'), isFalse);
    expect(document.body!.text, 'Body');
  });

  test(
    'superseded, unused and unsupported image descriptors never read resources',
    () async {
      final document = html.parse('''<style>@counter-style N {
      system:numeric;symbols:url(old.png) "A";symbols:url(active.png) "B";
      symbols:url(important.png) !important;symbols:linear-gradient(red,blue);
      additive-symbols:1 url(unused.png);pad:4 url(pad.png);prefix:url(prefix.png);suffix:"S";
    }</style><p>Body</p>''');
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1, 2]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/active.png', 'OPS/pad.png', 'OPS/prefix.png']);
      final registry = FlowCounterRegistry(
        document.querySelectorAll('style').map((style) => style.text),
      );
      expect(registry.marker(1, 'N'), '1S');
      expect(registry.marker(2, 'N'), '2S');
      expect(
        registry
            .symbolMarker(2, 'N')
            .symbols
            .whereType<FlowCounterImageSymbol>()
            .map((image) => image.reference),
        List.filled(4, 'data:image/png;base64,AQI='),
      );
      expect(document.body!.text, 'Body');
    },
  );
}
