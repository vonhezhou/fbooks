import 'dart:ui' as ui;

import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/reader/presentation/flow_table_layout.dart';
import 'package:fbooks/features/reader/presentation/reader_background_image.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/source_visual_capture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Uint8List raster;
  setUpAll(() async {
    await loadSourcePreviewFonts();
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(
      const Rect.fromLTWH(0, 0, 2, 2),
      Paint()..color = const Color(0xffe08020),
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(2, 2);
    final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    raster = Uint8List.fromList(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    image.dispose();
    picture.dispose();
  });
  testWidgets(
    'table background remains inside grid, fails to color and recovers',
    (tester) async {
      Future<void> pump(bool damaged) async {
        final parsed = parseFlowHtml(
          '<table style="border-collapse:collapse;border:4px solid transparent;padding:40px;background:#112233 URL(&quot;bg.png&quot;) center/cover;background-attachment:SCROLL;background-origin:PADDING-BOX;background-clip:BORDER-BOX"><caption>Caption</caption><col style="width:10em"><tr style="height:5em"><td style="width:10em;height:5em;padding:20px">Alpha</td></tr></table>',
          preserveBlockStyles: true,
          resolveImage: (_) => damaged ? Uint8List.fromList([1, 2, 3]) : raster,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: sourcePreviewTheme(buildFbooksTheme(Brightness.light)),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: RepaintBoundary(
              key: const Key('background-preview'),
              child: Scaffold(
                body: FlowChapterRenderer(
                  chapter: FlowChapter(
                    index: 0,
                    title: 'Background',
                    text: parsed.text,
                    blocks: parsed.blocks,
                  ),
                  initialPosition: const TextOffsetLocator(
                    chapterIndex: 0,
                    offset: 0,
                  ),
                  preferences: const TextReadingPreferences(),
                  onPositionChanged: (_) {},
                  onPaginationChanged: (_) {},
                  onChapterSelected: (_) {},
                ),
              ),
            ),
          ),
        );
        final background = tester.widget<ReaderBackgroundImage>(
          find.byType(ReaderBackgroundImage),
        );
        await tester.runAsync(
          () => precacheImage(
            MemoryImage(background.background.bytes),
            tester.element(find.byType(ReaderBackgroundImage)),
            onError: (_, _) {},
          ),
        );
        await tester.pumpAndSettle();
      }

      Future<Color> color() => readSourcePreviewPixel(
        tester,
        const Key('background-preview'),
        tester.getTopLeft(find.byType(FlowTableCellBox)) + const Offset(5, 5),
      );
      await pump(false);
      final before = tester.getSize(find.byType(FlowTableLayout));
      expect(before.height, greaterThanOrEqualTo(130));
      expect(before.width, greaterThanOrEqualTo(220));
      expect(await color(), const Color(0xffe08020));
      final caption = tester
          .renderObjectList<RenderParagraph>(find.byType(RichText))
          .singleWhere((p) => p.text.toPlainText().contains('Caption'));
      expect(
        await readSourcePreviewPixel(
          tester,
          const Key('background-preview'),
          caption.localToGlobal(Offset(2, caption.size.height / 2)),
        ),
        isNot(const Color(0xffe08020)),
      );
      await pump(true);
      expect(await color(), const Color(0xff112233));
      expect(tester.getSize(find.byType(FlowTableLayout)), before);
      await pump(false);
      expect(await color(), const Color(0xffe08020));
      expect(tester.getSize(find.byType(FlowTableLayout)), before);
      expect(tester.takeException(), isNull);
    },
  );
  for (final width in [390.0, 800.0, 1280.0]) {
    for (final dark in [false, true]) {
      testWidgets(
        'collapsed chapter preserves caption, source ranges and selection $width dark=$dark',
        (tester) async {
          tester.view.physicalSize = Size(width, 720);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final background = dark ? '#27313b' : '#ffffff';
          final html =
              '''<div style="margin:3px;padding:7px;border:5px ridge purple;background:$background URL(&quot;bg.png&quot;) right bottom/contain no-repeat scroll padding-box border-box">
          <table style="margin:5px;padding:40px;border-collapse:collapse;border:6px inset #556677;background:inherit">
          <caption>Caption</caption>
          <tr><td rowspan="2" style="padding:8px;border-inline-end:1px solid red">Alpha</td>
          <td style="padding:8px;border-inline-start:8px outset blue;border-bottom:6px groove red">Beta</td></tr>
          <tr><td style="padding:8px;border-inline-start:4px ridge green;border-top:3px solid black">Gamma</td></tr>
          <tr><td colspan="2" style="padding:8px;border-top:2px solid #556677;background:yellow;empty-cells:hide"></td></tr>
          </table></div><p>Tail</p>''';
          final parsed = parseFlowHtml(
            html,
            preserveBlockStyles: true,
            resolveImage: (_) => raster,
          );
          final old = parseFlowHtml(html);
          final chapter = FlowChapter(
            index: 0,
            title: 'Shared table borders',
            text: parsed.text,
            blocks: parsed.blocks,
          );
          final index = FlowTextIndex(chapter);
          final oldIndex = FlowTextIndex(
            FlowChapter(
              index: 0,
              title: chapter.title,
              text: old.text,
              blocks: old.blocks,
            ),
          );
          expect(index.text, oldIndex.text);
          var position = const TextOffsetLocator(chapterIndex: 0, offset: 0);
          TextOffsetLocator? selected;
          String? quote;
          Future<void> pump(double font) async {
            await tester.pumpWidget(
              MaterialApp(
                theme: sourcePreviewTheme(
                  buildFbooksTheme(dark ? Brightness.dark : Brightness.light),
                ),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: RepaintBoundary(
                  key: const Key('chapter-preview'),
                  child: Scaffold(
                    body: FlowChapterRenderer(
                      chapter: chapter,
                      initialPosition: position,
                      preferences: TextReadingPreferences(
                        fontSize: font,
                        direction: dark
                            ? FlowReadingDirection.rightToLeft
                            : FlowReadingDirection.leftToRight,
                        appearance: dark
                            ? TextReadingAppearance.dark
                            : TextReadingAppearance.light,
                      ),
                      onPositionChanged: (value) => position = value,
                      onPaginationChanged: (_) {},
                      onChapterSelected: (_) {},
                      onAnnotate: (value, text, _) async {
                        selected = value;
                        quote = text;
                      },
                    ),
                  ),
                ),
              ),
            );
            await tester.runAsync(() async {
              for (final element
                  in find.byType(ReaderBackgroundImage).evaluate()) {
                final widget = element.widget as ReaderBackgroundImage;
                await precacheImage(
                  MemoryImage(widget.background.bytes),
                  element,
                  onError: (_, _) {},
                );
              }
            });
            await tester.pumpAndSettle();
          }

          await pump(18);
          final tableWidget = tester.widget<FlowTableLayout>(
            find.byType(FlowTableLayout),
          );
          expect(tableWidget.collapsedLayout, isNotNull);
          final table = tester.renderObject<RenderFlowTableLayout>(
            find.byType(FlowTableLayout),
          );
          expect(table.getDryLayout(table.constraints), table.size);
          expect(
            table.size.width,
            lessThan(300),
          ); // table padding is ignored, outer div remains.

          Rect word(String text) {
            final paragraph = tester
                .renderObjectList<RenderParagraph>(find.byType(RichText))
                .singleWhere((p) => p.text.toPlainText().contains(text));
            final start = paragraph.text.toPlainText().indexOf(text);
            return paragraph
                .getBoxesForSelection(
                  TextSelection(
                    baseOffset: start,
                    extentOffset: start + text.length,
                  ),
                )
                .map(
                  (b) => b.toRect().shift(paragraph.localToGlobal(Offset.zero)),
                )
                .reduce((a, b) => a.expandToInclude(b));
          }

          final caption = word('Caption');
          final tableRect = tester.getRect(find.byType(FlowTableLayout));
          expect(caption.bottom, lessThan(tableRect.top));
          expect(
            await readSourcePreviewPixel(
              tester,
              const Key('chapter-preview'),
              tableRect.topLeft + const Offset(.5, .5),
            ),
            const Color(0xff909ca7), // inset 在合并模式按 ridge 绘制的浅色面。
          );
          await captureSourcePreview(
            tester,
            const Key('chapter-preview'),
            '/tmp/fbooks-collapsed-chapter-$width-$dark.png',
          );

          for (final reverse in [false, true]) {
            selected = null;
            quote = null;
            final start = word(reverse ? 'Gamma' : 'Alpha');
            final end = word(reverse ? 'Alpha' : 'Gamma');
            await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
            final gesture = await tester.startGesture(
              Offset(
                reverse ? start.right - .1 : start.left + .1,
                start.center.dy,
              ),
              kind: PointerDeviceKind.mouse,
            );
            await gesture.moveTo(
              Offset(reverse ? end.left + .1 : end.right - .1, end.center.dy),
            );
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
            expect(selected, isNotNull, reason: 'reverse=$reverse');
            final range = selected!.textRange!;
            expect(index.validate(range), TextRangeStatus.resolved);
            expect(oldIndex.validate(range), TextRangeStatus.resolved);
            expect(FlowTextIndex.normalize(quote!), 'AlphaBetaGamma');
            expect(range.start, index.text.indexOf('Alpha'));
            expect(range.end, range.start + 'AlphaBetaGamma'.length);
          }
          await pump(24);
          expect(table.getDryLayout(table.constraints), table.size);
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      );
    }
  }
}
