import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_selector_support.dart';
import 'package:fbooks/application/reader/flow_css_image_value.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;
import 'package:html/dom.dart' as dom;

const _body =
    '<section id="list">Text<!--before--><h2>Heading</h2><p id="a">A</p><span></span><p id="b">B</p><h2>Heading</h2><p id="c">C</p><p id="d">D</p><aside></aside><p id="e">E</p></section>';

void main() {
  test('selector lists restore each function independently', () {
    const source = 'p:nth-of-type(odd),p:nth-of-type(even){font-weight:bold}';
    final sheet = parseFlowCssStyleSheet(source);
    final printer = FlowCssPrinter();
    sheet.visit(printer);
    final clone = FlowCssPrinter();
    sheet.clone().visit(clone);
    for (final css in [source, printer.toString(), clone.toString()]) {
      final document = html.parse('<style>$css</style>$_body');
      final styles = resolveFlowCss(document, properties: {'font-weight'});
      expect(
        document
            .querySelectorAll('p')
            .every((p) => styles[p]?['font-weight'] == 'bold'),
        isTrue,
        reason: css,
      );
    }
  });

  test('type indices separate equal local names in different namespaces', () {
    final document = html.parse(
      '<style>*:nth-of-type(2){font-weight:bold}*:nth-last-of-type(2){font-style:italic}</style><section id="parent"></section>',
    );
    final parent = document.getElementById('parent')!;
    final a = document.createElementNS('urn:a', 'item');
    final b = document.createElementNS('urn:b', 'item');
    final c = document.createElementNS('urn:a', 'item');
    parent.nodes.addAll([a, dom.Text('Text'), dom.Comment('comment'), b, c]);
    final styles = resolveFlowCss(
      document,
      properties: {'font-weight', 'font-style'},
    );
    expect(styles[a], {'font-style': 'italic'});
    expect(styles[b], isNull);
    expect(styles[c], {'font-weight': 'bold'});
  });

  test('long sibling lists share forward and reverse element indices', () {
    final body = List.generate(
      2000,
      (i) => 'Text<!--gap--><p id="p$i">$i</p>',
    ).join();
    final document = html.parse(
      '<style>p:nth-child(odd){font-weight:bold}p:nth-last-child(-n+2){font-style:italic}p:not(:nth-child(even)){text-decoration-line:underline}</style>$body',
    );
    final styles = resolveFlowCss(
      document,
      properties: {'font-weight', 'font-style', 'text-decoration-line'},
    );
    expect(
      document
          .querySelectorAll('p')
          .where((p) => styles[p]?['font-weight'] == 'bold'),
      hasLength(1000),
    );
    expect(styles[document.getElementById('p1998')]?['font-style'], 'italic');
    expect(styles[document.getElementById('p1999')]?['font-style'], 'italic');
    expect(styles[document.getElementById('p1997')]?['font-style'], isNull);
    expect(
      document
          .querySelectorAll('p')
          .where((p) => styles[p]?['text-decoration-line'] == 'underline'),
      hasLength(1000),
    );
  });

  test('source protection leaves attribute strings and declaration URLs unchanged', () {
    const big = '999999999999999999999999';
    const reference = 'pics/:nth-child($big).png';
    final document = html.parse(
      '<style>p[data-formula=":nth-child($big)"]{font-weight:bold}p{background-image:url("$reference")}</style><p data-formula=":nth-child($big)">Text</p>',
    );
    final p = document.querySelector('p')!;
    final styles = resolveFlowCss(
      document,
      properties: {'font-weight', 'background-image'},
    );
    expect(styles[p]?['font-weight'], 'bold');
    expect(
      parseFlowCssImageReference(styles[p]!['background-image']!),
      reference,
    );
  });

  test(
    'invalid large arguments do not discard following independent styles',
    () {
      for (final argument in [
        '999999999999999999999999junk',
        'n + -1',
        'url(probe.png)',
      ]) {
        final source =
            'p:nth-child($argument){font-weight:bold}p{font-style:italic}';
        final sheet = parseFlowCssStyleSheet(source);
        final printer = FlowCssPrinter();
        sheet.visit(printer);
        for (final css in [source, printer.toString()]) {
          final document = html.parse('<style>$css</style><p>Text</p>');
          expect(
            resolveFlowCss(
              document,
              properties: {'font-weight', 'font-style'},
            )[document.querySelector('p')],
            {'font-style': 'italic'},
            reason: css,
          );
        }
      }
    },
  );

  test(
    'argument restoration follows rule header and declaration length changes',
    () {
      const source = '''@counter-style LongName {symbols:"A";}
      p{font-weight:700.0;font:italic 12px/1.5 serif;}
      @supports selector(p:nth-child(-n+4)) {#list > p:nth-child(-n+4){font-style:normal}}
      #list > p:nth-of-type(999999999999999999999999n+1){font-weight:normal}
    ''';
      final sheet = parseFlowCssStyleSheet(source);
      final printer = FlowCssPrinter();
      sheet.visit(printer);
      final clone = FlowCssPrinter();
      sheet.clone().visit(clone);
      for (final css in [source, printer.toString(), clone.toString()]) {
        final document = html.parse('<style>$css</style>$_body');
        final styles = resolveFlowCss(
          document,
          properties: {'font-weight', 'font-style'},
        );
        expect(styles[document.getElementById('a')]?['font-style'], 'normal');
        expect(styles[document.getElementById('b')]?['font-style'], 'normal');
        expect(styles[document.getElementById('a')]?['font-weight'], 'normal');
        expect(styles[document.getElementById('c')]?['font-weight'], '700');
      }
    },
  );

  test('wildcard namespaces keep their existing path without opening nth combinations', () {
    final document = html.parse(
      '<style>*|p{font-weight:bold}*|p:nth-child(2){font-weight:normal}</style><p>Text</p>',
    );
    expect(flowCssSupportsSelector('*|p:nth-child(2)'), isNull);
    expect(
      resolveFlowCss(document, properties: {'font-weight'})[document
          .querySelector('p')]?['font-weight'],
      'bold',
    );
  });

  for (final (pseudo, argument, ids) in <(String, String, List<String>)>[
    ('nth-child', 'odd', ['d', 'e']),
    (r'nth-\63 hild', 'odd', ['d', 'e']),
    (r'\6e th-child', 'odd', ['d', 'e']),
    (r'NTH-\63 HILD', 'odd', ['d', 'e']),
    (r'\00006eth-child', 'odd', ['d', 'e']),
    ('nth-child', r'2\6e +1', ['d', 'e']),
    ('nth-child', r'+\6e', ['a', 'b', 'c', 'd', 'e']),
    ('nth-child', '2n/* ) ]#fake.fake */+1', ['d', 'e']),
    ('nth-child', '+/**/n', ['a', 'b', 'c', 'd', 'e']),
    ('nth-child', 'n/*comment*/+1', ['a', 'b', 'c', 'd', 'e']),
    ('nth-child', 'EVEN', ['a', 'b', 'c']),
    ('nth-child', '2', ['a']),
    ('nth-child', '-n + 4', ['a', 'b']),
    ('nth-child', '2n+1', ['d', 'e']),
    ('nth-child', 'n- 2', ['a', 'b', 'c', 'd', 'e']),
    ('nth-child', '-2n+6', ['a', 'b', 'c']),
    ('nth-child', '0n+6', ['c']),
    ('nth-child', '0', []),
    ('nth-child', '-2', []),
    ('nth-child', '999999999999999999999999', []),
    ('nth-child', '999999999999999999999999n+2', ['a']),
    ('nth-last-child', 'odd', ['d', 'e']),
    ('nth-last-child', 'even', ['a', 'b', 'c']),
    ('nth-last-child', '-n+3', ['d', 'e']),
    ('nth-last-child', r'-\6e +3', ['d', 'e']),
    ('nth-last-child', r'2n\2d 0', ['a', 'b', 'c']),
    ('nth-last-child', '-n/**/+3', ['d', 'e']),
    ('nth-last-child', '4', ['c']),
    (r'nth-last-\63 hild', '4', ['c']),
    ('nth-of-type', 'odd', ['a', 'c', 'e']),
    (r'nth-of-\74 ype', 'odd', ['a', 'c', 'e']),
    ('nth-of-type', 'even', ['b', 'd']),
    ('nth-of-type', '-n+2', ['a', 'b']),
    ('nth-of-type', '3n-2', ['a', 'd']),
    ('nth-of-type', r'3\6e-2', ['a', 'd']),
    ('nth-of-type', r'\4f DD', ['a', 'c', 'e']),
    ('nth-of-type', '3n-/**/2', ['a', 'd']),
    ('nth-of-type', '/*before*/ODD/*after*/', ['a', 'c', 'e']),
    ('nth-last-of-type', 'odd', ['a', 'c', 'e']),
    ('nth-last-of-type', 'even', ['b', 'd']),
    ('nth-last-of-type', '2', ['d']),
    (r'nth-last-of-\74 ype', '2', ['d']),
    (r'\6e th-last-of-type', r'2\6e/**/+1', ['a', 'c', 'e']),
    ('nth-last-of-type', '-n+2', ['d', 'e']),
    ('nth-last-of-type', r'2\6e +1', ['a', 'c', 'e']),
    ('nth-last-of-type', r'\6e-\31', ['a', 'b', 'c', 'd', 'e']),
    ('nth-last-of-type', '+/**/n/**/-2', ['a', 'b', 'c', 'd', 'e']),
    ('nth-last-of-type', '2n/**/+1', ['a', 'c', 'e']),
    ('NTH-OF-TYPE', 'ODD', ['a', 'c', 'e']),
  ]) {
    for (final (negated, comments) in [
      (false, false),
      (true, false),
      (true, true),
    ]) {
      test(
        '$pseudo($argument), negated=$negated comments=$comments keeps original, printed and cloned sequences',
        () {
          final condition = ':$pseudo($argument)';
          final selector = negated
              ? '#list > p/**/:not(${comments ? '/* before */' : ''}$condition${comments ? '/* after */' : ''})'
              : '#list > p$condition';
          final expected = negated
              ? [
                  'a',
                  'b',
                  'c',
                  'd',
                  'e',
                ].where((id) => !ids.contains(id)).toList()
              : ids;
          expect(flowCssSupportsSelector(selector), isTrue);
          final source =
              '@supports selector($selector) {$selector{font-weight:bold}}';
          final sheet = parseFlowCssStyleSheet(source);
          final printer = FlowCssPrinter();
          sheet.visit(printer);
          final clone = FlowCssPrinter();
          sheet.clone().visit(clone);
          for (final css in [source, printer.toString(), clone.toString()]) {
            final document = html.parse('<style>$css</style>$_body');
            final styles = resolveFlowCss(
              document,
              properties: {'font-weight'},
            );
            expect(
              [
                for (final p in document.querySelectorAll('p'))
                  if (styles[p]?['font-weight'] == 'bold') p.id,
              ],
              expected,
              reason: css,
            );
          }
        },
      );
    }
  }

  test('multiple function atoms keep arguments, comment gaps and specificity', () {
    const selector = '#list > p/**/:nth-child(n)/**/:nth-of-type(odd)';
    expect(flowCssSupportsSelector(selector), isTrue);
    final document = html.parse(
      '<style>$selector{font-weight:bold}#list > p.note{font-weight:normal}</style>$_body',
    );
    document.getElementById('a')!.classes.add('note');
    final styles = resolveFlowCss(document, properties: {'font-weight'});
    expect(
      [
        for (final p in document.querySelectorAll('p'))
          if (styles[p]?['font-weight'] == 'bold') p.id,
      ],
      ['a', 'c', 'e'],
    );
  });

  test('invalid formulas stay unsupported through printing and resource-oriented clones', () {
    for (final argument in [
      '2 n',
      r'\32 n',
      r'n+\31',
      r'n \2b 1',
      r'+ \6e',
      r'n\0',
      r'2 \6e',
      '2/**/n',
      '+/**/2n',
      '+/**/ n',
      'o/**/dd',
      '1/**/2',
      'n/**/1',
      'n + -1',
      'n+-1',
      '--n',
      '+ n',
      '1.0',
      '1e2',
      '2n+.5',
      '2 of .entry',
      '',
    ]) {
      for (final selector in [
        'p:nth-child($argument)',
        'p:not(:nth-child($argument))',
      ]) {
        expect(flowCssSupportsSelector(selector), isFalse, reason: selector);
        final source = '$selector{font-weight:bold}';
        final sheet = parseFlowCssStyleSheet(source);
        final printer = FlowCssPrinter();
        sheet.visit(printer);
        final clone = FlowCssPrinter();
        sheet.clone().visit(clone);
        for (final css in [source, printer.toString(), clone.toString()]) {
          final document = html.parse('<style>$css</style>$_body');
          expect(
            resolveFlowCss(document, properties: {'font-weight'}),
            isEmpty,
            reason: css,
          );
        }
      }
    }
  });

  test('escaped function names keep token adjacency and reject unknown or empty functions', () {
    for (final condition in [
      r':nth-\63 hild (odd)',
      r':nth-\63 hild/**/(odd)',
      r':nth-\63 hild()',
      r':nth-\0 hild(odd)',
      r':unkn\6f wn(odd)',
      ':nth-chİld(odd)',
      ':nth-child/**/(odd)',
    ]) {
      for (final selector in ['p$condition', 'p:not($condition)']) {
        expect(flowCssSupportsSelector(selector), isFalse, reason: selector);
        final source = '$selector{font-weight:bold}';
        final printer = FlowCssPrinter();
        parseFlowCssStyleSheet(source).visit(printer);
        for (final css in [source, printer.toString()]) {
          final document = html.parse('<style>$css</style>$_body');
          expect(
            resolveFlowCss(document, properties: {'font-weight'}),
            isEmpty,
            reason: css,
          );
        }
      }
    }
  });
}
