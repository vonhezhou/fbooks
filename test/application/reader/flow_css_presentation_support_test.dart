import 'package:fbooks/application/reader/flow_counter_registry.dart';
import 'package:fbooks/application/reader/flow_css_declaration_support.dart';
import 'package:fbooks/application/reader/flow_css_direction.dart';
import 'package:fbooks/application/reader/flow_css_presentation_value.dart';
import 'package:fbooks/application/reader/flow_css_supports.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

bool applies(String source) => flowCssSupportsApplies(
  source,
  supportsDeclaration: flowCssDeclarationSupport,
);

void main() {
  for (final (property, valid, invalid)
      in <(String, List<String>, List<String>)>[
        (
          'direction',
          ['ltr', 'rtl', 'inherit', 'initial', 'unset'],
          ['auto', 'sideways', 'rtl ltr'],
        ),
        (
          'text-align',
          [
            'left',
            'right',
            'start',
            'end',
            'center',
            'justify',
            'initial',
            'inherit',
            'unset',
          ],
          ['match-parent', 'justify-all', '10px', 'left right'],
        ),
        (
          'vertical-align',
          [
            'top',
            'middle',
            'bottom',
            'baseline',
            'sub',
            'super',
            'initial',
            'inherit',
            'unset',
          ],
          ['text-top', '10px', '50%', 'top bottom'],
        ),
        (
          'list-style-position',
          ['inside', 'outside', 'initial', 'inherit', 'unset'],
          ['none', 'left', 'inside outside'],
        ),
        (
          'list-style-type',
          [
            'disc',
            'none',
            'cjk-ideographic',
            'Named',
            'initial',
            'inherit',
            'unset',
          ],
          [
            'var(--type)',
            'revert',
            'default',
            'decimal circle',
            '"not-a-string"',
          ],
        ),
      ]) {
    test('$property uses actual controlled presentation values', () {
      for (final value in valid) {
        expect(applies('($property:$value)'), isTrue, reason: value);
      }
      for (final value in invalid) {
        expect(applies('($property:$value)'), isFalse, reason: value);
      }
    });
  }
  test('list image and shorthand queries only validate syntax without loading resources', () {
    for (final value in [
      'none',
      'url(missing.png)',
      'url("https://remote.test/probe.png")',
      'url("")',
      'inherit',
    ]) {
      expect(applies('(list-style-image:$value)'), isTrue, reason: value);
    }
    for (final value in [
      'linear-gradient(red,blue)',
      'url(a.png) url(b.png)',
      'none url(a.png)',
    ]) {
      expect(applies('(list-style-image:$value)'), isFalse, reason: value);
    }
    for (final value in [
      'inside Named url(a.png)',
      'none none',
      'outside decimal',
      'initial',
    ]) {
      expect(applies('(list-style:$value)'), isTrue, reason: value);
    }
    for (final value in [
      'inside outside',
      'decimal lower-roman',
      'none none none',
      'inherit inside',
    ]) {
      expect(applies('(list-style:$value)'), isFalse, reason: value);
    }
  });
  test('counter style name queries preserve identity without a registry lookup cycle', () {
    expect(parseFlowCounterStyleName(r'N\61 med'), 'Named');
    expect(parseFlowCounterStyleName('DECIMAL'), 'decimal');
    expect(parseFlowCounterStyleName('Named'), 'Named');
    expect(parseFlowCounterStyleName('named'), 'named');
    for (final name in ['initial', 'revert', 'default', 'none']) {
      expect(parseFlowCounterStyleName(name), isNull);
    }
    final registry = FlowCounterRegistry([
      '''@supports (list-style-type:Named) {
      @counter-style Named {system:cyclic;symbols:"yes";suffix:")";}}
      @supports (list-style-type:"string") {@counter-style Named {symbols:"bad";}}''',
    ]);
    expect(registry.marker(1, 'Named'), 'yes)');
  });
  test('image reference extraction remains identical for the adapter', () {
    expect(parseFlowCssListImageReference(' URL(" a)b.png ") '), 'a)b.png');
    expect(parseFlowCssListImageReference('url("")'), '');
    expect(parseFlowCssListImageReference('url(a.png) trailing'), isNull);
    expect(parseFlowCssListImageReference('none'), isNull);
  });
  test('direction feature decisions match actual inheritance and invalid-value recovery', () {
    for (final (value, expected) in [
      ('ltr', false),
      ('rtl', true),
      ('initial', false),
      ('inherit', true),
      ('unset', true),
      ('sideways', true),
    ]) {
      final document = html.parse(
        '<div dir="rtl"><p style="direction:rtl;direction:$value">Body</p></div>',
      );
      expect(
        FlowCssDirection(document)
            .rightToLeft(document.querySelector('p')!, rootRightToLeft: false),
        expected,
        reason: value,
      );
    }
  });
  test('presentation conditions apply real block alignment and preserve old canonical text', () {
    const body = '<p>Alpha</p>';
    final full = parseFlowHtml(
      '''<style>@supports (text-align:end) and (direction:rtl) {
      p{direction:rtl;text-align:end;font-weight:bold}}
      @supports (vertical-align:10px){p{text-align:left}}</style>$body''',
      preserveBlockStyles: true,
    );
    final p = full.blocks.single;
    expect(p.alignment, FlowBlockAlignment.end);
    expect(p.rightToLeft, isTrue);
    expect(p.fontWeight, 700);
    final old = parseFlowHtml(body);
    expect(
      FlowTextIndex.normalize(full.text),
      FlowTextIndex.normalize(old.text),
    );
  });
}
