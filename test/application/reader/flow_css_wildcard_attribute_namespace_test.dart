import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_attribute_value.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

void main() {
  for (final (field, matches) in <(String, bool)>[
    ('[*|href]', true),
    ('[*|href="Word word-part"]', true),
    ('[*|href=wrong]', true),
    ('[*|href=another]', true),
    ('[*|href~=WORD i]', true),
    ('[*|href^=WORD i]', true),
    (r'[*|href$=PART i]', true),
    ('[*|href*=WORD i]', true),
    ('[*|code|=WORD i]', true),
    ('[*|href|=WORD i]', false),
    (r'[*/**/|/* \70 ) #fake */h\72 ef$=PART i]', true),
    ('[*|HREF^=WORD i]', true),
    ('[|href^=WORD i]', false),
    ('[*|lang=EN]', true),
    ('[*|lang=en]', false),
    ('[*|lang=en i]', true),
    ('[*|lang=en s]', false),
    ('[|lang=FR]', true),
    ('[|lang=FR s]', false),
    ('[*|missing]', false),
    ('[*|myÄ]', true),
    ('[*|myä]', false),
    ('[*|mark=ä i]', false),
    ('[*|mark=Ä]', true),
  ]) {
    for (final negated in [false, true]) {
      test('wildcard attribute namespace $field negated=$negated', () {
        final selector = negated ? 'p:not($field)' : 'p$field';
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
            '<style>$candidate</style><p href="wrong" lang="fr">Alpha</p>',
          );
          final target = document.querySelector('p')!;
          target.attributes.addAll({
            const dom.AttributeName('a', 'href', 'urn:a'): 'Word word-part',
            const dom.AttributeName('b', 'href', 'urn:b'): 'another',
            const dom.AttributeName('a', 'code', 'urn:a'): 'Word-part',
            const dom.AttributeName('a', 'lang', 'urn:a'): 'EN',
            const dom.AttributeName('a', 'mark', 'urn:a'): 'Ä',
            const dom.AttributeName('a', 'myÄ', 'urn:a'): 'yes',
          });
          expect(
            resolveFlowCss(
              document,
              properties: {'font-weight'},
            )[target]?['font-weight'],
            matches != negated ? 'bold' : null,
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
          [0, 0, 1, 1],
        );
      });
    }
  }
  test(
    'wildcard attributes are existential across namespaces in either order',
    () {
      for (final reverse in [false, true]) {
        final document = html.parse(
          '<style>p[*|key=hit]{font-weight:bold}p:not([*|key=hit]){font-style:italic}</style><p>Alpha</p>',
        );
        final target = document.querySelector('p')!;
        final values = reverse ? ['hit', 'miss'] : ['miss', 'hit'];
        target.attributes[const dom.AttributeName('a', 'key', 'urn:a')] =
            values[0];
        target.attributes[const dom.AttributeName('b', 'key', 'urn:b')] =
            values[1];
        expect(
          resolveFlowCss(
            document,
            properties: {'font-weight', 'font-style'},
          )[target],
          {'font-weight': 'bold'},
        );
      }
    },
  );
  test('wildcard lookup preserves local-name identity without inferring string prefixes', () {
    final document = html.parse(
      r'<style>p[*|href]{font-style:italic}p[*|ns\:href]{font-weight:bold}</style><p>Alpha</p>',
    );
    final target = document.querySelector('p')!;
    target.attributes['ns:href'] = 'value';
    expect(
      resolveFlowCss(
        document,
        properties: {'font-weight', 'font-style'},
      )[target],
      {'font-weight': 'bold'},
    );
    expect(parseFlowCssAttributeValue('[*|href]', 0)!.anyNamespace, isTrue);
    expect(parseFlowCssAttributeValue('[|href]', 0)!.anyNamespace, isFalse);
  });
  test(
    'wildcard names preserve DOM case and only fold HTML selector names',
    () {
      for (final namespace in [
        'http://www.w3.org/1999/xhtml',
        'urn:foreign',
        '',
      ]) {
        for (final name in ['lang', 'LANG']) {
          final document = html.parse(
            '<style>.target[*|LANG=EN i]{font-weight:bold}</style><section id="parent"></section>',
          );
          final target = document.createElementNS(namespace, 'item');
          target.attributes['class'] = 'target';
          target.attributes[dom.AttributeName('a', name, 'urn:a')] = 'EN';
          document.getElementById('parent')!.nodes.add(target);
          final matches = namespace == 'http://www.w3.org/1999/xhtml'
              ? name == 'lang'
              : name == 'LANG';
          expect(
            resolveFlowCss(
              document,
              properties: {'font-weight'},
            )[target]?['font-weight'],
            matches ? 'bold' : null,
            reason: '$namespace $name',
          );
        }
      }
    },
  );
  for (final negated in [false, true]) {
    test(
      'wildcard attribute budget never leaves partial or inverted results, negated=$negated',
      () {
        final selector = negated ? 'p:not([*|key=hit])' : 'p[*|key=hit]';
        final document = html.parse(
          '<style>$selector{font-weight:bold}</style><p key="${negated ? 'miss' : 'hit'}">Alpha</p><p>Beta</p>',
        );
        document.querySelectorAll('p')[1].attributes[const dom.AttributeName(
              'a',
              'key',
              'urn:a',
            )] =
            'x' * 1048576;
        expect(resolveFlowCss(document, properties: {'font-weight'}), isEmpty);
      },
    );
  }
  test('attribute existence does not inspect irrelevant value bytes', () {
    for (final field in ['[key]', '[|key]', '[*|key]']) {
      final document = html.parse(
        '<style>p$field{font-weight:bold}</style><p>Alpha</p>',
      );
      final target = document.querySelector('p')!;
      target.attributes['key'] = 'x' * 1048576;
      expect(resolveFlowCss(document, properties: {'font-weight'})[target], {
        'font-weight': 'bold',
      });
    }
  });
  test('wildcard prefix preserves strict token boundaries and rejects local wildcard names', () {
    for (final field in [
      '[* |href]',
      '[*/**/ |href]',
      '[*| href]',
      '[*|/**/ href]',
      '[*|*]',
      '[**|href]',
      '[*||href]',
      '[*|href i]',
      '[*|href=word z]',
    ]) {
      expect(parseFlowCssAttributeValue(field, 0), isNull, reason: field);
      for (final selector in ['p$field', 'p:not($field)']) {
        expect(
          flowCssSupportsSelector(selector),
          isNot(isTrue),
          reason: selector,
        );
        final document = html.parse(
          '<style>$selector{font-weight:bold}</style><p href="word">Alpha</p>',
        );
        expect(
          resolveFlowCss(document, properties: {'font-weight'}),
          isEmpty,
          reason: selector,
        );
      }
    }
    for (final field in [r'[prefix|href]', r'[\2a|href]']) {
      expect(flowCssSupportsSelector(field), isNull, reason: field);
    }
  });
}
