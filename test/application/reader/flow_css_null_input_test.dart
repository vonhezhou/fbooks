import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_font_family.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  test('raw NUL in selector names becomes replacement identity without splitting rules', () {
    const selector = '.nul\u0000name';
    expect(flowCssSupportsSelector(selector), isTrue);
    final sheet = parseFlowCssStyleSheet(
      '$selector{font-weight:bold}p{font-style:italic}',
    );
    final printed = FlowCssPrinter();
    sheet.visit(printed);
    final cloned = FlowCssPrinter();
    sheet.clone().visit(cloned);
    for (final source in [printed.toString(), cloned.toString()]) {
      expect(source, isNot(contains('\u0000')));
      final document = html.parse(
        '<style>$source</style><p id="yes" class="nul\uFFFDname">Yes</p><p id="no" class="nulname">No</p>',
      );
      final styles = resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      );
      expect(styles[document.getElementById('yes')], {
        'font-weight': 'bold',
        'font-style': 'italic',
      });
      expect(styles[document.getElementById('no')], {'font-style': 'italic'});
    }
  });

  test('raw NUL in negation and attribute strings retains replacement identity', () {
    const selector = 'p:not([data-key="nul\u0000name"])';
    expect(flowCssSupportsSelector(selector), isTrue);
    final sheet = parseFlowCssStyleSheet('$selector{font-weight:bold}');
    final printed = FlowCssPrinter();
    sheet.visit(printed);
    final document = html.parse(
      '<style>$printed</style><p id="replacement" data-key="nul\uFFFDname">Replacement</p><p id="deleted" data-key="nulname">Deleted</p>',
    );
    expect(
      resolveFlowCss(
        document,
        properties: {'font-weight'},
      ).keys.map((e) => e.id),
      ['deleted'],
    );
    expect(flowCssSupportsSelector('nul\u0000prefix|p'), isNull);
  });

  test('raw NUL in properties and font strings is preprocessed before tokenization', () {
    final sheet = parseFlowCssStyleSheet(
      'p{unknown\u0000name:value;font-family:"nul\u0000name";font-style:italic}p{font-weight:bold}',
    );
    final printed = FlowCssPrinter();
    sheet.visit(printed);
    final document = html.parse('<style>$printed</style><p>Text</p>');
    final p = document.querySelector('p')!;
    expect(resolveFlowCssFontFamilies(document)[p], ['nul\uFFFDname']);
    expect(
      resolveFlowCss(document, properties: {'font-weight', 'font-style'})[p],
      {'font-style': 'italic', 'font-weight': 'bold'},
    );
  });
}
