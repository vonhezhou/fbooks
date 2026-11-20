import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  for (final (type, expected, specificity) in <(String, List<int>, List<int>)>[
    ('*|p', [1, 2], [0, 0, 1, 1]),
    (r'*|\70', [1, 2], [0, 0, 1, 1]),
    (r'*|\50', [3], [0, 0, 1, 1]),
    ('|p', [2], [0, 0, 1, 1]),
    (r'|\70', [2], [0, 0, 1, 1]),
    ('*|*', [0, 1, 2, 3, 4], [0, 0, 1, 0]),
    ('|*', [2, 4], [0, 0, 1, 0]),
    (r'*|\2a', [4], [0, 0, 1, 1]),
    (r'|\2a', [4], [0, 0, 1, 1]),
    (r'*|\7c', [], [0, 0, 1, 1]),
  ]) {
    for (final negated in [false, true]) {
      for (final comments in [false, true]) {
        test('known namespace $type comments=$comments negated=$negated', () {
          final selector = negated
              ? comments
                    ? '.target:n\\6f t(/* before */$type/* after */)'
                    : '.target:not($type)'
              : '$type${comments ? '/**/' : ''}.target';
          expect(flowCssSupportsSelector(selector), isTrue, reason: selector);
          final source =
              '@supports selector($selector){$selector{font-weight:bold}}';
          final sheet = parseFlowCssStyleSheet(source);
          final printer = FlowCssPrinter();
          sheet.visit(printer);
          final clone = FlowCssPrinter();
          sheet.clone().visit(clone);
          for (final candidate in [
            source,
            printer.toString(),
            clone.toString(),
          ]) {
            final document = html.parse(
              '<style>$candidate</style><section id="parent"></section>',
            );
            final targets = [
              document.createElementNS('http://www.w3.org/1999/xhtml', 'P'),
              document.createElementNS('urn:a', 'p'),
              document.createElementNS('', 'p'),
              document.createElementNS('urn:a', 'P'),
              document.createElementNS('', '*'),
            ];
            for (final target in targets) {
              target.attributes['class'] = 'target';
            }
            document.getElementById('parent')!.nodes.addAll(targets);
            final styles = resolveFlowCss(
              document,
              properties: {'font-weight'},
            );
            expect(
              [
                for (var i = 0; i < targets.length; i++)
                  if (styles[targets[i]]?['font-weight'] == 'bold') i,
              ],
              negated
                  ? [0, 1, 2, 3, 4].where((i) => !expected.contains(i)).toList()
                  : expected,
              reason: candidate,
            );
          }
          final rule =
              parseFlowCssStyleSheet('$selector{font-weight:bold}')
                      .topLevels
                      .single
                  as css.RuleSet;
          expect(
            flowCssSelectorSpecificity(rule.selectorGroup!.selectors.single),
            specificity,
          );
        });
      }
    }
  }

  test(
    'namespace negation uses the argument weight without extra pseudo weight',
    () {
      final document = html.parse(
        '<style>.target:not(*|missing){font-weight:bold}.target{font-weight:normal}.target:not(|*){font-style:italic}.target{font-style:normal}</style><p class="target">Alpha</p>',
      );
      expect(
        resolveFlowCss(
          document,
          properties: {'font-weight', 'font-style'},
        )[document.querySelector('p')],
        {'font-weight': 'bold', 'font-style': 'normal'},
      );
    },
  );
  test('namespace negation rejects unknown contexts, broken tokens and compound arguments', () {
    for (final arg in [r'prefix|p', r'\2a|p', r'prefix|\70']) {
      expect(flowCssSupportsSelector('p:not($arg)'), isNull, reason: arg);
    }
    for (final arg in [
      r'prefix|p',
      r'\2a|p',
      r'*|',
      r'|',
      r'*| p',
      r'*| /**/p',
      r'*|p.x',
      r'*|p,span',
      r':not(*|p)',
      r'[other|href]',
    ]) {
      final selector = 'p:n\\6f t($arg)';
      expect(
        flowCssSupportsSelector(selector),
        isNot(isTrue),
        reason: selector,
      );
      final source = '$selector{font-weight:bold}';
      final printer = FlowCssPrinter();
      parseFlowCssStyleSheet(source).visit(printer);
      for (final candidate in [source, printer.toString()]) {
        final document = html.parse('<style>$candidate</style><p>Alpha</p>');
        expect(
          resolveFlowCss(document, properties: {'font-weight'}),
          isEmpty,
          reason: candidate,
        );
      }
    }
  });
  test('namespace matching composes with escaped names, attributes, nth and negation', () {
    const selector =
        r'*|\70.\65 ntry[data-x~=YES i]:nth-child(2\6e):n\6f t(:\65 mpty)';
    expect(flowCssSupportsSelector(selector), isTrue);
    final document = html.parse(
      '<style>$selector{font-weight:bold}</style><section><p class="entry" data-x="yes">Alpha</p><p class="entry" data-x="yes">Beta</p><p class="entry" data-x="yes">Gamma</p></section>',
    );
    final paragraphs = document.querySelectorAll('p');
    final styles = resolveFlowCss(document, properties: {'font-weight'});
    expect(styles.keys.toList(), [paragraphs[1]]);
  });
  test('named prefixes remain unassessed and malformed namespace types never activate', () {
    for (final selector in [
      r'prefix|p',
      r'\70 refix|p',
      r'prefix|\70',
      r'[other|href]',
      r'[prefix|href]',
    ]) {
      expect(flowCssSupportsSelector(selector), isNull, reason: selector);
    }
    for (final selector in [
      '*|',
      '|',
      '*| p',
      '| p',
      '*| /**/p',
      '*||p',
      'p*|p',
      '.x|p',
    ]) {
      expect(
        flowCssSupportsSelector(selector),
        isNot(isTrue),
        reason: selector,
      );
      final document = html.parse(
        '<style>$selector{font-weight:bold}</style><p class="x">Alpha</p>',
      );
      expect(
        resolveFlowCss(document, properties: {'font-weight'}),
        isEmpty,
        reason: selector,
      );
    }
  });
}
