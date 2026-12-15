import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_background.dart';
import 'package:fbooks/application/reader/flow_css_font_family.dart';
import 'package:fbooks/data/reader/epub_style_resolver.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:html/parser.dart' as html;
import 'package:html/dom.dart' as dom;
import 'package:flutter_test/flutter_test.dart';

import '../../support/minimal_font_fixture.dart';

void main() {

  test('unsupported font formats skip I O without reviving an overridden src', () async {
    for (final hint in ['format("woff2")', 'format(woff2)', 'format("unknown")', 'format(svg)', 'format(collection)', 'format("truetype ")', 'format("")', 'format("truetype\u00a0")']) {
      final document = html.parse('<style>@font-face{font-family:Book;src:url(old.ttf);src:url(skipped.ttf) $hint}p{font-family:Book}</style><p>Text</p>');
      final reads = <String>[];
      final fonts = await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: containerFont(), mimeType: 'font/ttf');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, isEmpty, reason: hint);
      expect(fonts, isEmpty);
      expect(document.body!.text, 'Text');
    }
  });

  test('font format filtering keeps unhinted and synonymous SFNT candidates and failure recovery', () async {
    for (final hint in ['', 'format("TRUETYPE")', 'format(OPENTYPE)', r'format("\74 ruetype")']) {
      final document = html.parse('<style>@font-face{font-family:Book;src:url(skipped.ttf) format(woff2),url(partial.ttf) tech(variations,incremental),url(missing.ttf) format(opentype),url(corrupt.ttf) format(truetype),url(good.ttf) $hint}p{font-family:Book}</style><p>Text</p>');
      final reads = <String>[];
      final fonts = await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          if (path.endsWith('missing.ttf')) throw StateError('unavailable');
          if (path.endsWith('corrupt.ttf')) return (bytes: Uint8List.fromList([1]), mimeType: 'font/ttf');
          return (bytes: containerFont(), mimeType: 'font/ttf');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/missing.ttf', 'OPS/corrupt.ttf', 'OPS/good.ttf'], reason: hint);
      expect(fonts, hasLength(1));
      expect(resolveFlowCssFontFamilies(document)[document.querySelector('p')], [fonts.single.family]);
      expect(document.body!.text, 'Text');
    }
  });
  test('font sources ignore nested URLs and preserve valid predecessors and local overrides', () async {
    for (final (value, expected) in [
      ('url(bad.ttf)!garbage', ['OPS/old.ttf']),
      ('url(bad.ttf) junk', ['OPS/old.ttf']),
      ('url(bad.ttf) format(unknown)', ['OPS/old.ttf']),
      ('url(bad.ttf) tech(unknown)', ['OPS/old.ttf']),
      ('unknown(url(bad.ttf)),url(good.ttf)', ['OPS/good.ttf']),
      ('local("Other")', <String>[]),
    ]) {
      final document = html.parse('<style>@font-face{font-family:Book;src:url(old.ttf);src:$value}p{font-family:Book}</style><p>Text</p>');
      final reads = <String>[];
      final fonts = await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: containerFont(), mimeType: 'font/ttf');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, expected, reason: value);
      expect(fonts, hasLength(expected.isEmpty ? 0 : 1));
      expect(document.body!.text, 'Text');
    }
  });

  test('font source failures continue to the next valid top level candidate', () async {
    final document = html.parse('<style>@font-face{font-family:Book;src:unknown(url(hidden.ttf)),url(missing.ttf),url(corrupt.ttf),url(good.ttf) format("truetype")}p{font-family:Book}</style><p>Text</p>');
    final reads = <String>[];
    final fonts = await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        reads.add(path);
        if (path.endsWith('missing.ttf')) throw StateError('unavailable');
        if (path.endsWith('corrupt.ttf')) return (bytes: Uint8List.fromList([1]), mimeType: 'font/ttf');
        return (bytes: containerFont(), mimeType: 'font/ttf');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/missing.ttf', 'OPS/corrupt.ttf', 'OPS/good.ttf']);
    expect(fonts, hasLength(1));
    expect(resolveFlowCssFontFamilies(document)[document.querySelector('p')], [fonts.single.family]);
    expect(document.body!.text, 'Text');
  });

  test('invalid font family descriptors do not read resources or replace valid predecessors', () async {
    for (final value in ['Book,serif', 'inherit', 'serif', 'system-ui', 'ui-serif', 'math', 'Book!garbage', '"Book" Face']) {
      final document = html.parse('<style>@font-face{font-family:Book;font-family:$value;src:url(good.ttf)}@font-face{font-family:$value;src:url(bad.ttf)}p{font-family:Book}</style><p>Text</p>');
      final reads = <String>[];
      final fonts = await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: containerFont(), mimeType: 'font/ttf');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/good.ttf'], reason: value);
      expect(fonts, hasLength(1));
      expect(resolveFlowCssFontFamilies(document)[document.querySelector('p')], [fonts.single.family]);
      expect(document.body!.text, 'Text');
    }
  });

  test('decoded named font identity is shared by descriptors families shorthand and inline styles', () async {
    for (final (declared, used) in [
      (r'"\42 ook"', 'Book'), (r'\42 ook', '"Book"'),
      ('"Book Face"', r'Book\ Face'), (r'"Say \22 Hi\22 "', r'"Say \"Hi\""'),
      ('"  Spaced  "', '"  Spaced  "'), ('""', '""'),
    ]) {
      final document = html.parse('''<style>@font-face{font-family:$declared;src:url(face.ttf)}p{font-family:$used}em{font:italic 18px $used}</style><p style='font-family:$used'>Text<em>More</em></p>''');
      final before = parseFlowHtml(document.outerHtml).text;
      final fonts = await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (_) async => (bytes: containerFont(), mimeType: 'font/ttf'),
      ).resolve(document, 'OPS/body.xhtml');
      expect(fonts, hasLength(1), reason: declared);
      final families = resolveFlowCssFontFamilies(document);
      for (final element in document.querySelectorAll('p,em')) {
        expect(families[element], [fonts.single.family], reason: '$declared -> $used');
      }
      expect(parseFlowHtml(document.outerHtml).text, before);
    }
  });

  test('quoted keyword font aliases cannot replace generic or CSS wide keywords', () async {
    for (final name in ['serif', 'system-ui', 'ui-serif', 'math', 'inherit']) {
      final document = html.parse('''<style>@font-face{font-family:"$name";src:url(face.ttf)}#quoted{font-family:"$name"}#plain{font-family:$name}</style><p id="quoted">A</p><p id="plain">B</p>''');
      final fonts = await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (_) async => (bytes: containerFont(), mimeType: 'font/ttf'),
      ).resolve(document, 'OPS/body.xhtml');
      expect(fonts, hasLength(1));
      final families = resolveFlowCssFontFamilies(document);
      expect(families[document.querySelector('#quoted')], [fonts.single.family]);
      expect(families[document.querySelector('#plain')], name == 'inherit' ? isEmpty : [name]);
      expect(document.body!.text, 'AB');
    }
  });

  test('important font and image descriptors neither read resources nor replace valid predecessors', () async {
    for (final flag in ['!important', '!IMPORTANT', r'!\69 mportant', r'!/**/\69 mportant/**/']) {
      final document = html.parse('''<style>
        @supports (font-weight:bold) {
          @font-face{font-family:Book;font-family:Bad$flag;src:url(good.ttf);src:url(bad.ttf)$flag}
          @font-face{font-family:Missing$flag;src:url(missing.ttf)}
          @font-face{font-family:Absent;src:url(absent.ttf)$flag}
          @counter-style Named{system:cyclic;symbols:"good";symbols:url(bad.png)$flag;prefix:url(prefix.png)$flag}
        }
        p{font-family:Book;font-style:italic}
      </style><p>Text</p>''');
      final reads = <String>[];
      final fonts = await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: containerFont(), mimeType: 'font/ttf');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/good.ttf'], reason: flag);
      expect(fonts, hasLength(1));
      expect(document.querySelector('style')!.text, contains(fonts.single.family));
      expect(document.querySelector('style')!.text, isNot(contains('Bad')));
      expect(document.body!.text, 'Text');
    }
  });

  test('important font descriptor at EOF is ignored without suppressing prior source', () async {
    for (final flag in ['!IMPORTANT', r'!\69 mportant']) {
      final document = html.parse('<style>@font-face{font-family:Book;src:url(good.ttf);src:url(bad.ttf)$flag</style><p>Text</p>');
      final reads = <String>[];
      final fonts = await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: containerFont(), mimeType: 'font/ttf');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/good.ttf']);
      expect(fonts, hasLength(1));
      expect(document.body!.text, 'Text');
    }
  });

  test('escaped priority gates local resources and preserves unquoted URL identity', () async {
    final document = html.parse('<link rel="stylesheet" href="priority.css"><p>Text</p>');
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => r'''
        @supports (font-weight:bold!\69 mportant) {
          p{font-weight:bold!\69 mportant;font-weight:400;background-image:url(image/*variant*/.png)!\69 mportant;background-image:none}
        }
        @supports not (font-weight:bold!\69 mportant) {p{background-image:url(inactive.png)}}
      ''',
      readResource: (path) async {
        reads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/image/*variant*/.png']);
    final projection = parseFlowHtml(document.outerHtml, preserveBlockStyles: true);
    expect(projection.text, 'Text');
    expect(projection.blocks.single.children.single.fontWeight, 700);
  });
  test(
    'simple length recovery keeps ordinary function resource prefetch',
    () async {
      final document = html.parse('''<style>
      p{padding:4px;padding:url(function.png);padding:0..5px;font-style:italic}
    </style><p>Text</p>''');
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/function.png']);
      final block = parseFlowHtml(
        document.outerHtml,
        preserveBlockStyles: true,
      ).blocks.single;
      expect(block.padding!.leftToRight.top.value, 4);
      expect(
        resolveFlowCss(document, properties: {'font-style'})[document
            .querySelector('p')],
        {'font-style': 'italic'},
      );
      expect(document.body!.text, 'Text');
    },
  );
  test('scientific dimension gates and linked CSS share values without changing URL identity', () async {
    final document = html.parse(
      '<link rel="stylesheet" href="lengths.css"><p>Text</p>',
    );
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => '''
        @supports (padding:1e1%) and (margin:-1e0%) and (border:4\\Q solid red) {
          p{font:italic 5e2 4Q/1e0 serif;font-weight:bold\u00a0;border:4\\Q solid red;padding:1e1%;padding:0..5px;width:0..5px;margin:-1e0%;background-image:url("1e2px.png")}
        }
        @supports (padding:-1e0%) {p{background-image:url(bad.png)}}
      ''',
      readResource: (path) async {
        reads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/1e2px.png']);
    final projection = parseFlowHtml(
      document.outerHtml,
      preserveBlockStyles: true,
    );
    expect(projection.text, 'Text');
    final block = projection.blocks.single;
    expect(block.padding!.leftToRight.top.value, 10);
    expect(
      block.padding!.leftToRight.top.resolve(
        fontSize: 18,
        rootFontSize: 18,
        containingWidth: 200,
      ),
      20,
    );
    expect(block.margin!.leftToRight.top.value, -1);
    expect(block.children.single.fontWeight, 500);
    expect(
      block.decoration!.leftToRight.top.width.value,
      closeTo(96 / 25.4, 1e-10),
    );
    expect(block.children.single.fontStyle, FlowFontStyle.italic);
  });
  test('bad strings drop only invalid resource declarations and whole invalid heads', () async {
    final document = html.parse('''<style>
      @import "bad.css\n;
      p[data-key="bad\n]{background-image:url(bad-selector.png)}
      @media "bad\n{p{background-image:url(bad-media.png)}}
      p{background-image:url(real.png);background-image:url("bad.png\n);font-style:italic}
      p{font-weight:bold}
    </style><p>Text</p>''');
    final cssReads = <String>[];
    final resourceReads = <String>[];
    await EpubStyleResolver(
      readCss: (path) async {
        cssReads.add(path);
        return null;
      },
      readResource: (path) async {
        resourceReads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(cssReads, isEmpty);
    expect(resourceReads, ['OPS/real.png']);
    expect(
      resolveFlowCss(
        document,
        properties: {'font-style', 'font-weight'},
      )[document.querySelector('p')],
      {'font-style': 'italic', 'font-weight': 'bold'},
    );
    expect(document.body!.text, 'Text');
  });
  test('damaged statement heads do not read imports and valid commented imports retain order', () async {
    final document = html.parse('''<style>
      @import /* comment\u000b */"real.css";
      @import "bad.css" screen\u000bbad;
      @namespace x\u000bbad url("urn:book");
      @charset UTF\u000b8;
      p{font-style:italic}
    </style><p>Text</p>''');
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (path) async {
        reads.add(path);
        return 'p{font-weight:bold}';
      },
      readResource: (_) async => null,
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/real.css']);
    expect(
      resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      )[document.querySelector('p')],
      {'font-weight': 'bold', 'font-style': 'italic'},
    );
    expect(document.body!.text, 'Text');
  });

  test(
    'damaged and empty media heads keep resource gates and following styles',
    () async {
      final document = html.parse('''<style>
      @media screen\u000bbad{p{background-image:url(damaged.png)}}
      @media {p{background-image:url(empty.png)}}
      @media screen{p{font-weight:bold;background-image:url(real.png)}}
      p{font-style:italic}
    </style><p>Text</p>''');
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/real.png']);
      expect(
        resolveFlowCss(
          document,
          properties: {'font-weight', 'font-style'},
        )[document.querySelector('p')],
        {'font-weight': 'bold', 'font-style': 'italic'},
      );
      expect(document.body!.text, 'Text');
    },
  );

  test(
    'unknown at rules cannot register fonts, import CSS or read images',
    () async {
      final document = html.parse('''<style>
      @future [token{nested}] {
        @import "hidden.css";
        @font-face{font-family:Hidden;src:url(hidden.ttf)}
        @counter-style Hidden{system:cyclic;symbols:url(hidden.png)}
        p{background-image:url(hidden.png);font-weight:normal}
      }
      p{font-weight:bold;background-image:url(real.png)}
    </style><p>Text</p>''');
      final cssReads = <String>[];
      final reads = <String>[];
      final fonts = await EpubStyleResolver(
        readCss: (path) async {
          cssReads.add(path);
          return 'p{font-style:italic}';
        },
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(cssReads, isEmpty);
      expect(reads, ['OPS/real.png']);
      expect(fonts, isEmpty);
      expect(
        resolveFlowCss(
          document,
          properties: {'font-weight', 'font-style'},
        )[document.querySelector('p')],
        {'font-weight': 'bold'},
      );
      expect(document.body!.text, 'Text');
    },
  );

  test('non printable selector rules are removed before resource reads and retain group neighbors', () async {
    final document = html.parse('''<style>
      @supports (font-weight:bold) {
        p{font-style:italic}
        p,.bad\u000bname{content:"}";background-image:url(bad.png)}
        p{font-weight:bold;background-image:url(real.png)}
      }
    </style><p>Text</p>''');
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        reads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/real.png']);
    expect(
      resolveFlowCss(
        document,
        properties: {'font-style', 'font-weight'},
      )[document.querySelector('p')],
      {'font-style': 'italic', 'font-weight': 'bold'},
    );
    expect(document.body!.text, 'Text');
  });

  test('linked CSS preprocesses NUL in selector and resource identities before parsing', () async {
    final document = html.parse(
      '<link rel="stylesheet" href="controlled.css"><p id="yes" class="nul\uFFFDname">Yes</p><p id="no" class="nulname">No</p>',
    );
    final cssReads = <String>[];
    final resourceReads = <String>[];
    await EpubStyleResolver(
      readCss: (path) async {
        cssReads.add(path);
        return '.nul\u0000name{font-weight:bold;background-image:url(real\u0000.png)}p{font-style:italic}';
      },
      readResource: (path) async {
        resourceReads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(cssReads, ['OPS/controlled.css']);
    expect(resourceReads, ['OPS/real\uFFFD.png']);
    final styles = resolveFlowCss(
      document,
      properties: {'font-weight', 'font-style'},
    );
    expect(styles[document.getElementById('yes')], {
      'font-weight': 'bold',
      'font-style': 'italic',
    });
    expect(styles[document.getElementById('no')], {'font-style': 'italic'});
    expect(document.body!.text, 'YesNo');
  });

  test('raw non printable declaration values do not truncate resources or later styles', () async {
    final document = html.parse('''<style>
      p{background-image:url(real.png);background-image:url(bad\u000b.png);background-\u000bimage:url(bad-name.png);font-style:italic}
      section p{font-weight:bold}
    </style><section><p>Text</p></section>''');
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        reads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/real.png']);
    expect(
      resolveFlowCss(
        document,
        properties: {'font-style', 'font-weight'},
      )[document.querySelector('p')],
      {'font-style': 'italic', 'font-weight': 'bold'},
    );
    expect(document.body!.text, 'Text');
  });

  test(
    'document scope survives resource cleanup without becoming body scoped',
    () async {
      final document = html.parse(r'''<style>
      @supports selector(:scope > body p:not(:scope)) {
        :\73 cope > body p:not(:scope){font-weight:bold;background-image:url(real.png)}
      }
      @supports not selector(:scope) {p{background-image:url(inactive.png)}}
      @supports selector(:scope:hover) {p{background-image:url(unknown.png)}}
    </style><section><p>Text</p></section>''');
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/real.png']);
      expect(
        resolveFlowCss(document, properties: {'font-weight'})[document
            .querySelector('p')],
        {'font-weight': 'bold'},
      );
      expect(document.body!.text, 'Text');
    },
  );

  test(
    'complex negation preserves ancestor and sibling identity through cleanup',
    () async {
      final document = html.parse(
        r'''<style>
      @supports selector(p:not(section > p[lang=fr],p + p[lang=en])) {
        p:not(section > p[lang=fr],p + p[lang=en]){font-weight:bold;background-image:url(real.png)}
        p:not(p ~ p){font-style:italic}
      }
      p:not(div > p){text-decoration-line:underline}
      @supports selector(p:not(section > p,:hover)) {p{background-image:url(unsupported.png)}}
    </style><section><p lang="en">Alpha</p><!--between--><p lang="fr">Beta</p></section>''',
      );
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/real.png']);
      final paragraphs = document.querySelectorAll('p');
      final styles = resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style', 'text-decoration-line'},
      );
      expect(styles[paragraphs[0]], {
        'font-weight': 'bold',
        'font-style': 'italic',
        'text-decoration-line': 'underline',
      });
      expect(styles[paragraphs[1]], {'text-decoration-line': 'underline'});
      expect(document.body!.text, 'AlphaBeta');
    },
  );

  test('compound negation lists preserve cleanup, specificity and unsupported member gates', () async {
    final document = html.parse(
      r'''<style>
      @supports selector(p:not(.entry[|lang=fr],#missing)) {
        p:not(.entry[|lang=fr],#missing){font-weight:bold;background-image:url(real.png)}
        p:not(p.entry,#absent){font-style:italic}
      }
      p:n\6f t(.entry[|lang=FR s],#missing){text-decoration-line:underline}
      @supports selector(p:not(.entry,:hover)) {p{background-image:url(unsupported.png)}}
    </style><p class="entry" lang="en">Alpha</p><p class="entry" lang="fr">Beta</p>''',
    );
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        reads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/real.png']);
    final paragraphs = document.querySelectorAll('p');
    final styles = resolveFlowCss(
      document,
      properties: {'font-weight', 'font-style', 'text-decoration-line'},
    );
    expect(styles[paragraphs[0]], {
      'font-weight': 'bold',
      'text-decoration-line': 'underline',
    });
    expect(styles[paragraphs[1]], {'text-decoration-line': 'underline'});
    expect(document.body!.text, 'AlphaBeta');
  });

  test('wildcard attribute namespaces survive cleanup and match later namespace candidates', () async {
    final document = html.parse('''<style>
      @supports selector(p[*|lang=en i]) {
        p[*|lang=en i]{font-weight:bold;background-image:url(real.png)}
        p:not([*|lang=en i]){font-style:italic}
        p[|lang=en i]{text-decoration-line:underline}
      }
      @supports selector([prefix|lang]) {p{background-image:url(unassessed.png)}}
    </style><p lang="fr">Alpha</p>''');
    final target = document.querySelector('p')!;
    target.attributes[const dom.AttributeName('a', 'lang', 'urn:a')] = 'de';
    target.attributes[const dom.AttributeName('b', 'lang', 'urn:b')] = 'EN';
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        reads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/real.png']);
    expect(
      resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style', 'text-decoration-line'},
      )[target],
      {'font-weight': 'bold'},
    );
    expect(document.body!.text, 'Alpha');
  });

  test('explicit empty attribute namespace preserves cleanup and excludes XML attributes', () async {
    final document = html.parse('''<style>
      @supports selector(p[|LANG|=EN]) and selector(p:not([|missing])) {
        p[|LANG|=EN]{font-weight:bold;background-image:url(real.png)}
        p:not([|lang]){font-style:italic}
      }
      @supports selector([prefix|lang]) {p{background-image:url(unassessed.png)}}
    </style><p lang="en">Alpha</p><p>Beta</p>''');
    final paragraphs = document.querySelectorAll('p');
    paragraphs[1].attributes[const dom.AttributeName(
          'xml',
          'lang',
          'http://www.w3.org/XML/1998/namespace',
        )] =
        'en';
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        reads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/real.png']);
    final styles = resolveFlowCss(
      document,
      properties: {'font-weight', 'font-style'},
    );
    expect(styles[paragraphs[0]], {'font-weight': 'bold'});
    expect(styles[paragraphs[1]], {'font-style': 'italic'});
    expect(document.body!.text, 'AlphaBeta');
  });

  test('plain primitives preserve SVG local names and CSS class whitespace after cleanup', () async {
    final document = html.parse(
      '''<style>
      linearGradient{font-style:italic}
      lineargradient{font-weight:bold}
      .note{font-weight:bold;background-image:url(real.png)}
    </style><svg><linearGradient id="gradient"></linearGradient></svg><p class="other\tnote">Alpha</p>''',
    );
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        reads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/real.png']);
    final styles = resolveFlowCss(
      document,
      properties: {'font-weight', 'font-style'},
    );
    expect(styles[document.getElementById('gradient')], {
      'font-style': 'italic',
    });
    expect(styles[document.querySelector('p')], {'font-weight': 'bold'});
    expect(document.body!.text, 'Alpha');
  });

  test('class and pseudo punctuator comments preserve token identity through cleanup', () async {
    final document = html.parse(r'''<style>
      @supports selector(p./**/note:/**/first-child) and selector(p:/**/not(:/**/empty)) {
        p./* #fake .fake */note:/* \70 ) url(probe.png) */nth-child(2n+1){font-weight:bold;background-image:url(real.png)}
        p:/**/not(:/**/empty){font-style:italic}
      }
      @supports selector(p:/**/not/**/(.missing)) {p{background-image:url(unsupported.png)}}
    </style><p class="note">Alpha</p><p class="note"><!--empty--></p>''');
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        reads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/real.png']);
    final styles = resolveFlowCss(
      document,
      properties: {'font-weight', 'font-style'},
    );
    final paragraphs = document.querySelectorAll('p');
    expect(styles[paragraphs[0]], {
      'font-weight': 'bold',
      'font-style': 'italic',
    });
    expect(styles[paragraphs[1]], isNull);
    expect(document.body!.text, 'Alpha');
  });

  test(
    'namespace token comments survive cleanup without authorizing comment URLs',
    () async {
      final document = html.parse(r'''<style>
      @supports selector(*/* \70 : ) url(probe.png) */|/**/p) and selector(p:not(|/**/p)) {
        */* prefix */|/* type */p:not(|/**/p){font-weight:bold;background-image:url(real.png)}
      }
      @supports selector(* /**/|p) {p{background-image:url(unsupported.png)}}
      *| /**/p{font-style:italic}
    </style><p>Alpha</p>''');
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/real.png']);
      expect(
        resolveFlowCss(
          document,
          properties: {'font-weight', 'font-style'},
        )[document.querySelector('p')],
        {'font-weight': 'bold'},
      );
      expect(document.body!.text, 'Alpha');
    },
  );

  test('attribute language case survives cleanup and explicit flags override defaults', () async {
    final document = html.parse(r'''<style>
      svg[viewBox^="0"]{font-weight:bold}
      svg[viewbox]{font-style:italic}
      p[LANG|=EN]{font-style:italic;background-image:url(real.png)}
      p[lang=EN s]{font-weight:bold}
    </style><svg viewBox="0 0 10 10"></svg><p lang="en">Alpha</p>''');
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        reads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/real.png']);
    final styles = resolveFlowCss(
      document,
      properties: {'font-weight', 'font-style'},
    );
    expect(styles[document.querySelector('svg')], {'font-weight': 'bold'});
    expect(styles[document.querySelector('p')], {'font-style': 'italic'});
    expect(document.body!.text, 'Alpha');
  });

  test('negated namespace types preserve resource identity and unknown-context gates', () async {
    final document = html.parse(r'''<style>
      @supports selector(p:n\6f t(|*)) and selector(p:not(*|\64 iv)) {
        p:n\6f t(|*):not(*|\64 iv){font-weight:bold;background-image:url(real.png)}
        p:not(*|*){font-style:italic}
      }
      @supports not selector(p:not(prefix|p)) {p{background-image:url(unassessed.png)}}
      @supports selector(p:n\6f t(*|p..x)) {p{background-image:url(damaged.png)}}
      p:not(prefix|p){font-weight:normal}
    </style><p>Alpha</p>''');
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        reads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/real.png']);
    expect(
      resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      )[document.querySelector('p')],
      {'font-weight': 'bold'},
    );
    expect(document.body!.text, 'Alpha');
  });

  test('known type namespaces share resource gates while prefix context stays unassessed', () async {
    final document = html.parse(
      r'''<style>
      @supports selector(*|\70) and selector(|*) {
        *|\70.\65 ntry:n\6f t(:\65 mpty){font-weight:bold;background-image:url(real.png)}
        *|p:nth-child(2){font-style:italic}
      }
      @supports not selector(prefix|p) {p{background-image:url(unassessed.png)}}
      @supports selector([other|href]) {p{background-image:url(attribute.png)}}
      prefix|p{font-weight:normal}
    </style><section><p class="entry">Alpha</p><p class="entry">Beta</p></section>''',
    );
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        reads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/real.png']);
    final paragraphs = document.querySelectorAll('p');
    final styles = resolveFlowCss(
      document,
      properties: {'font-weight', 'font-style'},
    );
    expect(styles[paragraphs[0]], {'font-weight': 'bold'});
    expect(styles[paragraphs[1]], {
      'font-weight': 'bold',
      'font-style': 'italic',
    });
    expect(document.body!.text, 'AlphaBeta');
  });

  test(
    'escaped not header preserves resource gates and following rule boundaries',
    () async {
      final document = html.parse(r'''<style>
      @supports selector(p:n\6f t(.blocked)) {
        p:n\6f t(/* before */.blocked/* after */){font-weight:bold;background-image:url(real.png)}
        @media screen {p{font-style:italic}}
      }
      @supports selector(p:n\6f t(:hover)) {p{background-image:url(unsupported.png)}}
      @supports selector(p:n\6f t(.blocked,,.other)) {p{background-image:url(damaged.png)}}
      p{color:red}
    </style><p>Alpha</p><p class="blocked">Beta</p>''');
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/real.png']);
      final paragraphs = document.querySelectorAll('p');
      final styles = resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style', 'color'},
      );
      expect(styles[paragraphs[0]], {
        'font-weight': 'bold',
        'font-style': 'italic',
        'color': '#f00',
      });
      expect(styles[paragraphs[1]], {'font-style': 'italic', 'color': '#f00'});
      expect(document.body!.text, 'AlphaBeta');
    },
  );

  test('escaped structural keywords keep resource gates and reject lookalike names', () async {
    final document = html.parse(
      r'''<style>
      @supports selector(p:f\69 rst-child) and selector(p:not(:\65 mpty)) {
        p:f\69 rst-child{font-weight:bold;background-image:url(real.png)}
        p:not(:\65 mpty){font-style:italic}
      }
      @supports selector(p:not(:\68 over)) {p{background-image:url(unsupported.png)}}
      p:first-chİld{font-weight:normal}
    </style><section><p id="a">Alpha</p><p id="b"><!--empty--></p><p id="c"> </p></section>''',
    );
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        reads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/real.png']);
    final styles = resolveFlowCss(
      document,
      properties: {'font-weight', 'font-style'},
    );
    expect(styles[document.getElementById('a')], {
      'font-weight': 'bold',
      'font-style': 'italic',
    });
    expect(styles[document.getElementById('b')], isNull);
    expect(styles[document.getElementById('c')], {'font-style': 'italic'});
    expect(document.body!.text, 'Alpha ');
  });

  test('escaped type names preserve cleanup matching without becoming wildcard syntax', () async {
    final document = html.parse(r'''<style>
      @supports selector(\70.entry) and selector(.entry:not(\64 iv)) {
        \70.entry{font-weight:bold;background-image:url(real.png)}
        .entry:not(\70){font-style:italic}
      }
      @supports selector(\70(foo)) {p{background-image:url(unsupported.png)}}
      \2a{font-weight:normal}
    </style><p class="entry">Alpha</p><div class="entry">Beta</div>''');
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        reads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/real.png']);
    final styles = resolveFlowCss(
      document,
      properties: {'font-weight', 'font-style'},
    );
    expect(styles[document.querySelector('p')], {'font-weight': 'bold'});
    expect(styles[document.querySelector('div')], {'font-style': 'italic'});
    expect(document.body!.text, 'AlphaBeta');
  });

  test(
    'escaped class and ID conditions survive resource cleanup with exact names',
    () async {
      final document = html.parse(
        r'''<style>
      @supports selector(p.\65 ntry#\31 23) and selector(p:not(.\62 locked)) {
        p.\65 ntry#\31 23{font-weight:bold;background-image:url(real.png)}
        p:not(.\62 locked){font-style:italic}
      }
      @supports selector(p:not(.\62 locked:hover)) {p{background-image:url(unsupported.png)}}
    </style><p id="123" class="entry">Alpha</p><p id="other" class="entry blocked">Beta</p><p id="another" class="entry">Gamma</p>''',
      );
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/real.png']);
      final styles = resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      );
      final elements = document.querySelectorAll('p');
      expect(styles[elements[0]], {
        'font-weight': 'bold',
        'font-style': 'italic',
      });
      expect(styles[elements[1]], isNull);
      expect(styles[elements[2]], {'font-style': 'italic'});
      expect(document.body!.text, 'AlphaBetaGamma');
    },
  );

  test('selector placeholders never rewrite unquoted import paths or media preludes', () async {
    final document = html.parse(r'''<style>
      @import url(styles/.\000062ase.css);
      @media screen {p.\65 ntry{font-style:italic}}
    </style><p class="entry">Body</p>''');
    final cssReads = <String>[], resourceReads = <String>[];
    await EpubStyleResolver(
      readCss: (path) async {
        cssReads.add(path);
        return r'p.\65 ntry{font-weight:bold;background-image:url(images/.\000062ase.png)}';
      },
      readResource: (path) async {
        resourceReads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(cssReads, ['OPS/styles/.base.css']);
    expect(resourceReads, ['OPS/styles/images/.base.png']);
    expect(
      resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      )[document.querySelector('p')],
      {'font-weight': 'bold', 'font-style': 'italic'},
    );
    expect(document.body!.text, 'Body');
  });

  test(
    'escaped nth function names keep source and resource condition identities',
    () async {
      final document = html.parse(
        r'''<style>
      @supports selector(p:nth-\63 hild(2n+1)) and selector(p:not(:nth-of-\74 ype(odd))) {
        p:nth-\63 hild(2n+1){font-weight:bold;background-image:url(real.png)}
        p:not(:nth-last-of-\74 ype(2n+1)){font-style:italic}
      }
      @supports selector(p:nth-\63 hild (odd)) {p{background-image:url(spaced.png)}}
      @supports selector(p:not(:unkn\6f wn(odd))) {p{background-image:url(unsupported.png)}}
    </style><section><p id="a">Alpha</p><span></span><p id="b">Beta</p><p id="c">Gamma</p></section>''',
      );
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/real.png']);
      final styles = resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      );
      expect(styles[document.getElementById('a')], {'font-weight': 'bold'});
      expect(styles[document.getElementById('b')], {
        'font-weight': 'bold',
        'font-style': 'italic',
      });
      expect(styles[document.getElementById('c')], isNull);
      expect(document.body!.text, 'AlphaBetaGamma');
    },
  );

  test('nth identifier escapes survive cleanup while escaped digits keep token type', () async {
    final document = html.parse(
      r'''<style>
      @supports selector(p:nth-child(2\6e +1)) and selector(p:not(:nth-of-type(\4f DD))) {
        p:nth-child(2\6e +1){font-weight:bold;background-image:url(real.png)}
        p:not(:nth-last-of-type(2\6e +1)){font-style:italic}
      }
      @supports selector(p:nth-child(\32 n)) {p{background-image:url(joined.png)}}
      @supports selector(p:not(:nth-child(n+\31))) {p{background-image:url(unsupported.png)}}
    </style><section><p id="a">Alpha</p><span></span><p id="b">Beta</p><p id="c">Gamma</p></section>''',
    );
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        reads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/real.png']);
    final styles = resolveFlowCss(
      document,
      properties: {'font-weight', 'font-style'},
    );
    expect(styles[document.getElementById('a')], {'font-weight': 'bold'});
    expect(styles[document.getElementById('b')], {
      'font-weight': 'bold',
      'font-style': 'italic',
    });
    expect(styles[document.getElementById('c')], isNull);
    expect(document.body!.text, 'AlphaBetaGamma');
  });

  test(
    'nth formula comments preserve source bounds and keep probe URLs inert',
    () async {
      final document = html.parse(
        '''<style>
      @supports selector(p:nth-child(2n/* ) url(probe.png) */+1)) and selector(p:not(:nth-of-type(+/**/n/**/-1))) {
        p:nth-child(2n/* ) url(probe.png) */+1){font-weight:bold;background-image:url(real.png)}
        p:not(:nth-last-of-type(2n/**/+1)){font-style:italic}
      }
      @supports selector(p:nth-child(2/**/n)) {p{background-image:url(joined.png)}}
      @supports selector(p:not(:nth-child(o/**/dd))) {p{background-image:url(unsupported.png)}}
    </style><section><p id="a">Alpha</p><span></span><p id="b">Beta</p><p id="c">Gamma</p></section>''',
      );
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/real.png']);
      final styles = resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      );
      expect(styles[document.getElementById('a')], {'font-weight': 'bold'});
      expect(styles[document.getElementById('b')], {
        'font-weight': 'bold',
        'font-style': 'italic',
      });
      expect(styles[document.getElementById('c')], isNull);
      expect(document.body!.text, 'AlphaBetaGamma');
    },
  );

  test('negation argument gaps preserve comments without activating damaged functions', () async {
    final document = html.parse(
      '''<style>
      @supports selector(p:not(/* url(probe.png) */[data-x=word]/**/)) and selector(p:not(/**/:nth-child(odd)/**/)) {
        p:not(/**/.blocked/**/){font-weight:bold;background-image:url(real.png)}
        p:not(/**/[data-x=word]/**/){font-style:italic}
        p:not(/**/:nth-child(odd)/**/){text-decoration-line:underline}
      }
      @supports selector(p:not/**/(.blocked)) {p{background-image:url(damaged.png)}}
      @supports selector(p:not(/**/:hover/**/)) {p{background-image:url(unsupported.png)}}
    </style><p id="a" data-x="word">Alpha</p><p id="b" class="blocked" data-x="other">Beta</p><p id="c" data-x="other">Gamma</p>''',
    );
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        reads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/real.png']);
    final styles = resolveFlowCss(
      document,
      properties: {'font-weight', 'font-style', 'text-decoration-line'},
    );
    expect(styles[document.getElementById('a')], {'font-weight': 'bold'});
    expect(styles[document.getElementById('b')], {
      'font-style': 'italic',
      'text-decoration-line': 'underline',
    });
    expect(styles[document.getElementById('c')], {
      'font-weight': 'bold',
      'font-style': 'italic',
    });
    expect(document.body!.text, 'AlphaBetaGamma');
  });

  test('attribute comments preserve cleanup matching without fetching comment URLs', () async {
    final document = html.parse(
      '''<style>
      @supports selector(p[data-x|/**/=word]) and selector(p[data-x=WORD/**/i]) {
        p[data-x/* url(probe.png) */|/**/=word]{font-weight:bold;background-image:url(real.png)}
        p:not([data-x=WORD/**/s]){font-style:italic}
      }
      @supports selector(p[data-x=wo/**/rd]) {p{background-image:url(unsupported.png)}}
    </style><p id="a" data-x="word">Alpha</p><p id="b" data-x="word-part">Beta</p><p id="c" data-x="other">Gamma</p>''',
    );
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        reads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/real.png']);
    final styles = resolveFlowCss(
      document,
      properties: {'font-weight', 'font-style'},
    );
    expect(styles[document.getElementById('a')], {
      'font-weight': 'bold',
      'font-style': 'italic',
    });
    expect(styles[document.getElementById('b')], {
      'font-weight': 'bold',
      'font-style': 'italic',
    });
    expect(styles[document.getElementById('c')], {'font-style': 'italic'});
    expect(document.body!.text, 'AlphaBetaGamma');
  });

  test(
    'negated nth functions keep source identity and gate resources',
    () async {
      final document = html.parse(
        '''<style>
      @supports selector(p:not(:nth-child(odd))) and selector(p:not(:nth-last-of-type(2n+1))) {
        p:not(:nth-child(odd)){font-weight:bold;background-image:url(real.png)}
        p:not(:nth-last-of-type(2n+1)){font-style:italic}
      }
      @supports selector(p:not(:nth-child(url(probe.png)))) {p{background-image:url(unsupported.png)}}
    </style><section><p id="a">Alpha</p><span></span><p id="b">Beta</p><p id="c">Gamma</p></section>''',
      );
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/real.png']);
      final styles = resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      );
      expect(styles[document.getElementById('a')], isNull);
      expect(styles[document.getElementById('b')], {'font-style': 'italic'});
      expect(styles[document.getElementById('c')], {'font-weight': 'bold'});
      expect(document.body!.text, 'AlphaBetaGamma');
    },
  );

  test('attribute identifier escapes survive cleanup without authorizing probe URLs', () async {
    final document = html.parse(
      r'''<style>
      @supports selector(p[data-\78=\77 ord \69]) and selector(p[data-url=\75 rl\(probe\.png\)]) {
        p[data-\78=\77 ord \69]{font-weight:bold;background-image:url(real.png)}
        p:not([data-\78=\77 ord \73]){font-style:italic}
      }
      @supports selector(p[data-x=word \7a]) {p{background-image:url(unsupported.png)}}
    </style><p id="a" data-x="word">Alpha</p><p id="b" data-x="Word">Beta</p>''',
    );
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        reads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/real.png']);
    final styles = resolveFlowCss(
      document,
      properties: {'font-weight', 'font-style'},
    );
    expect(styles[document.getElementById('a')], {'font-weight': 'bold'});
    expect(styles[document.getElementById('b')], {
      'font-weight': 'bold',
      'font-style': 'italic',
    });
    expect(document.body!.text, 'AlphaBeta');
  });

  test('negated attributes retain flags and decoded values during resource cleanup', () async {
    final document = html.parse(
      r'''<style>
      @supports selector(p:not([data-x="\57 ord" i])) and selector(p:not([data-url="\75 rl(probe.png)" s])) {
        p:not([data-x="\57 ord" i]){font-weight:bold;background-image:url(real.png)}
        p:not([data-x="\57 ord" s]){font-style:italic}
      }
      @supports selector(p:not([data-x=WORD z])) {p{background-image:url(unsupported.png)}}
    </style><p id="a" data-x="word">Alpha</p><p id="b" data-x="Word">Beta</p><p id="c" data-x="other">Gamma</p>''',
    );
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        reads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/real.png']);
    final styles = resolveFlowCss(
      document,
      properties: {'font-weight', 'font-style'},
    );
    expect(styles[document.getElementById('a')], {'font-style': 'italic'});
    expect(styles[document.getElementById('b')], isNull);
    expect(styles[document.getElementById('c')], {
      'font-weight': 'bold',
      'font-style': 'italic',
    });
    expect(document.body!.text, 'AlphaBetaGamma');
  });

  test(
    'escaped attribute strings survive resource cleanup without becoming URLs',
    () async {
      final document = html.parse(
        r'''<style>
      @supports selector(p[data-x="\57 ord" i]) and selector(p[data-url="\75 rl(probe.png)" s]) {
        p[data-x="\57 ord" i]{font-weight:bold;background-image:url(real.png)}
        p[data-url="\75 rl(probe.png)" s]{font-style:italic}
      }
      @supports selector(p[data-x=2]) {p{background-image:url(unsupported.png)}}
    </style><p id="a" data-x="word" data-url="url(probe.png)">Alpha</p><p id="b" data-x="other" data-url="URL(probe.png)">Beta</p>''',
      );
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/real.png']);
      final styles = resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      );
      expect(styles[document.getElementById('a')], {
        'font-weight': 'bold',
        'font-style': 'italic',
      });
      expect(styles[document.getElementById('b')], isNull);
      expect(document.body!.text, 'AlphaBeta');
    },
  );

  test(
    'supported negation gates resources and never inverts unknown selectors',
    () async {
      final document = html.parse(
        '''<style>
      @supports selector(p:not(.blocked)) and selector(p:not(:empty)) and selector(p:not([data-url="url(probe.png)"])) {
        p:not(.blocked){font-weight:bold;background-image:url(real.png)}
        p:not([data-x]){font-style:italic}
      }
      @supports selector(p:not(:hover)) {p{background-image:url(unsupported.png)}}
    </style><p id="a" data-x="yes">Alpha</p><p id="b" class="blocked" data-x="yes">Beta</p><p id="c">Gamma</p>''',
      );
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/real.png']);
      final styles = resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      );
      expect(styles[document.getElementById('a')], {'font-weight': 'bold'});
      expect(styles[document.getElementById('b')], isNull);
      expect(styles[document.getElementById('c')], {
        'font-weight': 'bold',
        'font-style': 'italic',
      });
      expect(document.body!.text, 'AlphaBetaGamma');
    },
  );

  test(
    'selector lists never lose invalid members during resource cleanup',
    () async {
      final document = html.parse('''<style>
      p{font-weight:normal}
      p,p.foo*{font-weight:bold}
      p,,span{font-style:italic}
      @supports selector(p) {p{background-image:url(real.png)}}
      @supports selector(p,span) {p{background-image:url(unsupported.png)}}
    </style><p class="foo">Body</p><span>Span</span>''');
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/real.png']);
      final styles = resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      );
      expect(styles[document.querySelector('p')], {'font-weight': 'normal'});
      expect(styles[document.querySelector('span')], isNull);
      expect(document.querySelector('style')!.text, contains('p,,span'));
      expect(document.body!.text, 'BodySpan');
    },
  );

  test(
    'invalid compound shapes stay inactive through cleanup and printing',
    () async {
      final document = html.parse('''<style>
      @supports selector([data-x]p) {p{background-image:url(reversed.png)}}
      @supports selector(p.foo*) {p{background-image:url(wildcard.png)}}
      @supports selector(p[data-x]) {p[data-x]{font-weight:bold;background-image:url(real.png)}}
      > p{font-weight:normal}
      p.foo*{font-style:italic}
    </style><p class="foo" data-x="yes">Body</p>''');
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/real.png']);
      expect(
        resolveFlowCss(
          document,
          properties: {'font-weight', 'font-style'},
        )[document.querySelector('p')],
        {'font-weight': 'bold'},
      );
      expect(document.body!.text, 'Body');
    },
  );

  test(
    'attribute case flags survive resources without treating values as probes',
    () async {
      final document = html.parse(
        '''<style>
      @supports selector(p[data-x=WORD i]) and selector(p[data-x=Word s]) and selector(p[data-url="url(probe.png)"i]) {
        p[data-x=WORD i]{font-weight:bold;background-image:url(real.png)}
        p[data-x=Word s]{font-style:italic}
      }
      @supports selector(p[data-x=word u]) {p{background-image:url(unsupported.png)}}
    </style><p id="a" data-x="Word">Alpha</p><p id="b" data-x="word">Beta</p><p id="c" data-x="WORD">Gamma</p>''',
      );
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/real.png']);
      final styles = resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      );
      expect(styles[document.getElementById('a')], {
        'font-weight': 'bold',
        'font-style': 'italic',
      });
      expect(styles[document.getElementById('b')], {'font-weight': 'bold'});
      expect(styles[document.getElementById('c')], {'font-weight': 'bold'});
      expect(document.body!.text, 'AlphaBetaGamma');
    },
  );

  test(
    'nth formulas and large integers survive cleanup without probe reads',
    () async {
      final document = html.parse(
        '''<style>
      @supports selector(p:nth-child(999999999999999999999999n+2)) and selector(p:nth-last-child(-n+2)) and selector(p:nth-of-type(odd)) and selector(p:nth-last-of-type(even)) {
        p:nth-of-type(-n+2){font-weight:bold;background-image:url(real.png)}
        p:nth-last-of-type(2){font-style:italic}
      }
      @supports selector(p:nth-child(n+-1)) {p{background-image:url(invalid.png)}}
      @supports selector(p:nth-child(url(probe.png))) {p{background-image:url(blocked.png)}}
      @supports selector(p:nth-child(2 of .entry)) {p{background-image:url(deferred.png)}}
    </style><section><h2>Heading</h2><p id="a">Alpha</p><p id="b">Beta</p><p id="c">Gamma</p></section>''',
      );
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/real.png']);
      final styles = resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      );
      expect(styles[document.getElementById('a')], {'font-weight': 'bold'});
      expect(styles[document.getElementById('b')], {
        'font-weight': 'bold',
        'font-style': 'italic',
      });
      expect(styles[document.getElementById('c')], isNull);
      expect(document.body!.text, 'HeadingAlphaBetaGamma');
    },
  );

  test(
    'root, empty and type selectors retain semantics through cleanup',
    () async {
      final document = html.parse(
        '''<style>
      @supports selector(:ROOT) and selector(p:EMPTY) and selector(p:FIRST-OF-TYPE) and selector(p:LAST-OF-TYPE) and selector(p:ONLY-OF-TYPE) {
        :ROOT p:FIRST-OF-TYPE{font-weight:bold;background-image:url(first.png)}
        p:EMPTY{font-style:italic;background-image:url(empty.png)}
        p:ONLY-OF-TYPE{font-weight:normal}
      }
      @supports selector(p:nth-child(2 of .entry)) {p{background-image:url(unsupported.png)}}
    </style><section><h2>Heading</h2><p id="a">Alpha</p><p id="b">Beta</p></section><section><p id="empty"><!--comment--></p><p id="space"> </p></section><section><p id="only">Only</p><span></span></section>''',
      );
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/first.png', 'OPS/empty.png']);
      final styles = resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      );
      expect(styles[document.getElementById('a')]?['font-weight'], 'bold');
      expect(styles[document.getElementById('b')], isNull);
      expect(styles[document.getElementById('empty')]?['font-style'], 'italic');
      expect(styles[document.getElementById('space')], isNull);
      expect(
        styles[document.getElementById('only')]?['font-weight'],
        'bold',
        reason: ':root adds a class specificity component',
      );
      expect(document.body!.text, 'HeadingAlphaBeta Only');
    },
  );

  test(
    'word and substring selectors survive resource cleanup with CSS whitespace',
    () async {
      final document = html.parse('''<style>
      @supports selector(p[data-x~=word]) and selector(p[data-x^=""]) and selector(p[data-x\$=word]) and selector(p[data-x*=word]) {
        p[data-x~=word]{background-image:url(real.png);font-weight:bold}
        p[data-x^=""]{font-weight:normal;background-image:url(empty.png)}
      }
      @supports selector(p[data-x=word u]) {p{background-image:url(unsupported.png)}}
    </style><p data-x="yes\tword">Alpha</p><p data-x="wording">Beta</p>''');
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      // Active CSS resources are prefetched even when a valid selector matches no element.
      expect(reads, ['OPS/real.png', 'OPS/empty.png']);
      final styles = resolveFlowCss(document, properties: {'font-weight'});
      final paragraphs = document.querySelectorAll('p');
      expect(styles[paragraphs.first]?['font-weight'], 'bold');
      expect(styles[paragraphs.last], isNull);
      expect(resolveFlowCssBackgrounds(document).keys, [paragraphs.first]);
      expect(document.body!.text, 'AlphaBeta');
    },
  );

  test(
    'axis repeat capability gates resource reads and survives cleanup',
    () async {
      final document = html.parse('''<style>
      @supports (background-repeat:repeat no-repeat) and (background:url(probe.png) no-repeat repeat) {
        p{background:url(real.png) no-repeat repeat}
      }
      @supports (background-repeat:repeat space) {p{background-image:url(unsupported.png)}}
    </style><p>Alpha</p>''');
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/real.png']);
      final background = resolveFlowCssBackgrounds(document).values.single;
      expect(background.repeat, 'repeat-y');
      expect(background.bytes, [1]);
      expect(document.body!.text, 'Alpha');
    },
  );

  test(
    'dash matching conditions and cleanup retain the hyphen boundary',
    () async {
      final document = html.parse(
        '''<style>
      @supports selector(p/**/[data-kind|="word"]) {
        p/**/[data-kind|="word"]{font-weight:bold;background-image:url(real.png)}
      }
      @supports selector(p[data-kind~="word" u]) {p{background-image:url(unsupported.png)}}
      @supports selector(p[x|kind]) {p{background-image:url(namespace.png)}}
    </style><p data-kind="word">A</p><p data-kind="word-part">B</p><p data-kind="wordpart">C</p>''',
      );
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/real.png']);
      final styles = resolveFlowCss(document, properties: {'font-weight'});
      expect(
        [
          for (final p in document.querySelectorAll('p'))
            styles[p]?['font-weight'],
        ],
        ['bold', 'bold', null],
      );
      expect(document.body!.text, 'ABC');
    },
  );

  test(
    'structural selectors keep element sibling semantics through cleanup',
    () async {
      final document = html.parse(
        '''<style>
      @supports selector(p:FIRST-CHILD) and selector(p:LAST-CHILD) and selector(p:ONLY-CHILD) {
        p:FIRST-CHILD{font-weight:bold;background-image:url(first.png)}
        p:LAST-CHILD{font-style:italic}
      }
      @supports selector(p:nth-child(2 of .entry)) {p{background-image:url(unsupported.png)}}
    </style><div>prefix<!--before--><p>Alpha</p>sep<!--between--><p>Beta</p>end</div><div><p>Only</p></div>''',
      );
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1, 2, 3]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/first.png']);
      final styles = resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      );
      final paragraphs = document.querySelectorAll('p');
      expect(styles[paragraphs[0]]?['font-weight'], 'bold');
      expect(styles[paragraphs[0]]?['font-style'], isNull);
      expect(styles[paragraphs[1]]?['font-weight'], isNull);
      expect(styles[paragraphs[1]]?['font-style'], 'italic');
      expect(styles[paragraphs[2]]?['font-weight'], 'bold');
      expect(styles[paragraphs[2]]?['font-style'], 'italic');
      expect(document.querySelector('style')!.text, contains('p:first-child'));
      expect(document.body!.text, 'prefixAlphasepBetaendOnly');
    },
  );
  test(
    'attribute selector strings survive resources and actual cascade',
    () async {
      final document = html.parse('''<style>
      @supports selector(p[data-kind="urn:chapter]#fake.fake"]) {
        p[data-kind="urn:chapter]#fake.fake"]{background-image:url(real.png)}
      }
      @supports selector(p[data-url="https://probe.invalid/book"]) {p{font-weight:bold}}
    </style><p data-kind="urn:chapter]#fake.fake">Text</p>''');
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1, 2, 3]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/real.png']);
      final styles = resolveFlowCss(
        document,
        properties: {'font-weight', 'background-image'},
      );
      final p = document.querySelector('p')!;
      expect(styles[p]?['font-weight'], 'bold');
      expect(styles[p]?['background-image'], contains('data:image/png'));
      expect(document.body!.text, 'Text');
    },
  );
  test(
    'selector comments survive resource cleanup without inventing descendants',
    () async {
      final document = html.parse('''<style>
      @supports selector(p/**/.note) {p/**/.note{background-image:url(real.png)}}
      @supports selector(p/**/span) {p{background-image:url(joined.png)}}
    </style><p class="note">Text</p>''');
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1, 2, 3]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/real.png']);
      final printed = document.querySelector('style')!.text;
      expect(printed, contains('p.note'));
      expect(printed, isNot(contains('p .note')));
      expect(document.body!.text, 'Text');
    },
  );
  test(
    'selector capability gates resources without requiring a matching element',
    () async {
      final document = html.parse('''<style>
      @supports selector(p[data-probe="url(probe.png)"]) {
        @media screen {p{background-image:url(real.png)}}
      }
      @supports not selector(:hover) {div{background-image:url(fallback.png)}}
      @supports selector(:hover) {p{background-image:url(unsupported.png)}}
      @supports selector(p >) {p{background-image:url(partial.png)}}
      @supports selector(p, div) {p{background-image:url(list.png)}}
      @supports selector(p) or selector(x|p) {p{background-image:url(namespace.png)}}
      @supports selector(p)and(font-weight:bold) {p{background-image:url(operator.png)}}
    </style><p>Text</p>''');
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1, 2, 3]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/real.png', 'OPS/fallback.png']);
      expect(document.querySelector('style')!.text, contains('data:image/png'));
      expect(document.body!.text, 'Text');
    },
  );
  test('enclosed extensions gate resources without weakening declaration validation', () async {
    final document = html.parse('''<style>
      @supports (not (future url(probe.png))) and (not ({ @with [balanced] })) {
        @media screen {p{background-image:url(real.png)}}
      }
      @supports (future words) {p{background-image:url(unsupported.png)}}
      @supports not (future url(bad space.png)) {p{background-image:url(bad-url.png)}}
      @supports not (font-weight:bold;) {p{background-image:url(bad-declaration.png)}}
      @supports not ((font-weight:bold)or(font-style:italic)) {p{background-image:url(bad-operator.png)}}
      @supports (not (future words)) or (display:grid) {p{background-image:url(unknown.png)}}
    </style><p>Text</p>''');
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        reads.add(path);
        return (bytes: Uint8List.fromList([1, 2, 3]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/real.png']);
    expect(document.querySelector('style')!.text, contains('data:image/png'));
    expect(document.body!.text, 'Text');
  });
  test(
    'unknown function fallback is bounded and never reads its probe resources',
    () async {
      final document = html.parse('''<style>
      @supports not future-tech(url(probe.png)) {
        @media screen {p{background-image:url(real.png)}}
      }
      @supports future-tech({x:[value]}) {p{background-image:url(unsupported.png)}}
      @supports not future-tech(url(bad space.png)) {p{background-image:url(malformed.png)}}
      @supports future-tech() or(font-weight:bold) {p{background-image:url(operator.png)}}
      @supports (font-weight:bold) or (display:grid) {p{background-image:url(unknown.png)}}
    </style><p>Text</p>''');
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1, 2, 3]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/real.png']);
      expect(document.querySelector('style')!.text, contains('data:image/png'));
      expect(document.body!.text, 'Text');
    },
  );
  test(
    'controlled background shorthand conditions gate real package resources',
    () async {
      final document = html.parse('''<style>
      @supports (background:#123 url(probe.png) center/contain no-repeat scroll padding-box border-box) {
        p{background:#234 url(real.png) right bottom/contain no-repeat scroll padding-box border-box}
      }
      @supports (background:url(bad-probe.png) fixed) {p{background-image:url(bad.png)}}
    </style><p>Text</p>''');
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1, 2, 3]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/real.png']);
      expect(document.querySelector('style')!.text, contains('data:image/png'));
      expect(document.body!.text, 'Text');
    },
  );
  test('quoted CSS escapes decode once for imports, fonts and images before path policy', () async {
    final document = html.parse(r'''<style>
      @import "\22 Case.css\22 ";
      @font-face{font-family:Quoted;src:URL("fonts/Face.TTF")}
      p{background-image:URL("images/\43 over.PNG")}
      q{background-image:URL("images/percent\25 2520.PNG")}
      .remote{background-image:url("\68 ttps://invalid.example/image.png")}
    </style><p>Text</p>''');
    final cssReads = <String>[];
    final resources = <String>[];
    final fonts = await EpubStyleResolver(
      readCss: (path) async {
        cssReads.add(path);
        return '';
      },
      readResource: (path) async {
        resources.add(path);
        return path.endsWith('.TTF')
            ? (bytes: containerFont(), mimeType: 'font/ttf')
            : (bytes: Uint8List.fromList([1, 2, 3]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(cssReads, ['OPS/"Case.css"']);
    expect(resources, [
      'OPS/fonts/Face.TTF',
      'OPS/images/Cover.PNG',
      'OPS/images/percent%20.PNG',
    ]);
    expect(fonts, hasLength(1));
    expect(document.body!.text, 'Text');
  });
  test(
    'uppercase URL imports and image functions retain package-relative case',
    () async {
      final document = html.parse('''<style>
      @import URL("styles/Main.css");
      @import URL("https://invalid.example/remote.css");
    </style><p>Text</p>''');
      final cssReads = <String>[];
      final imageReads = <String>[];
      await EpubStyleResolver(
        readCss: (path) async {
          cssReads.add(path);
          return 'p{background-image:URL("images/Cover.PNG")}';
        },
        readResource: (path) async {
          imageReads.add(path);
          return (bytes: Uint8List.fromList([1, 2, 3]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(cssReads, ['OPS/styles/Main.css']);
      expect(imageReads, ['OPS/styles/images/Cover.PNG']);
      expect(document.querySelector('style')!.text, contains('data:image/png'));
      expect(document.body!.text, 'Text');
    },
  );
  test('background image query does not read probe or unsupported branch resources', () async {
    final document = html.parse('''<style>
      @supports (background-image:url(probe.png)) {p{background-image:url(real.png)}}
      @supports (background-image:linear-gradient(red, blue)) {p{background-image:url(bad.png)}}
    </style><p>Text</p>''');
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        reads.add(path);
        return (bytes: Uint8List.fromList([1, 2, 3]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/real.png']);
    expect(document.querySelector('style')!.text, contains('data:image/png'));
    expect(document.body!.text, 'Text');
  });
  test('list image feature queries do not read the probe resource', () async {
    final document = html.parse(
      '<style>@supports (list-style-image:url(probe.png)) {p{font-weight:bold}} @supports (list-style-position:inside outside){p{background-image:url(bad.png)}}</style><p>Body</p>',
    );
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        reads.add(path);
        return null;
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, isEmpty);
    expect(
      document.querySelector('style')!.text,
      contains('font-weight: bold'),
    );
    expect(document.body!.text, 'Body');
  });
  test('supports boundaries preserve quoted blocks, nested tokens and rules after no-block headers', () async {
    for (final source in [
      '@supports (font-family:"A { B }; or(") {p{background-image:url(good.png)}}',
      '@supports (--Token: {x:(y[z])}) {p{background-image:url(bad.png)}} p{background-image:url(good.png)}',
      '@supports (font-weight:bold); p{font-weight:700.0;background-image:url(good.png)}',
    ]) {
      final document = html.parse('<style>$source</style><p>Body</p>');
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/good.png'], reason: source);
    }
  });
  test('unterminated supports header consumes its remaining component without exposing resources', () async {
    final document = html.parse(
      '<style>p{background-image:url(before.png)} @supports (font-weight:bold {p{background-image:url(bad.png)}}</style><p>Body</p>',
    );
    final reads = <String>[];
    await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        reads.add(path);
        return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(reads, ['OPS/before.png']);
    expect(document.body!.text, 'Body');
  });
  test('supports conditions gate resources before cleanup and do not promote nested imports', () async {
    final document = html.parse(
      '<link rel="stylesheet" href="main.css"><p>Body</p>',
    );
    final cssReads = <String>[];
    final reads = <String>[];
    final font = containerFont();
    final fonts = await EpubStyleResolver(
      readCss: (path) async {
        cssReads.add(path);
        return '''@supports (font-weight:700.0) and (background-size:contain) {
          @import "illegal.css";
          @media screen {
            @font-face {font-family:Good;src:url(fonts/good.ttf)}
            p{font-family:Good;background-image:url(images/good.png)}
          }
        }
        @supports not (font-weight:450.0) {p{background-image:url(images/fallback.png)}}
        @supports (font-weight:450) {p{background-image:url(images/bad.png)} @font-face{font-family:Bad;src:url(fonts/bad.ttf)}}
        @supports not (display:grid) {p{background-image:url(images/unknown.png)}}
        @supports (background-attachment:fixed) {p{background-image:url(images/fixed.png)}}
        @media print {@supports (font-weight:bold) {p{background-image:url(images/print.png)}}}''';
      },
      readResource: (path) async {
        reads.add(path);
        return path.endsWith('.ttf')
            ? (bytes: font, mimeType: 'font/ttf')
            : (bytes: Uint8List.fromList([1, 2]), mimeType: 'image/png');
      },
    ).resolve(document, 'OPS/body.xhtml');
    expect(cssReads, ['OPS/main.css']);
    expect(reads, [
      'OPS/fonts/good.ttf',
      'OPS/images/good.png',
      'OPS/images/fallback.png',
    ]);
    expect(fonts, hasLength(1));
    final printed = document.querySelector('style')!.text;
    expect(printed, contains('FbooksEpub_'));
    expect(printed, isNot(contains('@supports')));
    expect(printed, isNot(contains('bad.png')));
    expect(printed, isNot(contains('illegal.css')));
    expect(document.body!.text, 'Body');
  });
  test('malformed supports headers isolate resources while later rules still work', () async {
    for (final header in [
      '(font-weight:bold) junk',
      '(font-weight:bold) and',
      '(font-weight:bold;)',
      'not(font-weight:450)',
      '(font-weight:bold)or(font-style:italic)',
    ]) {
      final document = html.parse(
        '<style>@supports $header {p{background-image:url(bad.png)}} p{background-image:url(good.png)}</style><p>Body</p>',
      );
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(reads, ['OPS/good.png'], reason: header);
    }
  });
  test(
    'matching nested media expands in place and inactive resources stay unread',
    () async {
      final document = html.parse(
        '<link rel="stylesheet" media="print, only screen" href="styles/main.css"><p>Body</p>',
      );
      final cssReads = <String>[];
      final reads = <String>[];
      final fonts = await EpubStyleResolver(
        readCss: (path) async {
          cssReads.add(path);
          if (path.endsWith('base.css')) {
            return '@counter-style Base {system:cyclic;symbols:"base";}';
          }
          return '''@import "base.css" not print;
          @counter-style Named {system:cyclic;symbols:"first";}
          @media screen {
            @import "illegal.css";
            @media all {
              @counter-style Named {system:cyclic;symbols:"last";suffix:")";}
              p{background-image:url(../images/good.png)}
            }
          }
          @media print {p{background-image:url(../images/bad.png)} @font-face{font-family:Bad;src:url(../fonts/bad.ttf)}}
          @media screen and (width:1px) {p{background-image:url(../images/unknown.png)}}
          @supports (display:grid) {p{background-image:url(../images/unsupported.png)}}''';
        },
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1, 2]), mimeType: 'image/png');
        },
      ).resolve(document, 'OPS/body.xhtml');
      expect(cssReads, ['OPS/styles/main.css', 'OPS/styles/base.css']);
      expect(reads, ['OPS/images/good.png']);
      expect(fonts, isEmpty);
      final printed = document.querySelector('style')!.text;
      expect(printed, isNot(contains('@media')));
      expect(printed, isNot(contains('bad.png')));
      expect(printed, isNot(contains('illegal.css')));
      expect(printed, contains('data:image/png;base64,AQI='));
      expect(
        printed.lastIndexOf('last'),
        greaterThan(printed.indexOf('first')),
      );
    },
  );
  test('imported counter rules survive cleanup in order without reading image symbols', () async {
    final document = html.parse(
      '<link rel="stylesheet" href="main.css"><p>Body</p>',
    );
    final resources = <String>[];
    await EpubStyleResolver(
      readCss: (path) async => path.endsWith('main.css')
          ? '@import "base.css"; @counter-style Named {system:fixed;symbols:"new";suffix:")";} p{font-style:italic}'
          : '@counter-style Named {symbols:"old";} @counter-style Image {symbols:url(https://remote.test/image.png);fallback:decimal;}',
      readResource: (path) async {
        resources.add(path);
        return null;
      },
    ).resolve(document, 'OPS/body.xhtml');
    final printed = document.querySelector('style')!.text;
    expect(printed, contains('@counter-style Named'));
    expect(printed.indexOf('old'), lessThan(printed.indexOf('new')));
    expect(printed, isNot(contains('remote.test')));
    expect(printed, isNot(contains('fbooks-counter-style')));
    expect(resources, isEmpty);
    expect(document.body!.text, 'Body');
  });
  test(
    'CSS cleanup preserves authored RGBA hex tokens before semantic projection',
    () async {
      final document = html.parse(
        '<link rel="stylesheet" href="style.css"><p style="border-color:#1234">Text</p>',
      );
      await EpubStyleResolver(
        readCss: (_) async =>
            'p{background-color:#1122;border-color:#11223344;color:#ffff}',
        readResource: (_) async => null,
      ).resolve(document, 'OPS/body.xhtml');
      final sheet = document.querySelector('style')!.text;
      expect(sheet, contains('#1122'));
      expect(sheet, contains('#11223344'));
      expect(sheet, contains('#ffff'));
      expect(
        document.querySelector('p')!.attributes['style'],
        contains('#1234'),
      );
      expect(document.body!.text, 'Text');
    },
  );

  test(
    'list image resolves a packaged WebP relative to its stylesheet',
    () async {
      final document = html.parse(
        '<link rel="stylesheet" href="styles/list.css"><ol><li>正文</li></ol>',
      );
      final reads = <String>[];
      await EpubStyleResolver(
        readCss: (_) async => 'ol{list-style-image:url(../images/marker.webp)}',
        readResource: (path) async {
          reads.add(path);
          return (bytes: Uint8List.fromList([1, 2]), mimeType: 'image/webp');
        },
      ).resolve(document, 'OPS/chapter.xhtml');
      expect(reads, ['OPS/images/marker.webp']);
      expect(
        document.querySelector('style')!.text,
        contains('data:image/webp;base64,AQI='),
      );
      expect(document.body!.text, '正文');
    },
  );

  test('malformed optional CSS preserves readable body content', () async {
    for (final source in [
      'p { color:',
      '@import url(',
      '@font-face {font-family:broken;src:url("',
      'p{font:???}',
    ]) {
      final document = html.parse('<style></style><p>Readable source</p>');
      document.querySelector('style')!.text = source;
      await EpubStyleResolver(
        readCss: (_) async => null,
        readResource: (_) async => null,
      ).resolve(document, 'OPS/body.xhtml');
      expect(document.body!.text, 'Readable source');
    }
  });

  test('imports nested CSS relative to each sheet, handles cycles and preserves cascade order', () async {
    final reads = <String>[];
    final document = html.parse(
      '<head><style>p { color: red }</style><link rel="stylesheet" href="styles/main.css"><style>p { color: blue }</style></head><body><p>正文</p></body>',
    );
    final css = {
      'OPS/styles/main.css':
          '@import "nested/other.css"; p { font-style: italic }',
      'OPS/styles/nested/other.css': '@import "../main.css"; p { font-weight: bold; background-image: url("../../images/pic.png") }',
    };
    final resolver = EpubStyleResolver(
      readCss: (path) async {
        reads.add(path);
        return css[path];
      },
      readResource: (path) async => path == 'OPS/images/pic.png'
          ? (bytes: Uint8List.fromList([1, 2]), mimeType: 'image/png')
          : null,
    );
    expect(await resolver.resolve(document, 'OPS/body.xhtml'), isEmpty);
    final styles = document.querySelectorAll('style');
    expect(styles, hasLength(3));
    expect(styles.first.text, contains('#f00'));
    expect(styles.last.text, contains('#00f'));
    expect(
      styles[1].text.indexOf('font-weight'),
      lessThan(styles[1].text.indexOf('font-style')),
    );
    expect(styles[1].text, contains('data:image/png;base64,AQI='));
    expect(styles[1].text, isNot(contains('@import')));
    expect(reads, ['OPS/styles/main.css', 'OPS/styles/nested/other.css']);
  });

  test('fonts use fallback sources, content-scoped names, variants and both family and shorthand declarations', () async {
    final font = containerFont();
    final italic = Uint8List.fromList(font)..[font.length - 1] = 1;
    final document = html.parse(
      '''<head><style>
      @media only screen {
      @font-face { font-family: "Book Face"; src: local("Other"), url("missing.ttf"), url("fonts/book.ttf"); }
      @font-face { font-family: "Book Face"; src: url("fonts/duplicate.ttf"); font-weight: bold; }
      @font-face { font-family: "Book Face"; src: url("fonts/italic.ttf"); font-style: italic; }
      p { font-family: "Book Face", serif; }
      em { font: italic 18px/1.7 Book Face, serif; }
      }
      </style></head><body><p style="font-family:'Book Face';background-image:url(images/a.png)">正文</p></body>''',
    );
    final resolver = EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (path) async {
        if (path.endsWith('italic.ttf')) {
          return (bytes: italic, mimeType: 'font/ttf');
        }
        if (path.endsWith('book.ttf') || path.endsWith('duplicate.ttf')) {
          return (bytes: font, mimeType: 'font/ttf');
        }
        if (path.endsWith('a.png')) {
          return (bytes: Uint8List.fromList([1]), mimeType: 'image/png');
        }
        return null;
      },
    );
    final fonts = await resolver.resolve(document, 'OPS/body.xhtml');
    expect(fonts, hasLength(1));
    expect(fonts.single.faces, hasLength(2));
    expect(fonts.single.family, startsWith('FbooksEpub_'));
    final css = document.querySelector('style')!.text;
    expect(css, isNot(contains('@font-face')));
    expect(css, isNot(contains('Book Face')));
    expect(RegExp(fonts.single.family).allMatches(css), hasLength(2));
    expect(css, contains('18px'));
    expect(css, contains('serif'));
    final inline = document.querySelector('p')!.attributes['style']!;
    expect(inline, contains(fonts.single.family));
    expect(inline, contains('data:image/png;base64,AQ=='));
  });

  test('missing, corrupt and remote resources degrade while readable CSS remains', () async {
    final cssReads = <String>[];
    final resourceReads = <String>[];
    final document = html.parse(
      '''<head><link rel="stylesheet" href="https://example.com/no.css"><style>
      @import "absent.css";
      @import "https://example.com/remote.css";
      @font-face {font-family: Bad;src:url(broken.ttf)}
      p {font-family:Bad,serif;color:green;background-image:url(https://example.com/image.png)}
      em {background-image:url(absent.png);font-style:italic}
      </style></head><body><p>正文</p></body>''',
    );
    final resolver = EpubStyleResolver(
      readCss: (path) async {
        cssReads.add(path);
        return null;
      },
      readResource: (path) async {
        resourceReads.add(path);
        return path.endsWith('.ttf')
            ? (bytes: Uint8List.fromList([1]), mimeType: 'font/ttf')
            : null;
      },
    );
    expect(await resolver.resolve(document, 'OPS/body.xhtml'), isEmpty);
    expect(cssReads, ['OPS/absent.css']);
    expect(resourceReads, ['OPS/broken.ttf', 'OPS/absent.png']);
    final css = document.querySelector('style')!.text;
    expect(css, contains('#008000'));
    expect(css, contains('italic'));
    expect(css, isNot(contains('background-image')));
    expect(css, isNot(contains('https:')));
  });

  test(
    'optional resource read failures retain body text and remaining styles',
    () async {
      final document = html.parse(
        '<style>@import "bad.css";p{color:red;background-image:url(bad.png)}</style><p>text</p>',
      );
      final resolver = EpubStyleResolver(
        readCss: (_) async => throw StateError('read'),
        readResource: (_) async => throw StateError('read'),
      );
      expect(await resolver.resolve(document, 'OPS/body.xhtml'), isEmpty);
      expect(document.body!.text, 'text');
      expect(document.querySelector('style')!.text, contains('#f00'));
    },
  );

  test('only unconditional screen imports apply and import depth and CSS budget are bounded', () async {
    var reads = 0;
    final document = html.parse(
      '<style>@import "print.css" print; @import "conditional.css" screen and (max-width:1px);@import "0.css" screen;</style>',
    );
    final resolver = EpubStyleResolver(
      readCss: (path) async {
        reads++;
        final number = int.parse(path.split('/').last.split('.').first);
        return '@import "${number + 1}.css";p{color:red}';
      },
      readResource: (_) async => null,
    );
    await resolver.resolve(document, 'OPS/body.xhtml');
    expect(reads, EpubStyleResolver.maxImportDepth);
    expect(document.querySelector('style')!.text, isNot(contains('@import')));
    final large = html.parse(
      '<style>${' ' * (EpubStyleResolver.maxCssBytes + 1)}p{color:red}</style><p>text</p>',
    );
    await EpubStyleResolver(
      readCss: (_) async => null,
      readResource: (_) async => null,
    ).resolve(large, 'OPS/body.xhtml');
    expect(large.querySelector('style')!.text, isEmpty);
    expect(large.body!.text, 'text');
  });
}
