import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_counter_registry.dart';
import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_media.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  for (final source in [
    '',
    'all',
    'screen',
    'SCREEN',
    'only screen',
    'not print',
    'print, screen',
    'screen and (width:1px), screen',
  ]) {
    test(
      'screen media accepts $source',
      () => expect(flowCssMediaApplies(source), isTrue),
    );
  }
  for (final source in [
    'print',
    'only print',
    'not screen',
    'not all',
    '(width:1px)',
    'not screen and (width:1px)',
    'screen and (min-width:1px)',
    'screen and',
    'and screen',
    'screen {} p',
    ',',
  ]) {
    test(
      'screen media rejects unsupported or invalid $source',
      () => expect(flowCssMediaApplies(source), isFalse),
    );
  }
  test('nested groups retain counter identities, escaped descriptors and printed order', () {
    final sheet = parseFlowCssStyleSheet(r'''
      @import "base.css";
      @media screen {
        @counter-style N\61 med {system:cyclic;symbols:"A";suffix:")";}
        p{font-family:\41 rial; font-style:\69 talic; font:italic 12px/12pt Arial;}
        @media all {@counter-style Other {system:extends N\61 med;suffix:"]";}}
      }
      fbooks-counter-style-1 {color:red}
      @supports (display:grid) {@counter-style Hidden {symbols:"x";}}
    ''');
    final rules = flowCssScreenRules(sheet.topLevels).toList();
    expect(rules.whereType<FlowCssCounterStyleRule>().map((r) => r.name), [
      'Named',
      'Other',
    ]);
    expect(rules.whereType<css.RuleSet>().length, 4);
    final printer = FlowCssPrinter()..visitTree(sheet, pretty: true);
    expect(printer.toString(), contains('@counter-style Hidden'));
    expect(printer.toString(), isNot(contains('fbooks-css-identifier')));
    expect(
      flowCssScreenRules(parseFlowCssStyleSheet(printer.toString()).topLevels)
          .whereType<FlowCssCounterStyleRule>()
          .map((r) => r.name),
      ['Named', 'Other'],
    );
    final registry = FlowCounterRegistry([printer.toString()]);
    expect(registry.marker(1, 'Other'), 'A]');
    expect(registry.contains('Hidden'), isFalse);
  });
  test(
    'conditions intersect through nesting and preserve later definition order',
    () {
      final registry = FlowCounterRegistry([
        '''
      @counter-style Named {system:cyclic;symbols:"A";suffix:")";}
      @media print {@media screen {@counter-style Named {symbols:"bad";}}}
      @media screen {@media all {@counter-style Named {system:cyclic;symbols:"B";suffix:"]";}}}
      @media not screen and (width:1px) {@counter-style Named {symbols:"bad";}}
      @media not print {@counter-style Other {system:extends Named;prefix:"[";}}
    ''',
      ]);
      expect(registry.marker(1, 'Named'), 'B]');
      expect(registry.marker(1, 'Other'), '[B]');
    },
  );
  test('ordinary rules share screen conditions and media attribute lists', () {
    final document = html.parse('''<style media="print, only screen">
      p{color:red} @media screen {p{color:blue} @media all {p{font-style:italic}}}
      @media print {p{color:green}} @supports (display:grid) {p{color:green}}
      </style><p>Body</p>''');
    expect(
      resolveFlowCss(document, properties: {'color', 'font-style'})[document
          .querySelector('p')],
      {'color': '#00f', 'font-style': 'italic'},
    );
  });
  test('deep nesting is bounded without exposing inner rules', () {
    final source =
        '${List.filled(70, '@media screen {').join()}@counter-style Hidden {symbols:"a";}${List.filled(70, '}').join()}';
    expect(FlowCounterRegistry([source]).contains('Hidden'), isFalse);
  });
}
