import 'package:fbooks/features/reader/presentation/reader_html_list_image.dart';
import 'package:fbooks/features/reader/presentation/reader_html_list_numbering.dart';
import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (markup, expected) in [
    (
      '<ol start="4"><li>A</li><li value="9">B</li><li>C</li></ol>',
      ['4.', '9.', '10.'],
    ),
    (
      '<ol start="0"><li>A</li><li value="-2">B</li><li>C</li></ol>',
      ['0.', '-2.', '-1.'],
    ),
    (
      '<ol reversed><li>A</li><li value="7">B</li><li>C</li></ol>',
      ['3.', '7.', '6.'],
    ),
    ('<ol start="oops"><li value="0x10">A</li><li>B</li></ol>', ['1.', '2.']),
    (
      '<ol start="4"><li>A<ol start="8"><li>B</li></ol></li><li>C</li></ol>',
      ['4.', '8.', '5.'],
    ),
    (
      '<ol start="3" style="list-style-type:lower-alpha"><li>A</li><li value="6">B</li></ol>',
      ['c.', 'f.'],
    ),
    (
      '<ol start="4" style="list-style-image:url(https://invalid.test/a.png)"><li>A</li><li value="9">B</li></ol>',
      ['4.', '9.'],
    ),
  ]) {
    testWidgets('HTML numbering $markup', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Html(
              data: markup,
              extensions: const [
                ReaderHtmlListNumberingExtension(),
                ReaderHtmlListImageExtension(),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final marker in expected) {
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is RichText &&
                widget.text.toPlainText().trim() == marker,
          ),
          findsOneWidget,
        );
      }
      expect(tester.takeException(), isNull);
    });
  }
}
