import 'package:fbooks/application/reader/flow_css_declaration_support.dart';
import 'package:fbooks/application/reader/flow_css_empty_cells.dart';
import 'package:fbooks/application/reader/flow_css_font_style.dart';
import 'package:fbooks/application/reader/flow_css_supports.dart';
import 'package:fbooks/application/reader/flow_css_table_border_model.dart';
import 'package:fbooks/application/reader/flow_css_table_spacing.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  for (final (property, valid, invalid)
      in <(String, List<String>, List<String>)>[
        (
          'font-weight',
          [
            'normal',
            'bold',
            'bolder',
            'lighter',
            '100',
            '900',
            'initial',
            'inherit',
            'unset',
          ],
          ['0', '450', '1000', 'NaN', 'var(--weight)', 'bold normal'],
        ),
        (
          'font-style',
          [
            'normal',
            'italic',
            'oblique',
            r'\69 talic',
            'initial',
            'inherit',
            'unset',
          ],
          [
            'oblique 20deg',
            'small-caps',
            'italic normal',
            'italic; font-style:normal',
          ],
        ),
        (
          'font-family',
          [
            'Arial, serif',
            '"inherit"',
            '"A,B",monospace',
            'initial',
            'inherit',
            'unset',
          ],
          ['Arial,', 'serif Arial', 'inherit,Arial', 'var(--family)', ''],
        ),
        (
          'border-collapse',
          [
            'separate',
            'collapse',
            r'\63 ollapse',
            'initial',
            'inherit',
            'unset',
          ],
          ['none', 'collapse separate', 'var(--border)'],
        ),
        (
          'empty-cells',
          ['show', 'hide', r'\68 ide', 'initial', 'inherit', 'unset'],
          ['none', 'hide show', 'var(--empty)'],
        ),
        (
          'border-spacing',
          [
            '0',
            '1em 2rem',
            '3pt 4mm',
            '2px/**/3px',
            'initial',
            'inherit',
            'unset',
          ],
          ['-1px', '1%', '1px 2px 3px', '3', 'calc(1px + 2px)', 'var(--space)'],
        ),
      ]) {
    test(
      '$property accepts controlled values and rejects unsupported values',
      () {
        for (final value in valid) {
          expect(
            flowCssDeclarationSupport(property.toUpperCase(), value),
            isTrue,
            reason: value,
          );
        }
        for (final value in invalid) {
          expect(
            flowCssDeclarationSupport(property, value),
            isFalse,
            reason: value,
          );
        }
      },
    );
  }
  test(
    'unassessed declarations remain distinct from confirmed invalid values',
    () {
      for (final property in [
        'font-stretch',
        'display',
        'unknown-property',
        '--Token',
      ]) {
        expect(flowCssDeclarationSupport(property, 'initial'), isNull);
        expect(
          flowCssSupportsApplies(
            'not ($property:initial)',
            supportsDeclaration: flowCssDeclarationSupport,
          ),
          isFalse,
        );
      }
      expect(
        flowCssSupportsApplies(
          'not (font-weight:450)',
          supportsDeclaration: flowCssDeclarationSupport,
        ),
        isTrue,
      );
      expect(
        flowCssSupportsApplies(
          '(font-style:italic) or (display:grid)',
          supportsDeclaration: flowCssDeclarationSupport,
        ),
        isFalse,
      );
      expect(
        flowCssSupportsApplies(
          '(font-weight:bold !important) and (border-collapse:collapse)',
          supportsDeclaration: flowCssDeclarationSupport,
        ),
        isTrue,
      );
      expect(
        flowCssSupportsApplies(
          '(font-weight:700.0)',
          supportsDeclaration: flowCssDeclarationSupport,
        ),
        isTrue,
      );
      expect(
        flowCssSupportsApplies(
          'not (font-weight:450.0)',
          supportsDeclaration: flowCssDeclarationSupport,
        ),
        isTrue,
      );
      expect(
        flowCssSupportsApplies(
          '(fbooks-supports-weight-1:bold) or (font-weight:bold)',
          supportsDeclaration: flowCssDeclarationSupport,
        ),
        isFalse,
      );
    },
  );
  test('font-style decisions agree with actual cascade and invalid-value recovery', () {
    for (final (value, expected) in [
      ('normal', FlowFontStyle.normal),
      ('italic', FlowFontStyle.italic),
      ('oblique', FlowFontStyle.italic),
      ('initial', FlowFontStyle.normal),
      ('inherit', FlowFontStyle.italic),
      ('unset', FlowFontStyle.italic),
      ('oblique 20deg', FlowFontStyle.italic),
    ]) {
      final document = html.parse(
        '<div style="font-style:italic"><p style="font-style:italic;font-style:$value">Body</p></div>',
      );
      expect(
        resolveFlowCssFontStyles(document)[document.querySelector('p')],
        expected,
        reason: value,
      );
    }
  });
  test('table keyword decisions agree with UA, inheritance and invalid-value recovery', () {
    for (final (value, collapsed) in [
      ('separate', false),
      ('initial', false),
      ('inherit', true),
      ('unset', true),
      ('collapse separate', true),
    ]) {
      final document = html.parse(
        '<div style="border-collapse:collapse"><table style="border-collapse:collapse;border-collapse:$value"><tr><td>A</td></tr></table></div>',
      );
      expect(
        resolveFlowCssTableBorderModels(document)[document.querySelector(
          'table',
        )],
        collapsed,
        reason: value,
      );
    }
    for (final (value, hidden) in [
      ('show', false),
      ('initial', false),
      ('inherit', true),
      ('unset', true),
      ('hide show', true),
    ]) {
      final document = html.parse(
        '<div style="empty-cells:hide"><table><tr><td style="empty-cells:hide;empty-cells:$value"></td></tr></table></div>',
      );
      expect(
        resolveFlowCssEmptyCells(document)[document.querySelector('td')],
        hidden,
        reason: value,
      );
    }
  });
  test('spacing decisions agree with relative lengths, inheritance and invalid-value recovery', () {
    for (final (value, horizontal, unit) in [
      ('1em 2rem', 1.0, FlowLengthUnit.em),
      ('initial', 0.0, FlowLengthUnit.pixels),
      ('inherit', 9.0, FlowLengthUnit.pixels),
      ('unset', 9.0, FlowLengthUnit.pixels),
      ('-1px', 7.0, FlowLengthUnit.pixels),
      ('1%', 7.0, FlowLengthUnit.pixels),
    ]) {
      final document = html.parse(
        '<div style="border-spacing:9px"><table style="border-spacing:7px;border-spacing:$value"><tr><td>A</td></tr></table></div>',
      );
      final result = resolveFlowCssTableSpacing(
        document,
      )[document.querySelector('table')]!;
      expect(
        (result.horizontal.value, result.horizontal.unit),
        (horizontal, unit),
        reason: value,
      );
    }
  });
}
