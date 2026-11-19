import 'package:fbooks/application/reader/flow_counter_registry.dart';
import 'package:fbooks/application/reader/flow_counter_symbols.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_printer.dart';
import 'package:flutter_test/flutter_test.dart';

List<String> _labels(FlowCounterSymbols value) => value.symbols
    .map(
      (symbol) => switch (symbol) {
        FlowCounterTextSymbol() => 't:${symbol.text}',
        FlowCounterImageSymbol() => 'i:${symbol.reference}',
      },
    )
    .toList();

FlowCssCounterStyleRule _rule(String source) =>
    parseFlowCssStyleSheet(source).topLevels.single as FlowCssCounterStyleRule;

void main() {
  for (final (system, value, expected) in <(String, int, List<String>)>[
    ('cyclic', -1, ['t:[', 'i:a.png', 't:]']),
    ('fixed', 2, ['t:[B]']),
    ('symbolic', 5, ['t:[', 'i:a.png', 'i:a.png', 'i:a.png', 't:]']),
    ('numeric', 5, ['t:[B', 'i:a.png', 't:B]']),
    ('alphabetic', 5, ['t:[B', 'i:a.png', 't:]']),
    ('additive', 5, ['t:[', 'i:a.png', 't:BB]']),
  ]) {
    test('CSS $system retains mixed symbol identities', () {
      final registry = FlowCounterRegistry([
        '''@counter-style Named {
        system:$system; symbols:url(a.png) "B";
        additive-symbols:3 url(a.png),1 "B",0 "Z";prefix:"[";suffix:"]";
      }''',
      ]);
      expect(registry.contains('Named'), isTrue);
      expect(_labels(registry.symbolMarker(value, 'Named')), expected);
      expect(
        registry.marker(value, 'Named'),
        system == 'fixed' ? '[B]' : '[$value]',
      );
    });
  }

  test(
    'extends and fallback preserve symbols but do not copy fallback affixes',
    () {
      final registry = FlowCounterRegistry([
        '''
      @counter-style Image {system:cyclic;symbols:url(a.png);prefix:"wrong";suffix:"wrong";}
      @counter-style Child {system:extends Image;prefix:"[";suffix:"]";}
      @counter-style F {system:fixed;symbols:"one";fallback:Child;suffix:")";}
      @counter-style A {system:fixed;symbols:url(a.png);fallback:B;prefix:"[";suffix:"]";}
      @counter-style B {system:fixed;symbols:url(b.png);fallback:A;}
    ''',
      ]);
      expect(_labels(registry.symbolMarker(2, 'Child')), [
        't:[',
        'i:a.png',
        't:]',
      ]);
      expect(_labels(registry.symbolMarker(2, 'F')), ['i:a.png', 't:)']);
      expect(registry.marker(2, 'F'), '2)');
      expect(registry.symbolMarker(3, 'A').plainText, '[3]');
      expect(registry.symbolMarker(4, 'upper-roman').plainText, 'IV. ');
    },
  );

  test('URI identity uses shared CSS decoding exactly once', () {
    for (final (source, reference) in [
      (r'URL("images/a\20 b.png")', 'images/a b.png'),
      (r'url("images/a\"quote.png")', 'images/a"quote.png'),
      (r'url("images/a\5c file.png")', r'images/a\file.png'),
    ]) {
      final registry = FlowCounterRegistry([
        '@counter-style Named {system:cyclic;symbols:$source;suffix:"";}',
      ]);
      expect(_labels(registry.symbolMarker(1, 'Named')), ['i:$reference']);
      expect(registry.marker(1, 'Named'), '1');
    }
  });

  test('later invalid descriptors preserve the last valid mixed symbols', () {
    final registry = FlowCounterRegistry([
      '''@counter-style Named {
      system:cyclic;symbols:"old";symbols:url(first.png);
      symbols:url(second.png) "B";symbols:linear-gradient(red,blue);
      symbols:url(important.png) !important;suffix:"";
    }''',
    ]);
    expect(_labels(registry.symbolMarker(1, 'Named')), ['i:second.png']);
    expect(registry.symbolMarker(2, 'Named').plainText, 'B');
    expect(registry.marker(1, 'Named'), '1');
  });

  test(
    'image descriptors retain complete prefix, padding and suffix identities',
    () {
      final registry = FlowCounterRegistry([
        '''@counter-style Named {
      system:cyclic;symbols:url(a.png);prefix:"P";prefix:url(prefix.png);
      suffix:"S";suffix:url(suffix.png);pad:4 "0";pad:4 url(pad.png);
    }''',
      ]);
      expect(_labels(registry.symbolMarker(1, 'Named')), [
        'i:prefix.png',
        'i:pad.png',
        'i:pad.png',
        'i:pad.png',
        'i:a.png',
        'i:suffix.png',
      ]);
      expect(registry.marker(1, 'Named'), '1. ');
    },
  );

  test('image expansion remains bounded before choosing a text fallback', () {
    final registry = FlowCounterRegistry([
      '@counter-style Named {symbols:url(a.png);suffix:"!";}',
    ]);
    expect(
      registry
          .symbolMarker(60, 'Named')
          .symbols
          .whereType<FlowCounterImageSymbol>(),
      hasLength(60),
    );
    expect(registry.symbolMarker(61, 'Named').plainText, '61!');
    expect(
      registry.symbolMarker(9223372036854775807, 'Named').plainText,
      '9223372036854775807!',
    );
  });

  test(
    'resource analysis reports active primary and winning metadata descriptors',
    () {
      final rule = _rule('''@counter-style Named {
      system:numeric;symbols:url(first.png) "A";symbols:url(second.png) "B";
      symbols:linear-gradient(red,blue);additive-symbols:1 url(unused.png);
      prefix:url(prefix.png);symbols:url(important.png) !important;
    }''');
      final declarations = flowCssCounterImageDeclarations(rule)!;
      expect(declarations.map((declaration) => declaration.property).toSet(), {
        'symbols',
        'prefix',
      });
      final printer = FlowCssPrinter();
      declarations
          .singleWhere((declaration) => declaration.property == 'symbols')
          .visit(printer);
      expect(printer.toString(), contains('second.png'));
      expect(printer.toString(), isNot(contains('first.png')));
      final textWinner = _rule(
        '@counter-style N {symbols:url(old.png);symbols:"text";}',
      );
      expect(flowCssCounterImageDeclarations(textWinner), isEmpty);
    },
  );

  test('invalid and reserved rules never authorize image resource reads', () {
    for (final source in [
      '@counter-style N {system:numeric;symbols:url(one.png);}',
      '@counter-style N {system:extends decimal;symbols:url(one.png);}',
      '@counter-style decimal {symbols:url(one.png);}',
      '@counter-style inherit {symbols:url(one.png);}',
    ]) {
      expect(flowCssCounterImageDeclarations(_rule(source)), isNull);
    }
  });
}
