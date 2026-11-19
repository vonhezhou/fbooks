import 'package:fbooks/application/reader/flow_css_declaration_support.dart';
import 'package:fbooks/application/reader/flow_css_supports.dart';
import 'package:fbooks/application/reader/flow_css_text_decoration.dart';
import 'package:fbooks/domain/reading/flow_text_decoration_line.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

bool applies(String source) => flowCssSupportsApplies(
  source,
  supportsDeclaration: flowCssDeclarationSupport,
);

void main() {
  test('line queries share the controlled line grammar', () {
    for (final value in [
      'none',
      'underline',
      'overline',
      'line-through',
      'underline overline line-through',
      'blink',
      'initial',
      'inherit',
      'unset',
      r'\75 nderline OVERLINE',
    ]) {
      expect(applies('(text-decoration-line:$value)'), isTrue, reason: value);
    }
    for (final value in [
      'none underline',
      'underline underline',
      'underline red',
      'underline wavy',
      '2px',
      'spelling-error',
      'revert',
      'var(--line)',
    ]) {
      expect(applies('(text-decoration-line:$value)'), isFalse, reason: value);
      expect(
        applies('not (text-decoration-line:$value)'),
        isTrue,
        reason: value,
      );
    }
  });

  test(
    'unassessed decoration and layout properties cannot become true by not',
    () {
      for (final property in [
        'text-decoration',
        'text-decoration-color',
        'text-decoration-style',
        'text-decoration-thickness',
        'display',
      ]) {
        expect(flowCssDeclarationSupport(property, 'anything'), isNull);
        expect(applies('not ($property:anything)'), isFalse);
      }
    },
  );

  test(
    'escaped line repair preserves condition boundaries and author identity',
    () {
      expect(
        applies(r'(text-decoration-line:\75 nderline) and (font-weight:700.0)'),
        isTrue,
      );
      expect(
        applies(
          r'(text-decoration-line:\75 nderline) or (text-decoration-line:fbooks-supports-line-1)',
        ),
        isTrue,
      );
      expect(applies('(text-decoration-line:fbooks-supports-line-1)'), isFalse);
      expect(
        applies(
          r'(text-decoration-line:\75 nderline) and (text-decoration-line:fbooks-supports-line-1)',
        ),
        isFalse,
      );
      expect(
        applies(r'not (text-decoration-line:\75 nderline \75 nderline)'),
        isTrue,
      );
      expect(
        applies(r'(text-decoration-line:\75 nderline)and(font-weight:bold)'),
        isFalse,
      );
      expect(applies(r'(text-decoration-line:\75 nderline) trailing'), isFalse);
      expect(applies(r'(text-decoration-line:"\75 nderline")'), isFalse);
      expect(
        applies(r'(text-decoration-line:\75 nderline !important)'),
        isTrue,
      );
    },
  );

  test(
    'matching groups retain propagation and invalid declaration recovery',
    () {
      final document = html.parse('''<style>
      @supports (text-decoration-line:underline overline) {
        div {text-decoration-line:underline}
        #a {text-decoration-line:overline;text-decoration-line:underline red}
      }
      @supports not (text-decoration-line:underline red) {
        #b {text-decoration-line:line-through}
      }
      @supports (text-decoration-line:none underline) {
        #a {text-decoration-line:line-through}
      }
      @supports not (text-decoration-color:anything) {
        #a {text-decoration-line:line-through}
      }
    </style><div><span id="a">Alpha</span><span id="b">Beta</span></div>''');
      final lines = resolveFlowCssTextDecorationLines(document);
      expect(lines[document.getElementById('a')], {
        FlowTextDecorationLine.underline,
        FlowTextDecorationLine.overline,
      });
      expect(lines[document.getElementById('b')], {
        FlowTextDecorationLine.underline,
        FlowTextDecorationLine.lineThrough,
      });
      expect(document.body!.text, 'AlphaBeta');
    },
  );
}
