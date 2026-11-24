import '../../../support/source_visual_capture.dart';

import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:flutter/cupertino.dart'
    show
        cupertinoTextSelectionHandleControls,
        CupertinoTextSelectionToolbarButton;
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(loadSourcePreviewFonts);
  for (final kind in ['EPUB', 'semantic']) {
    testWidgets(
      '$kind RTL mobile handles preserve the opposite endpoint and exact quote',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        const arabic = 'مرحبا بكم في القراءة العربية الجميلة اليوم';
        const source =
            '<p dir="rtl">$arabic</p><p dir="ltr">English LTR sentence.</p>';
        final parsed = parseFlowHtml(source);
        final chapter = FlowChapter(
          index: 0,
          title: 'RTL',
          sourceKey: 'rtl:handles',
          text: parsed.text,
          blocks: kind == 'semantic' ? parsed.blocks : const [],
          transitionalHtml: kind == 'EPUB' ? source : null,
        );
        final index = FlowTextIndex(chapter);
        TextOffsetLocator? annotation;
        String? quote;
        await tester.pumpWidget(
          MaterialApp(
            theme: sourcePreviewTheme(ThemeData()),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: FlowChapterRenderer(
                chapter: chapter,
                initialPosition: const TextOffsetLocator(
                  chapterIndex: 0,
                  offset: 0,
                ),
                preferences: const TextReadingPreferences(
                  mode: TextReadingMode.scroll,
                  fontSize: 18,
                ),
                onPositionChanged: (_) {},
                onChapterSelected: (_) {},
                onAnnotate: (locator, text, _) async {
                  annotation = locator;
                  quote = text;
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widgetList<SelectionContainer>(find.byType(SelectionContainer))
              .first
              .delegate!
              .value
              .hasContent,
          isTrue,
          reason:
              'The outer selection region is ready before the first gesture',
        );
        final paragraph = tester
            .renderObjectList<RenderParagraph>(find.byType(RichText))
            .firstWhere((p) => p.text.toPlainText().contains(arabic));
        Rect word(String value) {
          final start = paragraph.text.toPlainText().indexOf(value);
          return paragraph
              .getBoxesForSelection(
                TextSelection(
                  baseOffset: start,
                  extentOffset: start + value.length,
                ),
              )
              .first
              .toRect();
        }

        await tester.longPressAt(
          paragraph.localToGlobal(word('القراءة').center),
        );
        await tester.pumpAndSettle();
        StaticSelectionContainerDelegate selection() =>
            tester
                    .widget<SelectionContainer>(
                      find.byWidgetPredicate(
                        (w) => w is SelectionContainer && w.child is Listener,
                      ),
                    )
                    .delegate!
                as StaticSelectionContainerDelegate;
        final initial = selection().getSelection()!;
        expect(
          FlowTextIndex.normalize(selection().getSelectedContent()!.plainText),
          'القراءة',
        );
        Future<void> moveHandle({
          required bool start,
          required Offset target,
        }) async {
          final delegate = selection();
          final point = (start
              ? delegate.value.startSelectionPoint
              : delegate.value.endSelectionPoint)!;
          final platform = Theme.of(
            tester.element(find.byType(FlowChapterRenderer)),
          ).platform;
          final controls = platform == TargetPlatform.iOS
              ? cupertinoTextSelectionHandleControls
              : materialTextSelectionHandleControls;
          final global = MatrixUtils.transformPoint(
            delegate.getTransformTo(null),
            point.localPosition,
          );
          final origin =
              global -
              controls.getHandleAnchor(point.handleType, point.lineHeight);
          final rect = origin & controls.getHandleSize(point.lineHeight);
          final visible = rect.intersect(
            Offset.zero &
                (tester.view.physicalSize / tester.view.devicePixelRatio),
          );
          expect(visible.isEmpty, isFalse);
          final gesture = await tester.startGesture(visible.center);
          // 保留落点到光标的相对偏移，使手柄的光标到达目标字形边界。
          await gesture.moveTo(target + visible.center - global);
          await tester.pump();
          await gesture.up();
          await tester.pumpAndSettle();
        }

        final endBox = word('الجميلة');
        await moveHandle(
          start: false,
          target: paragraph.localToGlobal(
            Offset(endBox.left + 1, endBox.center.dy),
          ),
        );
        final extended = selection().getSelection()!;
        expect(extended.startOffset, initial.startOffset);
        expect(extended.endOffset, greaterThan(initial.endOffset));
        final startBox = word('بكم');
        await moveHandle(
          start: true,
          target: paragraph.localToGlobal(
            Offset(startBox.right - 1, startBox.center.dy),
          ),
        );
        final adjusted = selection().getSelection()!;
        expect(adjusted.startOffset, lessThan(extended.startOffset));
        expect(adjusted.endOffset, extended.endOffset);
        final selected = FlowTextIndex.normalize(
          selection().getSelectedContent()!.plainText,
        );
        if (find.text('Highlight').evaluate().isEmpty) {
          if (find.byIcon(Icons.more_vert).evaluate().isNotEmpty) {
            await tester.tap(find.byIcon(Icons.more_vert));
          } else {
            final next = find.byWidgetPredicate(
              (w) =>
                  w is CustomPaint &&
                  w.painter.runtimeType.toString() ==
                      '_RightCupertinoChevronPainter',
            );
            await tester.tap(
              find
                  .ancestor(
                    of: next,
                    matching: find.byType(CupertinoTextSelectionToolbarButton),
                  )
                  .first,
            );
          }
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text('Highlight'));
        await tester.pumpAndSettle();
        expect(
          index.validate(annotation!.textRange!),
          TextRangeStatus.resolved,
        );
        expect(FlowTextIndex.normalize(quote!), selected);
        expect(quote, index.textFor(annotation!.textRange!));
        expect(selected, contains(FlowTextIndex.normalize('القراءة العربية')));
        expect(selected, startsWith('بكم'));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
      variant: TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );
  }
  for (final kind in ['EPUB', 'semantic', 'TXT']) {
    testWidgets(
      '$kind RTL text preserves real selection and explicit LTR runs',
      (tester) async {
        const arabic = 'القراءة العربية تحفظ موضع النص بدقة';
        const english = 'English LTR sentence.';
        const source = '<p dir="rtl">$arabic</p><p dir="ltr">$english</p>';
        final parsed = parseFlowHtml(source);
        TextOffsetLocator? selected;
        String? quote;
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: FlowChapterRenderer(
                chapter: FlowChapter(
                  index: 0,
                  title: 'RTL',
                  text: kind == 'TXT' ? arabic : parsed.text,
                  blocks: kind == 'semantic' ? parsed.blocks : const [],
                  transitionalHtml: kind == 'EPUB' ? source : null,
                ),
                initialPosition: const TextOffsetLocator(
                  chapterIndex: 0,
                  offset: 0,
                ),
                preferences: TextReadingPreferences(
                  direction: kind == 'TXT'
                      ? FlowReadingDirection.rightToLeft
                      : FlowReadingDirection.leftToRight,
                ),
                onPositionChanged: (_) {},
                onChapterSelected: (_) {},
                onAnnotate: (locator, text, _) async {
                  selected = locator;
                  quote = text;
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final paragraphs = tester.renderObjectList<RenderParagraph>(
          find.byType(RichText),
        );
        final paragraph = paragraphs.firstWhere(
          (p) => p.text.toPlainText().contains(arabic),
        );
        expect(paragraph.textDirection, TextDirection.rtl);
        if (kind != 'TXT') {
          expect(
            paragraphs
                .firstWhere((p) => p.text.toPlainText().contains(english))
                .textDirection,
            TextDirection.ltr,
          );
        }
        const word = 'القراءة';
        final start = paragraph.text.toPlainText().indexOf(word);
        final box = paragraph
            .getBoxesForSelection(
              TextSelection(
                baseOffset: start,
                extentOffset: start + word.length,
              ),
            )
            .first;
        final rect = box.toRect();
        final from = paragraph.localToGlobal(
          Offset(rect.right - .1, rect.center.dy),
        );
        final to = paragraph.localToGlobal(
          Offset(rect.left + .1, rect.center.dy),
        );
        final gesture = await tester.startGesture(
          from,
          kind: PointerDeviceKind.mouse,
        );
        await gesture.moveTo(to);
        await gesture.up();
        await tester.pumpAndSettle();
        await tester.tapAt(
          paragraph.localToGlobal(rect.center),
          kind: PointerDeviceKind.mouse,
          buttons: kSecondaryMouseButton,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Highlight'));
        await tester.pumpAndSettle();
        expect(selected!.textRange!.start, 0);
        expect(quote, word);
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );
  }
}
