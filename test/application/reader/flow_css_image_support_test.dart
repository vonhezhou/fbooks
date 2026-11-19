import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_css_background.dart';
import 'package:fbooks/application/reader/flow_css_declaration_support.dart';
import 'package:fbooks/application/reader/flow_css_image_value.dart';
import 'package:fbooks/application/reader/flow_css_presentation_value.dart';
import 'package:fbooks/application/reader/flow_css_supports.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_printer.dart';
import 'package:csslib/visitor.dart' as css;
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

bool applies(String source) => flowCssSupportsApplies(
  source,
  supportsDeclaration: flowCssDeclarationSupport,
);

void main() {
  test(
    'decoded URI and import identities survive printing and cloning once',
    () {
      final sheet = parseFlowCssStyleSheet(
        r'''@import "\22 Case.css\22 " screen;
      p{background-image:url("\22 Cover\22 .png")}
      q{background-image:url("dir\\cover.png")}''',
      );
      expect(
        sheet.topLevels.whereType<css.ImportDirective>().single.import,
        '"Case.css"',
      );
      final rules = sheet.topLevels.whereType<css.RuleSet>().toList();
      String reference(css.RuleSet rule) =>
          ((rule.declarationGroup.declarations.single as css.Declaration)
                      .expression
                  as css.Expressions)
              .expressions
              .whereType<css.UriTerm>()
              .single
              .text;
      expect(reference(rules.first), '"Cover".png');
      expect(reference(rules.last), r'dir\cover.png');
      String printSheet(css.StyleSheet value) =>
          (FlowCssPrinter()..visitTree(value)).toString();
      final printed = printSheet(sheet);
      expect(printSheet(sheet.clone()), printed);
      expect(printSheet(parseFlowCssStyleSheet(printed)), printed);
      final document = html.parse('<style>$printed</style><p>Text</p>');
      final reads = <String>[];
      expect(
        resolveFlowCssBackgrounds(
          document,
          resolveImage: (value) {
            reads.add(value);
            return Uint8List.fromList([1, 2, 3]);
          },
        ),
        hasLength(1),
      );
      expect(reads, ['"Cover".png']);
    },
  );
  test(
    'single image syntax is independent of resource format and availability',
    () {
      for (final value in [
        'none',
        'initial',
        'inherit',
        'unset',
        'url(missing.png)',
        'URL("cover.png")',
        r'\55 RL(cover.png)',
        'url()',
        'url("images/a)b.png")',
        'url("https://invalid.example/cover.png")',
        'url("file:///tmp/cover.png")',
        'url("data:image/svg+xml;base64,PHN2Zy8+")',
      ]) {
        expect(applies('(background-image:$value)'), isTrue, reason: value);
      }
      expect(applies('(background-image:url(missing.png) !important)'), isTrue);
    },
  );

  test('unsupported image functions, layers and mixed values are false', () {
    for (final value in [
      'linear-gradient(red, blue)',
      'image-set(url(a.png) 1x)',
      'url(a.png),url(b.png)',
      'none url(a.png)',
      'url(a.png) trailing',
      'revert',
      'var(--image)',
    ]) {
      expect(applies('(background-image:$value)'), isFalse, reason: value);
      expect(applies('not (background-image:$value)'), isTrue, reason: value);
    }
  });

  test('malformed image condition cannot become true through negation', () {
    for (final source in [
      '(background-image:url("broken.png))',
      '(background-image:url(a.png)',
      '(background-image:url(a.png)) trailing',
    ]) {
      expect(applies(source), isFalse);
      expect(applies('not $source'), isFalse);
    }
  });

  test('URL normalization preserves strings, comments, file identity and later masks', () {
    const source = r'''/* URL(ignored.png) */ x {
      background-image:\55 RL("Case/URL(Cover.PNG)");
      font-family:"URL(kept)";
      width:1URL(unit);
      --hash:#URL(hash);
      --at:@URL(at);
    }''';
    expect(
      normalizeFlowCssImageFunctions(source),
      source.replaceFirst(r'\55 RL(', 'url('),
    );
    const damaged = 'x{font-family:"broken\n;background-image:URL(Case.png)}';
    expect(
      normalizeFlowCssImageFunctions(damaged),
      damaged.replaceFirst('URL(', 'url('),
    );
    expect(
      applies(r'(background-image:\55 RL(probe.png)) and (font-weight:700.0)'),
      isTrue,
    );
    expect(
      applies(r'(background-image:\55 RL(probe.png))and(font-weight:700.0)'),
      isFalse,
    );
  });

  test('background and list references share exact full-match extraction', () {
    for (final (source, expected) in [
      ('url(cover.png)', 'cover.png'),
      (' URL("a)b.png") ', 'a)b.png'),
      ("url('图片.png')", '图片.png'),
      ('url()', ''),
      ('url(a.png) url(b.png)', null),
      ('linear-gradient(red, blue)', null),
    ]) {
      expect(parseFlowCssImageReference(source), expected);
      expect(parseFlowCssListImageReference(source), expected);
    }
  });

  test(
    'uppercase URL and existing background shorthand use the shared reference',
    () {
      final document = html.parse(
        '''<p style="background-image:URL(image.png)">Alpha</p>
      <p style="background:URL(image.png) center/contain no-repeat">Beta</p>''',
      );
      final reads = <String>[];
      final backgrounds = resolveFlowCssBackgrounds(
        document,
        resolveImage: (reference) {
          reads.add(reference);
          return Uint8List.fromList([1, 2, 3]);
        },
      );
      expect(backgrounds, hasLength(2));
      expect(reads, ['image.png']);
      expect(backgrounds.values.last.size, 'contain');
    },
  );

  test('feature probe never reaches the actual image resolver', () {
    final document = html.parse('''<style>
      @supports (background-image:url(probe.png)) {p{background-image:url(real.png)}}
      @supports (background-image:linear-gradient(red, blue)) {p{background-image:url(bad.png)}}
    </style><p>Text</p>''');
    final reads = <String>[];
    expect(
      resolveFlowCssBackgrounds(
        document,
        resolveImage: (reference) {
          reads.add(reference);
          return Uint8List.fromList([1, 2, 3]);
        },
      ),
      hasLength(1),
    );
    expect(reads, ['real.png']);
    expect(document.body!.text, 'Text');
  });
}
