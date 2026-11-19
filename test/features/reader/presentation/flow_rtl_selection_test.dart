import '../../../support/source_visual_capture.dart';

import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(loadSourcePreviewFonts);
  testWidgets('RTL start frame matches unanchored reference glyph geometry', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final height in [1.0, 1.7, 2.2]) {
      for (final list in [false, true]) {
        for (final body in [
          'Alpha one.',
          'مرحبا بكم',
          '中文正文',
          'مرحبا Alpha',
          '\u064eمرحبا',
        ]) {
          if (list && body != 'Alpha one.') continue;
          final theme = sourcePreviewTheme(ThemeData());
          final parsed = parseFlowHtml(
            list
                ? '<ol start="7" dir="rtl"><li>$body</li></ol>'
                : '<p dir="rtl">$body</p>',
          );
          final content = list ? '7. $body' : body;
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: Column(
                  children: [
                    SizedBox(
                      key: const Key('reference'),
                      width: 342,
                      child: Text.rich(
                        TextSpan(
                          text: content,
                          style: theme.textTheme.bodyLarge!.copyWith(
                            fontSize: 18,
                            height: height,
                            letterSpacing: 0,
                          ),
                        ),
                        textDirection: TextDirection.rtl,
                      ),
                    ),
                    Expanded(
                      child: FlowChapterRenderer(
                        key: const Key('reader'),
                        chapter: FlowChapter(
                          index: 0,
                          title: 'RTL',
                          text: parsed.text,
                          blocks: parsed.blocks,
                        ),
                        initialPosition: const TextOffsetLocator(
                          chapterIndex: 0,
                          offset: 0,
                        ),
                        preferences: TextReadingPreferences(lineHeight: height),
                        onPositionChanged: (_) {},
                        onChapterSelected: (_) {},
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          RenderParagraph paragraph(String key) => tester
              .renderObjectList<RenderParagraph>(
                find.descendant(
                  of: find.byKey(Key(key)),
                  matching: find.byType(RichText),
                ),
              )
              .firstWhere((p) => p.text.toPlainText().contains(body));
          List<Rect> glyphs(RenderParagraph value) {
            final start = value.text.toPlainText().indexOf(content);
            return [
              for (var i = 0; i < content.length; i++)
                ...value
                    .getBoxesForSelection(
                      TextSelection(
                        baseOffset: start + i,
                        extentOffset: start + i + 1,
                      ),
                    )
                    .map((box) => box.toRect()),
            ];
          }

          expect(
            paragraph('reader').size,
            paragraph('reference').size,
            reason: '$body height=$height list=$list',
          );
          expect(
            glyphs(paragraph('reader')),
            glyphs(paragraph('reference')),
            reason: '$body height=$height list=$list',
          );
          expect(tester.takeException(), isNull);
        }
      }
    }
  });
  for (final width in [390.0, 800.0, 1280.0]) {
    for (final list in [false, true]) {
      testWidgets(
        'plain RTL legacy selection stays contiguous width=$width list=$list',
        (tester) async {
          tester.view.physicalSize = Size(width, 820);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final source =
              (list
                  ? '<ol dir="rtl" start="7"><li>Alpha one.</li><li value="12">Beta two.</li></ol>'
                  : '<div dir="rtl"><p>Alpha one.</p><p>Beta two.</p></div>') +
              List.generate(
                50,
                (i) =>
                    '<p>Tail $i. ${'A stable text range survives font and viewport changes. ' * 3}</p>',
              ).join();
          final parsed = parseFlowHtml(source);
          final chapter = FlowChapter(
            index: 0,
            title: 'RTL',
            sourceKey: 'rtl:legacy',
            text: parsed.text,
            blocks: parsed.blocks,
          );
          final index = FlowTextIndex(chapter);
          final oldRange = index.range(list ? 2 : 0, list ? 18 : 13);
          var position = const TextOffsetLocator(chapterIndex: 0, offset: 0);
          TextOffsetLocator? selected;
          String? quote;
          FlowPagination? pages;
          Future<void> pump({double font = 18}) async {
            await tester.pumpWidget(
              MaterialApp(
                theme: sourcePreviewTheme(
                  ThemeData(
                    brightness: list ? Brightness.dark : Brightness.light,
                  ),
                ),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: Scaffold(
                  body: RepaintBoundary(
                    key: const Key('rtl-plain-preview'),
                    child: FlowChapterRenderer(
                      chapter: chapter,
                      initialPosition: position,
                      preferences: TextReadingPreferences(
                        fontSize: font,
                        appearance: list
                            ? TextReadingAppearance.dark
                            : TextReadingAppearance.light,
                      ),
                      onPositionChanged: (value) => position = value,
                      onChapterSelected: (_) {},
                      onPaginationChanged: (value) => pages = value,
                      onAnnotate: (value, text, _) async {
                        selected = value;
                        quote = text;
                      },
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
          }

          await pump();
          await captureSourcePreview(
            tester,
            const Key('rtl-plain-preview'),
            '/tmp/fbooks-plain-rtl-${width.toInt()}-$list.png',
          );
          RenderParagraph paragraph(String word) => tester
              .renderObjectList<RenderParagraph>(find.byType(RichText))
              .firstWhere((p) => p.text.toPlainText().contains(word));
          Offset point(
            RenderParagraph paragraph,
            String word, {
            required bool end,
          }) {
            final offset = paragraph.text.toPlainText().indexOf(word);
            final box = paragraph
                .getBoxesForSelection(
                  TextSelection(
                    baseOffset: offset,
                    extentOffset: offset + word.length,
                  ),
                )
                .first
                .toRect();
            return paragraph.localToGlobal(
              Offset(end ? box.right - .1 : box.left + .1, box.center.dy),
            );
          }

          await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
          final gesture = await tester.startGesture(
            point(paragraph('Alpha'), 'Alpha', end: false),
            kind: PointerDeviceKind.mouse,
          );
          await gesture.moveTo(point(paragraph('Beta'), 'Beta', end: true));
          await gesture.up();
          await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
          await tester.pumpAndSettle();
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
          final range = selected!.textRange!;
          expect(
            (
              range.chapterKey,
              range.revision,
              range.start,
              range.end,
              range.version,
            ),
            (
              oldRange.chapterKey,
              oldRange.revision,
              oldRange.start,
              oldRange.end,
              oldRange.version,
            ),
          );
          expect(
            FlowTextIndex.normalize(quote!),
            list ? 'Alphaone.12.Beta' : 'Alphaone.Beta',
          );
          expect(index.validate(oldRange), TextRangeStatus.resolved);
          expect(index.revision, oldRange.revision);
          pages!.onPageSelected(1);
          await tester.pumpAndSettle();
          final before = position.textRange!;
          tester.view.physicalSize = Size(width == 1280 ? 390 : 1280, 820);
          await pump(font: 24);
          expect(position.textRange!.start, before.start);
          expect(position.textRange!.revision, before.revision);
          expect(
            index.validate(selected!.textRange!),
            TextRangeStatus.resolved,
          );
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      );
    }
  }
  for (final list in [false, true]) {
    testWidgets(
      'RTL touch word selection keeps legacy offsets list=$list',
      (tester) async {
        tester.view.physicalSize = const Size(390, 820);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final parsed = parseFlowHtml(
          list
              ? '<ol start="7" dir="rtl"><li>Alpha one.</li><li>Beta two.</li></ol>'
              : '<div dir="rtl"><p>Alpha one.</p><p>Beta two.</p></div>',
        );
        final chapter = FlowChapter(
          index: 0,
          title: 'RTL',
          sourceKey: 'rtl:touch',
          text: parsed.text,
          blocks: parsed.blocks,
        );
        final index = FlowTextIndex(chapter);
        TextOffsetLocator? selected;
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
                preferences: TextReadingPreferences.defaults,
                onPositionChanged: (_) {},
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
        final paragraph = tester
            .renderObjectList<RenderParagraph>(find.byType(RichText))
            .firstWhere((p) => p.text.toPlainText().contains('Alpha'));
        final start = paragraph.text.toPlainText().indexOf('Alpha');
        final box = paragraph
            .getBoxesForSelection(
              TextSelection(baseOffset: start, extentOffset: start + 5),
            )
            .first
            .toRect();
        await tester.longPressAt(paragraph.localToGlobal(box.center));
        await tester.pumpAndSettle();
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
          (selected!.textRange!.start, selected!.textRange!.end),
          (list ? 2 : 0, list ? 7 : 5),
        );
        expect(index.validate(selected!.textRange!), TextRangeStatus.resolved);
        expect(quote, 'Alpha');
        expect(tester.takeException(), isNull);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );
  }
}
