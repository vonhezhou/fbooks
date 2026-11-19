import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_counter_registry.dart';
import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_media.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  test('supports and media intersect in source order for ordinary cascade', () {
    final document = html.parse('''<style>
      p{font-weight:normal;font-style:normal}
      @supports (font-weight:bold) {p{font-weight:bold}
        @media screen {@supports (font-style:italic){p{font-style:italic}}}}
      @media print {@supports (font-weight:bold){p{font-style:normal}}}
      @supports (font-weight:450) {p{font-weight:100}}
      @supports not (font-weight:450) {p{font-weight:700}}
      </style><p>Body</p>''');
    expect(
      resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      )[document.querySelector('p')],
      {'font-weight': '700', 'font-style': 'italic'},
    );
    expect(document.body!.text, 'Body');
  });
  test(
    'counter identities and ordering survive matching conditions and printing',
    () {
      final sheet = parseFlowCssStyleSheet(r'''
      @import "base.css";
      @counter-style Named {system:cyclic;symbols:"first";suffix:")";}
      @supports (font-weight:bold) {
        @import "illegal.css";
        @media screen {
          @counter-style N\61 med {system:cyclic;symbols:"last";suffix:"]";}
          @supports (padding-inline:2px 3px) {@counter-style Other {system:extends N\61 med;prefix:"[";}}
        }
      }
      @supports (font-weight:450) {@counter-style Named {system:cyclic;symbols:"bad";}}
    ''');
      final active = flowCssScreenRules(sheet.topLevels).toList();
      expect(active.whereType<css.ImportDirective>().map((r) => r.import), [
        'base.css',
      ]);
      expect(active.whereType<FlowCssCounterStyleRule>().map((r) => r.name), [
        'Named',
        'Named',
        'Other',
      ]);
      final printed = (FlowCssPrinter()..visitTree(sheet, pretty: true))
          .toString();
      final registry = FlowCounterRegistry([printed]);
      expect(registry.marker(1, 'Named'), 'last]');
      expect(registry.marker(1, 'Other'), '[last]');
      expect(printed, contains('@supports'));
      expect(printed, isNot(contains('fbooks-counter-style')));
      final cloned = (FlowCssPrinter()..visitTree(sheet.clone(), pretty: true))
          .toString();
      expect(FlowCounterRegistry([cloned]).marker(1, 'Other'), '[last]');
    },
  );
  test(
    'unassessed conditions remain ignored under not and true alternative',
    () {
      final sheet = parseFlowCssStyleSheet('''
      p{font-weight:normal}
      @supports (display:grid) {p{font-weight:bold}}
      @supports not (display:grid) {p{font-weight:bold}}
      @supports (font-style:italic) or (display:grid) {p{font-weight:bold}}
      @supports (font-family:"Missing family") {p{font-style:italic}}
    ''');
      final active = flowCssScreenRules(sheet.topLevels)
          .whereType<css.RuleSet>()
          .toList();
      expect(active, hasLength(2));
    },
  );
  test('malformed recovered headers never expose inner rules', () {
    for (final header in [
      '(font-weight:bold) junk',
      '(font-weight:bold) and',
      '(font-weight:bold;)',
      'not(font-weight:450)',
      '(font-weight:bold)or(font-style:italic)',
      '(font-weight:bold) and (font-style:italic) or (font-weight:bold)',
    ]) {
      final sheet = parseFlowCssStyleSheet(
        '@supports $header {p{font-weight:bold}}',
      );
      expect(
        flowCssScreenRules(sheet.topLevels).whereType<css.RuleSet>(),
        isEmpty,
        reason: header,
      );
    }
  });
  test('mixed condition depth shares the screen group budget', () {
    final opening = List.generate(
      66,
      (i) => i.isEven ? '@media screen {' : '@supports (font-weight:bold) {',
    ).join();
    final closing = '}' * 66;
    final source = '${opening}p{font-weight:bold}$closing';
    expect(
      flowCssScreenRules(parseFlowCssStyleSheet(source).topLevels)
          .whereType<css.RuleSet>(),
      isEmpty,
    );
  });
}
