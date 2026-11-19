import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  test(
    'counter rules retain names, declarations, order and clone identity',
    () {
      final sheet = parseFlowCssStyleSheet('''
      @counter-style Letters {system: alphabetic; symbols: "α" "β"; suffix: ") ";}
      p {color:red}
      @COUNTER-STYLE --章节 {system:fixed; symbols:"甲" "乙";}
    ''');
      expect(sheet.topLevels, hasLength(3));
      final rules = sheet.topLevels
          .whereType<FlowCssCounterStyleRule>()
          .toList();
      expect(rules.map((rule) => rule.name), ['Letters', '--章节']);
      expect(rules.first.clone().name, 'Letters');
      final printer = FlowCssPrinter()..visitTree(sheet, pretty: true);
      final printed = printer.toString();
      expect(printed, contains('@counter-style Letters'));
      expect(printed, contains('@counter-style --章节'));
      expect(printed, isNot(contains('fbooks-counter-style')));
      final reparsed = parseFlowCssStyleSheet(printed);
      expect(
        reparsed.topLevels.whereType<FlowCssCounterStyleRule>(),
        hasLength(2),
      );
    },
  );
  test('strings, comments, escaped quotes and ordinary placeholder selectors stay ordinary', () {
    final sheet = parseFlowCssStyleSheet(r'''
      /* @counter-style Fake {symbols:"x";} */
      p {content:"\" } @counter-style Fake {"; color:red;}
      fbooks-counter-style-1 {font-weight:bold;}
      @counter-style Real {symbols:"a}" "/*" "@counter-style";}
    ''');
    final rules = sheet.topLevels.whereType<FlowCssCounterStyleRule>().toList();
    expect(rules.map((rule) => rule.name), ['Real']);
    expect(sheet.topLevels.whereType<css.RuleSet>(), hasLength(3));
  });
  test('counter descriptors never cascade onto ordinary elements', () {
    final document = html.parse(
      '<style>@counter-style Named {font-weight:bold;symbols:"x";} p{font-style:italic}</style><p>Body</p>',
    );
    final values = resolveFlowCss(
      document,
      properties: {'font-weight', 'font-style'},
    );
    expect(values[document.querySelector('p')], {'font-style': 'italic'});
  });
  test('unsupported nested directives and incomplete optional rules remain bounded', () {
    for (final source in [
      '@media print {@counter-style Hidden {symbols:"a";}}',
      '@counter-style Missing',
      '@counter-style Bad {symbols:"unterminated',
      '@counter-style Huge {system:fixed 999999999999999999999999999999; symbols:"a";}',
      '/* @counter-style Hidden {',
    ]) {
      expect(() => parseFlowCssStyleSheet(source), returnsNormally);
    }
  });
}
