import 'package:csslib/visitor.dart' as css;
import 'package:fbooks/application/reader/flow_css_counter_rule.dart';
import 'package:fbooks/application/reader/flow_css_font_source_value.dart';
import 'package:fbooks/application/reader/flow_css_printer.dart';
import 'package:flutter_test/flutter_test.dart';

List<FlowCssFontSource>? candidates(String value) {
  final sheet = parseFlowCssStyleSheet('x{src:$value}');
  final rule = sheet.topLevels.whereType<css.RuleSet>().single;
  final declaration = rule.declarationGroup.declarations
      .whereType<css.Declaration>()
      .firstOrNull;
  return parseFlowCssFontSources(declaration?.expression);
}

List<String>? sources(String value) =>
    candidates(value)?.map((source) => source.reference).toList();

void main() {
  test('format identity is decoded once without trimming string contents or accepting lists', () {
    for (final (value, format) in [
      ('format("TRUETYPE")', 'truetype'),
      ('format(OPENTYPE)', 'opentype'),
      (r'format("\74 ruetype")', 'truetype'),
      ('format("unknown")', 'unknown'),
      ('format("truetype ")', 'truetype '),
      ('format("")', ''),
    ]) {
      expect(candidates('url(face.ttf) $value'), [
        (reference: 'face.ttf', format: format, incremental: false),
      ]);
    }
    expect(candidates('url(face.ttf)'), [
      (reference: 'face.ttf', format: null, incremental: false),
    ]);
    expect(candidates('url(face.ttf) format("unknown","truetype")'), isNull);
  });

  test(
    'font sources preserve top level order URL identity and complete hints',
    () {
      for (final value in [
        r'local("Book Face"),url("Book\20 Face.ttf") format("truetype"),url(second.otf) format(opentype) tech(variations,features-opentype)',
        r'local(Book Face),url("Book Face.ttf") FORMAT(truetype),url(second.otf) tech(features-aat),',
      ]) {
        expect(sources(value), ['Book Face.ttf', 'second.otf']);
        final sheet = parseFlowCssStyleSheet('x{src:$value}');
        for (final tree in [sheet, sheet.clone()]) {
          final printer = FlowCssPrinter();
          tree.visit(printer);
          final printed = printer.toString();
          expect(
            sources(
              printed.substring(
                printed.indexOf(':') + 1,
                printed.lastIndexOf('}'),
              ),
            ),
            ['Book Face.ttf', 'second.otf'],
          );
        }
      }
      // 本层保留语法身份，是否读取由资源适配器决定。
      expect(sources('url(face.ttf) format("unknown")'), ['face.ttf']);
      expect(sources('local("Other")'), isEmpty);
      expect(sources(r'url("literal\\name.ttf")'), [r'literal\name.ttf']);
    },
  );

  test(
    'font sources discard whole invalid entries and never traverse nested URLs',
    () {
      for (final invalid in [
        'url(bad.ttf)!garbage',
        'url(bad.ttf) junk',
        'unknown(url(bad.ttf))',
        'url(bad.ttf) format(unknown)',
        'url(bad.ttf) format()',
        'url(bad.ttf) format(truetype) format(opentype)',
        'url(bad.ttf) tech(unknown)',
        'url(bad.ttf) tech(variations,)',
        'url(bad.ttf) tech(variations) format(truetype)',
        'local(serif)',
        'local("Book") junk',
      ]) {
        expect(sources(invalid), isNull, reason: invalid);
        expect(sources('$invalid,url(good.ttf)'), [
          'good.ttf',
        ], reason: invalid);
      }
    },
  );
}
