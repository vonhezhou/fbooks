import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_css_background.dart';
import 'package:fbooks/application/reader/flow_css_declaration_support.dart';
import 'package:fbooks/domain/reading/flow_background_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  for (final (value, canonical, mode) in [
    ('repeat repeat', 'repeat', FlowBackgroundRepeat.both),
    ('repeat no-repeat', 'repeat-x', FlowBackgroundRepeat.horizontal),
    ('no-repeat repeat', 'repeat-y', FlowBackgroundRepeat.vertical),
    ('no-repeat no-repeat', 'no-repeat', FlowBackgroundRepeat.none),
  ]) {
    test('axis repeat $value survives longhand, shorthand and inheritance', () {
      expect(flowCssDeclarationSupport('background-repeat', value), isTrue);
      for (final declaration in [
        'background-image:url(tile.png);background-repeat:$value',
        'background:url(tile.png) $value left top/auto',
        'background:left top/auto $value url(tile.png)',
        'background:url(tile.png) ${value.toUpperCase()}',
      ]) {
        expect(
          flowCssDeclarationSupport('background', 'url(tile.png) $value'),
          isTrue,
        );
        final document = html.parse('''<div id="parent" style="$declaration">
          <p id="inherit" style="background:inherit">Alpha</p>
          <p id="reset" style="background-image:inherit;background-repeat:initial">Beta</p>
          <p id="plain">Gamma</p></div>''');
        final reads = <String>[];
        final backgrounds = resolveFlowCssBackgrounds(
          document,
          resolveImage: (path) {
            reads.add(path);
            return Uint8List.fromList([1, 2]);
          },
        );
        final parent = backgrounds[document.getElementById('parent')]!;
        final child = backgrounds[document.getElementById('inherit')]!;
        expect(parent.repeat, canonical, reason: declaration);
        expect(child.toFlowBackground().repeat, mode);
        expect(identical(child.bytes, parent.bytes), isTrue);
        expect(backgrounds[document.getElementById('reset')]!.repeat, 'repeat');
        expect(backgrounds[document.getElementById('plain')], isNull);
        expect(reads, ['tile.png']);
        expect(
          document.body!.text.replaceAll(RegExp(r'\s'), ''),
          'AlphaBetaGamma',
        );
      }
    });
  }

  test('axis repeats require adjacent controlled tokens and one layer', () {
    for (final repeat in [
      'repeat-x no-repeat',
      'repeat-y repeat',
      'repeat repeat-x',
      'repeat no-repeat repeat',
      'repeat space',
      'round repeat',
      'repeat, no-repeat',
      'inherit repeat',
      'no-repeat initial',
    ]) {
      expect(
        flowCssDeclarationSupport('background-repeat', repeat),
        isFalse,
        reason: repeat,
      );
      expect(
        flowCssDeclarationSupport('background', 'url(tile.png) $repeat'),
        isFalse,
        reason: repeat,
      );
      final document = html.parse(
        '<p style="background:url(tile.png) $repeat">Text</p>',
      );
      var reads = 0;
      expect(
        resolveFlowCssBackgrounds(
          document,
          resolveImage: (_) {
            reads++;
            return Uint8List(1);
          },
        ),
        isEmpty,
      );
      expect(reads, 0);
    }
    expect(
      flowCssDeclarationSupport('background', 'repeat red no-repeat'),
      isFalse,
    );
  });

  test(
    'axis repeat longhand accepts CSS whitespace and preserves the axes',
    () {
      final document = html.parse(
        '<p style="background-image:url(tile.png);background-repeat:NO-REPEAT\t\nREPEAT">Text</p>',
      );
      expect(
        resolveFlowCssBackgrounds(
          document,
          resolveImage: (_) => Uint8List(1),
        ).values.single.toFlowBackground().repeat,
        FlowBackgroundRepeat.vertical,
      );
    },
  );
}
