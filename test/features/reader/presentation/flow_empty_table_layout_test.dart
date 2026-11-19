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
    raster = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
        .asUint8List();
    image.dispose();
    picture.dispose();
  });
  for (final width in [390.0, 800.0, 1280.0]) {
    for (final dark in [false, true]) {
      testWidgets(
        'empty cells hide paint and retain geometry width=$width dark=$dark',
        (tester) async {
          tester.view.physicalSize = Size(width, 1024);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          late FlowChapter chapter;
          var position = const TextOffsetLocator(chapterIndex: 0, offset: 0);
          TextOffsetLocator? selected;
          String? quote;
          Future<void> pump(bool hide, {bool damaged = false}) async {
            final mode = hide ? 'hide' : 'show';
            final direction = dark ? 'rtl' : 'ltr';
            final tail = List.generate(
              60,
              (i) =>
                  '<p>Tail $i. Reading anchors stay stable after empty-cell paint changes.</p>',
            ).join();
            final parsed = parseFlowHtml(
              '''
            <style>table{empty-cells:$mode;border-spacing:6px}
            td{padding:8px;border:2px solid #6688aa;background:#446688 url(cell.png) center/cover no-repeat}</style>
            <table dir="$direction"><tr><td rowspan="0"> <!--nothing--> </td><td id="a">Alpha</td></tr>
            <tr><td><span></span></td></tr>
            <tr><td><br></td><td style="white-space:pre">  </td></tr>
            <tr><td></td><td id="b">Beta</td></tr></table>
            <p>Empty row below.</p><table dir="$direction"><tr><td></td><td></td></tr></table>$tail
          ''',
              preserveBlockStyles: true,
              resolveImage: (_) =>
                  damaged ? Uint8List.fromList([1, 2, 3]) : raster,
            );
            chapter = FlowChapter(
              index: 0,
              title: 'Empty cells',
              text: parsed.text,
              blocks: parsed.blocks,
            );
            await tester.pumpWidget(
              MaterialApp(
                theme: sourcePreviewTheme(
                  buildFbooksTheme(dark ? Brightness.dark : Brightness.light),
                ),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: RepaintBoundary(
                  key: const Key('empty-preview'),
                  child: Scaffold(
                    body: FlowChapterRenderer(
                      chapter: chapter,
                      initialPosition: position,
                      preferences: TextReadingPreferences(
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
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 30)),
            );
            await tester.pumpAndSettle();
          }

          List<RenderFlowTableCell> cells() => tester
              .renderObjectList<RenderFlowTableCell>(
                find.byType(FlowTableCellBox),
              )
              .toList();
          List<Rect> rects() => [
            for (final cell in cells())
              cell.localToGlobal(Offset.zero) & cell.size,
          ];
          Future<Color> pixel(Offset point) =>
              readSourcePreviewPixel(tester, const Key('empty-preview'), point);
          await pump(false);
          final index = FlowTextIndex(chapter);
          final shown = rects();
          final painted = await pixel(shown.first.center);
          final paper = await pixel(const Offset(5, 70));
          expect(painted, isNot(paper));
          expect(find.byType(ReaderBackgroundImage), findsNWidgets(9));
          await pump(true);
          expect(rects(), shown);
          expect(FlowTextIndex(chapter).revision, index.revision);
          expect(find.byType(ReaderBackgroundImage), findsNWidgets(5));
          for (final cell in [0, 5, 7, 8]) {
            expect(await pixel(rects()[cell].center), paper);
          }
          expect(await pixel(rects()[2].center), painted);
          for (final table in tester.renderObjectList<RenderFlowTableLayout>(
            find.byType(FlowTableLayout),
          )) {
            expect(table.getDryLayout(table.constraints), table.size);
          }
          await captureSourcePreview(
            tester,
            const Key('empty-preview'),
            '/tmp/fbooks-empty-table-$width-$dark.png',
          );
          await pump(true, damaged: true);
          expect(await pixel(rects().first.center), paper);
          expect(rects(), shown);
          await pump(false);
          expect(await pixel(rects().first.center), painted);
          expect(rects(), shown);
          await pump(true);
          Rect word(String text) {
            final box = tester
                .renderObjectList<RenderParagraph>(find.byType(RichText))
                .singleWhere((p) => p.text.toPlainText() == text);
            return box
                .getBoxesForSelection(
                  TextSelection(baseOffset: 0, extentOffset: text.length),
                )
                .single
                .toRect()
                .shift(box.localToGlobal(Offset.zero));
          }

          for (final reverse in [false, true]) {
            selected = null;
            final from = word(reverse ? 'Beta' : 'Alpha');
            final to = word(reverse ? 'Alpha' : 'Beta');
            await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
            final gesture = await tester.startGesture(
              Offset(
                reverse ? from.right - .1 : from.left + .1,
                from.center.dy,
              ),
              kind: PointerDeviceKind.mouse,
            );
            await gesture.moveTo(
              Offset(reverse ? to.left + .1 : to.right - .1, to.center.dy),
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
            expect(selected, isNotNull);
            expect(
              index.validate(selected!.textRange!),
              TextRangeStatus.resolved,
            );
            expect(FlowTextIndex.normalize(quote!), 'AlphaBeta');
            expect(selected!.textRange!.start, 0);
            expect(selected!.textRange!.end, 9);
          }
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      );
    }
  }
}
