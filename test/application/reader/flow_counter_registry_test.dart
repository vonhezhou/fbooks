import 'package:fbooks/application/reader/flow_counter_registry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'pad allows either value order and ignores invalid later declarations',
    () {
      final registry = FlowCounterRegistry([
        '''
      @counter-style P {system:numeric;symbols:"0" "1";pad:"0" 5;pad:-1 "bad";pad:4 url(bad);suffix:")";}
      @counter-style Huge {symbols:"a";pad:9223372036854775807 "x";suffix:"]";}
    ''',
      ]);
      expect(registry.marker(3, 'P'), '00011)');
      expect(registry.marker(-3, 'P'), '-0011)');
      expect(registry.marker(1, 'Huge'), '1]');
    },
  );
  test(
    'custom names are case sensitive and declarations use the last valid value',
    () {
      final registry = FlowCounterRegistry([
        '''
      @counter-style Named {system:alphabetic;symbols:"α" "β";suffix:")";suffix:url(bad);}
      @counter-style named {system:fixed -1;symbols:"left" "middle" "right";prefix:"[";suffix:"]";}
    ''',
      ]);
      expect(registry.marker(3, 'Named'), 'αα)');
      expect(registry.marker(-1, 'named'), '[left]');
      expect(registry.marker(0, 'named'), '[middle]');
      expect(registry.marker(2, 'named'), '[2]');
      expect(registry.contains('NAMED'), isFalse);
    },
  );
  test('later rules replace descriptors atomically while invalid rules have no effect', () {
    final registry = FlowCounterRegistry([
      '@counter-style C {system:cyclic;symbols:"old";prefix:"old:";suffix:"!";}',
      '@counter-style C {system:cyclic;symbols:"new";}',
      '@counter-style C {system:numeric;symbols:"invalid";}',
    ]);
    expect(registry.marker(1, 'C'), 'new. ');
  });
  test('reserved names cannot replace standard styles but other predefined names can', () {
    final registry = FlowCounterRegistry([
      '''
      @counter-style DECIMAL {system:cyclic;symbols:"wrong";}
      @counter-style UPPER-ROMAN {system:cyclic;symbols:"custom";}
    ''',
    ]);
    expect(registry.contains('decimal'), isFalse);
    expect(registry.marker(1, 'UPPER-ROMAN'), 'custom. ');
  });
  test(
    'global names and unsupported extends do not become symbolic definitions',
    () {
      final registry = FlowCounterRegistry([
        '''
      @counter-style inherit {symbols:"wrong";}
      @counter-style Extended {system:extends decimal;symbols:"wrong";}
    ''',
      ]);
      expect(registry.contains('inherit'), isFalse);
      expect(registry.contains('Extended'), isFalse);
    },
  );
  test('ranges, signs, empty suffix and Unicode escapes are preserved', () {
    final registry = FlowCounterRegistry([
      r'''
      @counter-style Signed {system:numeric;symbols:"0" "1";range:infinite -1, 2 4;negative:"(" ")";prefix:"\1f600 ";suffix:"";}
    ''',
    ]);
    expect(registry.marker(-3, 'Signed'), '😀(11)');
    expect(registry.marker(0, 'Signed'), '😀0');
    expect(registry.marker(4, 'Signed'), '😀100');
    expect(registry.marker(5, 'Signed'), '😀5');
  });
  test('additive descriptors allow either tuple order and reject invalid replacements', () {
    final registry = FlowCounterRegistry([
      '''
      @counter-style Dice {system:additive;additive-symbols:3 "a", "b" 2, 0 "zero";additive-symbols:2 "bad",3 "order";suffix:" ";}
    ''',
    ]);
    expect(registry.marker(0, 'Dice'), 'zero ');
    expect(registry.marker(4, 'Dice'), '4 ');
    expect(registry.marker(5, 'Dice'), 'ab ');
  });
  test('fallback chains exclude fallback affixes and terminate cycles', () {
    final registry = FlowCounterRegistry([
      '''
      @counter-style A {system:fixed;symbols:"a";prefix:"[";suffix:"]";fallback:B;}
      @counter-style B {system:fixed;symbols:"b";prefix:"wrong";suffix:"wrong";fallback:A;}
      @counter-style Roman {system:fixed;symbols:"x";fallback:upper-roman;suffix:")";}
    ''',
    ]);
    expect(registry.marker(2, 'A'), '[2]');
    expect(registry.marker(4, 'Roman'), 'IV)');
  });
  test('symbolic and additive expansion budgets fall back without allocating huge strings', () {
    final registry = FlowCounterRegistry([
      '''
      @counter-style Stars {symbols:"*";suffix:"!";}
      @counter-style Blank {symbols:"";suffix:"!";}
    ''',
    ]);
    expect(registry.marker(60, 'Stars'), '${'*' * 60}!');
    expect(
      registry.marker(9223372036854775807, 'Stars'),
      '9223372036854775807!',
    );
    expect(registry.marker(9223372036854775807, 'Blank'), '!');
  });
}
