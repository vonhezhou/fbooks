import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/reader/presentation/flow_text_decoration.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  for (final width in [390.0, 800.0, 1280.0]) {
    for (final rtl in [false, true]) {
      testWidgets(
        'decorative numbering excludes selection and preserves reflow range width=$width rtl=$rtl',
        (tester) async {
          tester.view.physicalSize = Size(width, 820);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final source =
              '<ol start="7" dir="${rtl ? 'rtl' : 'ltr'}"><li>Alpha one.</li><li value="12">Beta two.</li></ol>${List.generate(60, (i) => '<p>Tail $i. ${'A long paragraph retains stable text across pagination and font changes. ' * 3}</p>').join()}';
          final parsed = parseFlowHtml(
            source,
            listMarkerMode: FlowListMarkerMode.decoration,
          );
          final chapter = FlowChapter(
            index: 0,
            title: 'Display title',
            sourceKey: 'epub:list',
            text: html.parse(source).body!.text,
            blocks: parsed.blocks,
          );
          final index = FlowTextIndex(chapter);
          var position = const TextOffsetLocator(chapterIndex: 0, offset: 0);
          FlowPagination? pages;
          TextOffsetLocator? selected;
          String? quote;
          Future<void> pump({double fontSize = 18}) async {
            await tester.pumpWidget(
              MaterialApp(
                theme: ThemeData(
                  brightness: rtl ? Brightness.dark : Brightness.light,
                ),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: Scaffold(
                  body: FlowChapterRenderer(
                    chapter: chapter,
                    initialPosition: position,
                    preferences: TextReadingPreferences(
                      fontSize: fontSize,
                      appearance: rtl
                          ? TextReadingAppearance.dark
                          : TextReadingAppearance.light,
                    ),
                    onPositionChanged: (value) => position = value,
                    onPaginationChanged: (value) => pages = value,
                    onChapterSelected: (_) {},
                    onAnnotate: (value, text, _) async {
                      selected = value;
                      quote = text;
                    },
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
          }

          await pump();
          expect(find.text('7. '), findsOneWidget);
          expect(find.text('12. '), findsOneWidget);
          expect(find.byType(FlowTextDecoration), findsNWidgets(2));
          final body = tester
              .renderObjectList<RenderParagraph>(find.byType(RichText))
              .firstWhere((p) => p.text.toPlainText().contains('Alpha one.'));
          final second = tester
              .renderObjectList<RenderParagraph>(find.byType(RichText))
              .firstWhere((p) => p.text.toPlainText().contains('Beta two.'));
          final a = body.text.toPlainText().indexOf('Alpha');
          final b = second.text.toPlainText().indexOf('Beta');
          final firstBox = body
              .getBoxesForSelection(
                TextSelection(baseOffset: a, extentOffset: a + 5),
              )
              .first
              .toRect();
          final secondBox = second
              .getBoxesForSelection(
                TextSelection(baseOffset: b, extentOffset: b + 4),
              )
              .first
              .toRect();
          final from = body.localToGlobal(
            Offset(firstBox.left + .1, firstBox.center.dy),
          );
          final to = second.localToGlobal(
            Offset(secondBox.right - .1, secondBox.center.dy),
          );
          await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
          final gesture = await tester.startGesture(
            from,
            kind: PointerDeviceKind.mouse,
          );
          await gesture.moveTo(to);
          await gesture.up();
          await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
          await tester.pumpAndSettle();
          // macOS 右键会重选单词；保留真实拖动选区并执行同一菜单回调。
          final area = find.byType(SelectionArea);
          final state = tester.state<SelectionAreaState>(area);
          final menu = tester.widget<SelectionArea>(area).contextMenuBuilder!(
            tester.element(area),
            state.selectableRegion,
          ) as AdaptiveTextSelectionToolbar;
          menu.buttonItems!
              .firstWhere((item) => item.label == 'Highlight')
              .onPressed!();
          await tester.pumpAndSettle();
          expect(selected, isNotNull);
          expect(
            index.validate(selected!.textRange!),
            TextRangeStatus.resolved,
          );
          expect(selected!.textRange!.start, 0);
          expect(FlowTextIndex.normalize(quote!), 'Alphaone.Beta');
          expect(pages!.pageCount, greaterThan(1));
          pages!.onPageSelected(1);
          await tester.pumpAndSettle();
          final before = position.textRange!;
          tester.view.physicalSize = Size(width == 1280 ? 390 : 1280, 820);
          await pump(fontSize: 24);
          expect(position.textRange!.revision, before.revision);
          expect(position.textRange!.start, before.start);
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      );
    }
  }
}
