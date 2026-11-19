import 'package:fbooks/application/reader/flow_counter_registry.dart';
import 'package:fbooks/application/reader/flow_counter_symbols.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_printer.dart';
import 'package:flutter_test/flutter_test.dart';

List<String> _labels(FlowCounterSymbols value) => value.symbols
    .map(
      (symbol) => switch (symbol) {
        FlowCounterTextSymbol() => symbol.text,
        FlowCounterImageSymbol() => '<${symbol.reference}>',
      },
    )
    .toList();

void main() {
  test('prefix, negatives, padding, raw symbols and suffix retain order', () {
    final registry = FlowCounterRegistry([
      '''@counter-style N {
      system:numeric;symbols:"0" "1";prefix:url(p);suffix:url(s);
      negative:url(n1) url(n2);pad:5 url(d);
    }''',
    ]);
    expect(_labels(registry.symbolMarker(-1, 'N')), [
      '<p>',
      '<n1>',
      '<d>',
      '<d>',
      '1',
      '<n2>',
      '<s>',
    ]);
    expect(_labels(registry.symbolMarker(1, 'N')), [
      '<p>',
      '<d>',
      '<d>',
      '<d>',
      '<d>',
      '1',
      '<s>',
    ]);
    expect(registry.marker(-1, 'N'), '-1. ');
  });

  test('negative descriptor permits one image and a text closing sign', () {
    final registry = FlowCounterRegistry([
      '''@counter-style N {
      system:numeric;symbols:"0" "1";negative:url(n) "!";suffix:"";
    }''',
    ]);
    expect(_labels(registry.symbolMarker(-2, 'N')), ['<n>', '10!']);
    expect(registry.symbolMarker(2, 'N').plainText, '10');
    expect(registry.marker(-2, 'N'), '-2');
  });

  test('fixed and cyclic styles ignore negative signs even for negative values', () {
    for (final system in ['fixed -2', 'cyclic']) {
      final registry = FlowCounterRegistry([
        '@counter-style N {system:$system;symbols:"A" "B";negative:url(n);suffix:"";}',
      ]);
      expect(
        registry.symbolMarker(-1, 'N').plainText,
        system == 'cyclic' ? 'A' : 'B',
      );
    }
  });

  test('image padding counts grapheme clusters instead of text runes', () {
    final registry = FlowCounterRegistry([
      '@counter-style N {symbols:"e\u0301";pad:3 url(d);suffix:"";}',
    ]);
    expect(_labels(registry.symbolMarker(1, 'N')), ['<d>', '<d>', 'e\u0301']);
    expect(_labels(registry.symbolMarker(2, 'N')), ['<d>', 'e\u0301e\u0301']);
    expect(registry.symbolMarker(3, 'N').plainText, 'e\u0301e\u0301e\u0301');
  });

  test(
    'extending predefined complex algorithms preserves raw output and ranges',
    () {
      final registry = FlowCounterRegistry([
        '@counter-style N {system:extends trad-chinese-formal;prefix:url(p);suffix:url(s);}',
      ]);
      expect(_labels(registry.symbolMarker(-12, 'N')), ['<p>', '負壹拾貳', '<s>']);
      expect(_labels(registry.symbolMarker(10000, 'N')), [
        '<p>',
        '一〇〇〇〇',
        '<s>',
      ]);
      expect(registry.marker(-12, 'N'), '負壹拾貳. ');
    },
  );

  test(
    'extends preserves typed descriptors and explicit text resets remove them',
    () {
      final registry = FlowCounterRegistry([
        '''
      @counter-style Base {system:numeric;symbols:"0" "1";prefix:url(p);suffix:url(s);negative:url(n1) url(n2);pad:4 url(d);}
      @counter-style Child {system:extends Base;}
      @counter-style Reset {system:extends Child;prefix:"";suffix:"";negative:"(" ")";pad:0 "";}
      @counter-style Partial {system:extends Child;negative:"";}
    ''',
      ]);
      expect(_labels(registry.symbolMarker(-1, 'Child')), [
        '<p>',
        '<n1>',
        '<d>',
        '1',
        '<n2>',
        '<s>',
      ]);
      expect(registry.symbolMarker(-3, 'Reset').plainText, '(11)');
      expect(_labels(registry.symbolMarker(-3, 'Partial')), [
        '<p>',
        '<d>',
        '<d>',
        '11',
        '<s>',
      ]);
      expect(registry.marker(-3, 'Reset'), '(11)');
    },
  );

  test(
    'invalid later descriptors and important do not replace valid image values',
    () {
      final source = '''@counter-style N {
      system:numeric;symbols:"0" "1";prefix:url(old);prefix:url(p);prefix:linear-gradient(red,blue);
      prefix:url(important) !important;suffix:url(s);suffix:"T";
      negative:url(n) "!";negative:url(a) url(b) url(c);pad:3 url(d);pad:-1 url(invalid);
    }''';
      final registry = FlowCounterRegistry([source]);
      expect(_labels(registry.symbolMarker(-1, 'N')), ['<p>', '<n>', '1!T']);
      expect(registry.marker(-1, 'N'), '-1T');
      final rule =
          parseFlowCssStyleSheet(source).topLevels.single
              as FlowCssCounterStyleRule;
      expect(
        flowCssCounterImageDeclarations(rule)!.map((d) => d.property).toSet(),
        {'prefix', 'negative', 'pad'},
      );
    },
  );

  test('descriptor images replace prior text without leaking references to text consumers', () {
    final registry = FlowCounterRegistry([
      '@counter-style N {system:cyclic;symbols:"B";prefix:"old";prefix:url(p);suffix:"old";suffix:url(s);}',
    ]);
    expect(_labels(registry.symbolMarker(1, 'N')), ['<p>', 'B', '<s>']);
    expect(registry.marker(1, 'N'), 'B. ');
    expect(registry.marker(1, 'N'), isNot(contains('old')));
  });

  test(
    'extends cycles and huge image padding keep bounded independent fallback',
    () {
      final registry = FlowCounterRegistry([
        '''
      @counter-style A {system:extends B;prefix:url(p);}
      @counter-style B {system:extends A;suffix:url(s);}
      @counter-style C {system:extends A;suffix:"T";}
      @counter-style Huge {system:cyclic;symbols:"X";prefix:url(p);suffix:url(s);pad:9223372036854775807 url(d);}
    ''',
      ]);
      expect(_labels(registry.symbolMarker(2, 'A')), ['<p>', '2. ']);
      expect(_labels(registry.symbolMarker(2, 'B')), ['2', '<s>']);
      expect(_labels(registry.symbolMarker(2, 'C')), ['<p>', '2T']);
      expect(_labels(registry.symbolMarker(1, 'Huge')), ['<p>', '1', '<s>']);
    },
  );

  test('image descriptor URI identities survive printing and cloning once', () {
    const source = r'''@counter-style N {
      system:numeric;symbols:"0" "1";prefix:URL("images/a\20 b.png");suffix:url("images/c\22 .png");
      negative:url("images/n\5c x.png") "!";pad:5 url("images/p%2520.png");
    }''';
    final sheet = parseFlowCssStyleSheet(source);
    final printer = FlowCssPrinter();
    sheet.visit(printer);
    final cloned = FlowCssPrinter();
    sheet.clone().visit(cloned);
    final expected = [
      '<images/a b.png>',
      r'<images/n\x.png>',
      '<images/p%2520.png>',
      '<images/p%2520.png>',
      '1!',
      '<images/c".png>',
    ];
    for (final css in [source, printer.toString(), cloned.toString()]) {
      expect(
        _labels(FlowCounterRegistry([css]).symbolMarker(-1, 'N')),
        expected,
      );
    }
  });
}
