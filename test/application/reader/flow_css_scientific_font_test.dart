import 'package:fbooks/application/reader/flow_css.dart';
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_font_family.dart';
import 'package:fbooks/application/reader/flow_css_font_style.dart';
import 'package:fbooks/application/reader/flow_css_font_weight.dart';
import 'package:fbooks/application/reader/flow_counter_registry.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

Iterable<String> roundTrips(String source) sync* {
  yield source;
  final sheet = parseFlowCssStyleSheet(source);
  for (final node in [sheet, sheet.clone()]) {
    final printer = FlowCssPrinter();
    node.visit(printer);
    yield printer.toString();
  }
}

void main() {
  test(
    'scientific size line height and weight share typed font shorthand parsing',
    () {
      for (final (value, weight, style) in [
        ('bold 1e1px serif', 700, FlowFontStyle.normal),
        ('1e2 1e1px/1e0 serif', 100, FlowFontStyle.normal),
        ('italic 1e0em/1e0rem serif', 400, FlowFontStyle.italic),
        ('italic 1E+1pt/2e1px serif', 400, FlowFontStyle.italic),
        ('bold 0e2 serif', 700, FlowFontStyle.normal),
      ]) {
        for (final source in roundTrips(
          'p{font-weight:700;font-style:italic;font-family:Old;font:$value}',
        )) {
          final document = html.parse('<style>$source</style><p>Text</p>');
          final p = document.querySelector('p')!;
          expect(
            resolveFlowCssFontWeights(document)[p],
            weight,
            reason: source,
          );
          expect(resolveFlowCssFontStyles(document)[p], style);
          expect(resolveFlowCssFontFamilies(document)[p], ['serif']);
        }
      }
    },
  );

  test(
    'invalid scientific fonts cannot reset previous weight slant or family',
    () {
      for (final value in [
        'bold -1e1px serif',
        'bold 1e999px serif',
        'bold 1e1 serif',
        '1e1 10px serif',
        '1 e1px serif',
        'bold 1/**/e1px serif',
        'bold 0e2%% serif',
        'bold 1e-2 serif',
      ]) {
        for (final source in roundTrips(
          'p{font-weight:700;font-style:italic;font-family:Old;font:$value}',
        )) {
          final document = html.parse('<style>$source</style><p>Text</p>');
          final p = document.querySelector('p')!;
          expect(resolveFlowCssFontWeights(document)[p], 700, reason: source);
          expect(resolveFlowCssFontStyles(document)[p], FlowFontStyle.italic);
          expect(resolveFlowCssFontFamilies(document)[p], ['Old']);
        }
      }
    },
  );

  test(
    'scientific numbers keep number identity and never become counter integers',
    () {
      for (final source in roundTrips('''
      @counter-style Fixed {system:fixed 5;system:fixed 1e0;symbols:"X";}
      @counter-style Padded {system:numeric;symbols:"0" "1";pad:4 "0";pad:2e0 "0";suffix:"]";}
    ''')) {
        final registry = FlowCounterRegistry([source]);
        expect(registry.marker(1, 'Fixed'), '1. ');
        expect(registry.marker(5, 'Fixed'), 'X. ');
        expect(registry.marker(1, 'Padded'), '0001]');
      }
    },
  );
}
