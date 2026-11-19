import 'package:fbooks/application/reader/flow_css_declaration_support.dart';
import 'package:fbooks/application/reader/flow_css_decoration.dart';
import 'package:fbooks/application/reader/flow_css_margin.dart';
import 'package:fbooks/application/reader/flow_css_padding.dart';
import 'package:fbooks/application/reader/flow_css_supports.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

bool applies(String condition) => flowCssSupportsApplies(
  condition,
  supportsDeclaration: flowCssDeclarationSupport,
);

void main() {
  test(
    'padding queries accept physical and logical nonnegative lengths only',
    () {
      for (final name in [
        'padding',
        'padding-inline',
        'padding-block',
        'padding-top',
        'padding-inline-start',
        'padding-block-end',
      ]) {
        for (final value in [
          '0',
          '2px',
          '4%',
          '1em',
          'initial',
          'inherit',
          'unset',
        ]) {
          expect(
            flowCssDeclarationSupport(name, value),
            isTrue,
            reason: '$name:$value',
          );
        }
        for (final value in [
          'auto',
          '-1px',
          '1',
          'var(--padding)',
          'calc(1px + 2px)',
        ]) {
          expect(
            flowCssDeclarationSupport(name, value),
            isFalse,
            reason: '$name:$value',
          );
        }
      }
      expect(
        applies('(padding:1px 2px 3px 4px) and (padding-inline:1px 2px)'),
        isTrue,
      );
      expect(applies('(padding:1px 2px 3px 4px 5px)'), isFalse);
      expect(applies('(padding-inline:1px 2px 3px)'), isFalse);
      expect(applies('(padding-left:1px 2px)'), isFalse);
      expect(applies('(padding:initial 1px)'), isFalse);
    },
  );
  test('margin queries preserve negative, percentage and auto semantics', () {
    for (final name in [
      'margin',
      'margin-inline',
      'margin-block',
      'margin-left',
      'margin-inline-end',
      'margin-block-start',
    ]) {
      for (final value in ['-2px', '-3%', 'auto', '0', 'inherit']) {
        expect(
          flowCssDeclarationSupport(name, value),
          isTrue,
          reason: '$name:$value',
        );
      }
    }
    expect(
      applies('(margin:1em auto -2px 3%) and (margin-block:-1em auto)'),
      isTrue,
    );
    expect(applies('(margin:inherit auto)'), isFalse);
    expect(applies('(margin-inline:1px 2px 3px)'), isFalse);
    expect(applies('not (margin:var(--margin))'), isTrue);
  });
  for (final name in [
    'border',
    'border-inline',
    'border-top',
    'border-block-end',
  ]) {
    test(
      '$name queries accept complete shorthand and reject contradictory tokens',
      () {
        for (final value in [
          '3px solid #1234',
          'hidden',
          'double #f00',
          'initial',
          'inherit',
          'unset',
        ]) {
          expect(
            flowCssDeclarationSupport(name.toUpperCase(), value),
            isTrue,
            reason: value,
          );
        }
        expect(applies('($name:double red)'), isTrue);
        for (final value in [
          '3% solid #f00',
          '-1px solid #f00',
          'solid dashed',
          '#f00 #00f',
          'inherit solid',
          'var(--border)',
        ]) {
          expect(
            flowCssDeclarationSupport(name, value),
            isFalse,
            reason: value,
          );
        }
      },
    );
  }
  test(
    'border part arity and background colors agree with controlled values',
    () {
      expect(
        applies(
          '(border-color:red #1234 transparent currentcolor) and (border-width:1px 2em 0 thick)',
        ),
        isTrue,
      );
      expect(
        applies(
          '(border-inline-style:hidden dotted) and (border-block-color:rgba(1,2,3,.5) red)',
        ),
        isTrue,
      );
      for (final (name, value) in [
        ('border-left-width', '1px 2px'),
        ('border-inline-color', '#f00 #00f #008000'),
        ('border-color', '#f00 initial'),
        ('border-style', 'solid dashed dotted double ridge'),
        ('background-color', '#f00 #00f'),
        ('background-color', 'url(image.png)'),
      ]) {
        expect(
          flowCssDeclarationSupport(name, value),
          isFalse,
          reason: '$name:$value',
        );
      }
      for (final value in [
        '#1234',
        'rgba(1,2,3,.5)',
        'transparent',
        'currentcolor',
        'inherit',
      ]) {
        expect(flowCssDeclarationSupport('background-color', value), isTrue);
      }
      expect(flowCssDeclarationSupport('background', 'initial'), isTrue);
      for (final name in [
        'padding-radius',
        'margin-florp',
        'border-radius',
        'border-image',
      ]) {
        expect(flowCssDeclarationSupport(name, 'initial'), isNull);
        expect(applies('not ($name:initial)'), isFalse);
      }
    },
  );
  test(
    'logical query values match actual physical boxes for both root directions',
    () {
      final document = html.parse(
        '<p style="padding-inline:2px 3px;margin-inline:-2px auto;border-inline-start:4px solid #1234">Body</p>',
      );
      final p = document.querySelector('p')!;
      final padding = resolveFlowCssPadding(document)[p]!;
      final margin = resolveFlowCssMargin(document)[p]!;
      final decoration = resolveFlowCssDecoration(document)[p]!;
      for (final rtl in [false, true]) {
        final pad = padding.resolve(rtl);
        final space = margin.resolve(rtl);
        final border = decoration.resolve(rtl);
        expect((
          pad.left.value,
          pad.right.value,
        ), rtl ? (3.0, 2.0) : (2.0, 3.0));
        expect((
          space.left?.value,
          space.right?.value,
        ), rtl ? (null, -2.0) : (-2.0, null));
        final active = rtl ? border.right : border.left;
        expect(active.width.value, 4);
        expect(active.color.argb, 0x44112233);
      }
      expect(
        applies(
          '(padding-inline:2px 3px) and (margin-inline:-2px auto) and (border-inline-start:4px solid #1234)',
        ),
        isTrue,
      );
    },
  );
  test('rejected queries correspond to actual cascade retaining earlier valid boxes', () {
    final document = html.parse(
      '<p style="padding:7px;padding:-1px;margin:5px;margin:var(--margin);border:3px solid red;border-width:10%;background-color:#1234;background-color:url(image.png)">Body</p>',
    );
    final p = document.querySelector('p')!;
    expect(resolveFlowCssPadding(document)[p]!.leftToRight.left.value, 7);
    expect(resolveFlowCssMargin(document)[p]!.leftToRight.left!.value, 5);
    final decoration = resolveFlowCssDecoration(document)[p]!.leftToRight;
    expect(decoration.left.width.value, 3);
    expect(decoration.backgroundColor!.argb, 0x44112233);
    expect(
      applies(
        '(padding:-1px) or (margin:var(--margin)) or (border-width:10%) or (background-color:url(image.png))',
      ),
      isFalse,
    );
  });
}
