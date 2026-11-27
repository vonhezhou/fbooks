import 'dart:async';

import 'package:fbooks/application/reader/flow_css.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

void main() {
  test(
    'property adapters keep priority and reject a whole invalid selector list',
    () {
      final document = html.parse('''<style>
      p{font-weight:400;font-style:normal}
      section > p:not(.skip){font-weight:700!important;font-style:italic}
      p, :unknown{font-weight:100;font-style:oblique}
    </style><section><p>A</p><p class="skip">B</p></section>''');
      final paragraphs = document.querySelectorAll('p');
      withFlowCssMatchCache(document, () {
        for (final property in ['font-weight', 'font-style', 'font-weight']) {
          final styles = resolveFlowCss(document, properties: {property});
          expect(
            styles[paragraphs[0]]?[property],
            property == 'font-weight' ? '700' : 'italic',
          );
          expect(
            styles[paragraphs[1]]?[property],
            property == 'font-weight' ? '400' : 'normal',
          );
        }
      });
    },
  );

  test(
    'nested chapters and foreign DOMs never reuse another document matches',
    () {
      final first = html.parse('<style>p{font-weight:700}</style><p>First</p>');
      final second = html.parse(
        '<style>p{font-weight:700}</style><p>Second</p>',
      );
      void verify(dom.Document document) {
        expect(resolveFlowCss(document, properties: {'font-weight'}).keys, [
          document.querySelector('p'),
        ]);
      }

      withFlowCssMatchCache(first, () {
        verify(first);
        verify(second);
        withFlowCssMatchCache(second, () => verify(second));
        verify(first);
      });
    },
  );

  test('failed parsing releases matches even for an escaped zone', () {
    final document = html.parse(
      '<style>.active{font-weight:700}</style>'
      '<p class="active">First</p><p>Second</p>',
    );
    final paragraphs = document.querySelectorAll('p');
    late Zone escaped;
    expect(
      () => withFlowCssMatchCache(document, () {
        escaped = Zone.current;
        expect(resolveFlowCss(document, properties: {'font-weight'}).keys, [
          paragraphs[0],
        ]);
        throw const FormatException('Failed chapter');
      }),
      throwsFormatException,
    );
    paragraphs[0].classes.clear();
    paragraphs[1].classes.add('active');
    escaped.run(() {
      expect(resolveFlowCss(document, properties: {'font-weight'}).keys, [
        paragraphs[1],
      ]);
    });
    withFlowCssMatchCache(document, () {
      expect(resolveFlowCss(document, properties: {'font-weight'}).keys, [
        paragraphs[1],
      ]);
    });
  });
}
