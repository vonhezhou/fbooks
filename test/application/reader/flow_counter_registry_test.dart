import 'package:fbooks/application/reader/flow_counter_registry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('escaped names resolve extends, fallback and identifier symbols without collisions', () {
    final registry = FlowCounterRegistry([
      r'''
      @counter-style \4e amed {system:cyclic;symbols:\1f600 ;suffix:"";}
      @counter-style A\7d B {system:extends \4e amed;prefix:"[";suffix:"]";}
      @counter-style Fallback {system:fixed;symbols:"one";fallback:\4e amed;}
      @counter-style fbooks-css-identifier-1 {system:cyclic;symbols:"ordinary";}
    ''',
    ]);
    expect(registry.marker(2, 'Named'), '😀');
    expect(registry.marker(2, 'A}B'), '[😀]');
    expect(registry.marker(2, 'Fallback'), '😀. ');
    expect(registry.marker(2, 'fbooks-css-identifier-1'), 'ordinary. ');
  });
  test('extends inherits unspecified descriptors and permits explicit initial values', () {
    final registry = FlowCounterRegistry([
      '''
      @counter-style Child {system:extends Base;suffix:"!";}
      @counter-style Base {system:numeric;symbols:"0" "1";prefix:"[";suffix:"]";negative:"(" ")";pad:4 "0";range:2 3;fallback:upper-roman;}
      @counter-style Reset {system:extends Child;prefix:"";suffix:"";negative:"";pad:0 "";range:auto;}
    ''',
    ]);
    expect(registry.marker(3, 'Child'), '[0011!');
    expect(registry.marker(1, 'Child'), '[I!');
    expect(registry.marker(-3, 'Reset'), '11');
    expect(registry.marker(0, 'Reset'), '0');
  });
  test('extends cycles use decimal independently and children inherit resolved participants', () {
    final registry = FlowCounterRegistry([
      '''
      @counter-style A {system:extends B;prefix:"a[";}
      @counter-style B {system:extends A;suffix:"]b";}
      @counter-style C {system:extends A;suffix:")";}
      @counter-style Missing {system:extends Undefined;suffix:")";}
    ''',
    ]);
    expect(registry.marker(1, 'A'), 'a[1. ');
    expect(registry.marker(1, 'B'), '1]b');
    expect(registry.marker(1, 'C'), 'a[1)');
    expect(registry.marker(1, 'Missing'), '1)');
  });
  test(
    'extends predefined styles retains padding, negative sign and valid ranges',
    () {
      final registry = FlowCounterRegistry([
        '''
      @counter-style Padded {system:extends decimal-leading-zero;suffix:")";}
      @counter-style Chinese {system:extends trad-chinese-formal;suffix:"!";}
      @counter-style Auto {system:extends Chinese;range:auto;}
      @counter-style Letter {system:extends lower-alpha;suffix:")";}
      @counter-style Fixed {system:fixed -1;symbols:"a" "b";}
      @counter-style FixedChild {system:extends Fixed;suffix:"!";}
    ''',
      ]);
      expect(registry.marker(1, 'Padded'), '01)');
      expect(registry.marker(-1, 'Padded'), '-1)');
      expect(registry.marker(-12, 'Chinese'), '負壹拾貳!');
      expect(registry.marker(10000, 'Auto'), '一〇〇〇〇!');
      expect(registry.marker(27, 'Letter'), 'aa)');
      expect(registry.marker(-1, 'FixedChild'), 'a!');
    },
  );
  test('extends rejects symbols and uses later declarations and stylesheet replacement', () {
    final registry = FlowCounterRegistry([
      '''
      @counter-style A {system:extends decimal-leading-zero;}
      @counter-style Invalid {system:extends decimal;additive-symbols:1 "a";}
      @counter-style A {system:extends upper-roman;system:extends none;suffix:")";}
    ''',
    ]);
    expect(registry.marker(4, 'A'), 'IV)');
    expect(registry.contains('Invalid'), isFalse);
  });
  test(
    'pad allows either value order and ignores invalid later declarations',
    () {
      final registry = FlowCounterRegistry([
        '''
      @counter-style P {system:numeric;symbols:"0" "1";pad:"0" 5;pad:-1 "bad";pad:4 linear-gradient(red,blue);suffix:")";}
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
      @counter-style Named {system:alphabetic;symbols:"α" "β";suffix:")";suffix:linear-gradient(red,blue);}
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
