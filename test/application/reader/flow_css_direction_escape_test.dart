import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_declaration_support.dart';
import 'package:fbooks/application/reader/flow_css_direction.dart';
import 'package:fbooks/application/reader/flow_css_presentation_value.dart';
import 'package:fbooks/application/reader/flow_css_printer.dart';
import 'package:fbooks/application/reader/flow_css_supports.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  test(
    'direction keywords decode once through queries cloning and physical edges',
    () {
      for (final (source, keyword, rtl) in [
        (r'\72 tl', 'rtl', true),
        (r'\000052 TL', 'rtl', true),
        (r'\72\74\6c', 'rtl', true),
        (r'/**/\72 tl/**/', 'rtl', true),
        (' \tRTL\r\n', 'rtl', true),
        (r'\6c tr', 'ltr', false),
        (r'\69 nitial', 'initial', false),
        (r'\69 nherit', 'inherit', true),
        (r'\75 nset', 'unset', true),
      ]) {
        expect(expandFlowCssPresentationDeclarations('direction', source), {
          'direction': keyword,
        }, reason: source);
        expect(
          flowCssDeclarationSupport('direction', source),
          isTrue,
          reason: source,
        );
        expect(
          flowCssSupportsApplies(
            '(direction:$source)',
            supportsDeclaration: flowCssDeclarationSupport,
          ),
          isTrue,
          reason: source,
        );
        final sheet = parseFlowCssStyleSheet(
          'p{direction:ltr;direction:$source}',
        );
        final texts = <String>['p{direction:ltr;direction:$source}'];
        for (final tree in [sheet, sheet.clone()]) {
          final printer = FlowCssPrinter();
          tree.visit(printer);
          texts.add(printer.toString());
        }
        for (final text in texts) {
          final document = html.parse(
            '<style>$text</style><div dir="rtl"><p dir="ltr">Text</p></div>',
          );
          final element = document.querySelector('p')!;
          final directions = FlowCssDirection(document);
          expect(
            directions.rightToLeft(element, rootRightToLeft: false),
            rtl,
            reason: text,
          );
          expect(
            directions.rightToLeft(element, rootRightToLeft: true),
            rtl,
            reason: text,
          );
          expect(
            directions.physicalProperty(
              element,
              'padding-inline-start',
              rootRightToLeft: false,
            ),
            rtl ? 'padding-right' : 'padding-left',
          );
        }
      }
    },
  );

  test('direction keyword boundaries reject extra tokens without trimming decoded spaces', () {
    for (final value in [
      r'\\72 tl',
      r'rtl\20',
      r'\72\20 tl',
      r'\72 tl\0',
      r'rtl\a0',
      'rtl\u00a0',
      '\u00a0rtl',
      'rtl ltr',
      'r/**/tl',
      '"rtl"',
      'sideways',
      'rtl\u000b',
    ]) {
      expect(
        expandFlowCssPresentationDeclarations('direction', value),
        isEmpty,
        reason: value,
      );
      expect(
        flowCssDeclarationSupport('direction', value),
        isFalse,
        reason: value,
      );
      expect(
        flowCssSupportsApplies(
          '(direction:$value)',
          supportsDeclaration: flowCssDeclarationSupport,
        ),
        isFalse,
        reason: value,
      );
      final document = html.parse(
        '<div dir="rtl"><p style="direction:ltr;direction:$value">Text</p></div>',
      );
      expect(
        FlowCssDirection(document)
            .rightToLeft(document.querySelector('p')!, rootRightToLeft: true),
        isFalse,
        reason: value,
      );
    }
  });
}
