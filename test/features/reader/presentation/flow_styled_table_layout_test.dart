import 'dart:ui' as ui;

import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/reader/presentation/flow_table_layout.dart';
import 'package:fbooks/features/reader/presentation/reader_formula.dart';
import 'package:fbooks/features/reader/presentation/reader_background_image.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/source_visual_capture.dart';

Future<Color> pixelAt(WidgetTester tester, Offset global) =>
    readSourcePreviewPixel(tester, const Key('table-preview'), global);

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
  testWidgets('overlap and column overflow retain readable dense cells', (
    tester,
  ) async {
    for (final source
        in [
          '<table><colgroup span="2" style="width:1000px"></colgroup><tr style="height:80px"><td>A</td><td rowspan="2">B</td></tr><tr style="height:80px"><td colspan="2">C</td></tr></table>',
          '<table><tr><td colspan="1000">A</td><td colspan="1000">B</td><td colspan="1000">C</td><td colspan="1000">D</td><td colspan="97">E</td></tr></table>',
        ].expand(
          (source) => [
            source,
            source.replaceFirst(
              '<table>',
              '<table style="border-collapse:collapse;border:4px solid red;padding:8px">',
            ),
          ],
        )) {
      final parsed = parseFlowHtml(source, preserveBlockStyles: true);
      await tester.pumpWidget(
        MaterialApp(
          theme: sourcePreviewTheme(buildFbooksTheme(Brightness.light)),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: FlowChapterRenderer(
              chapter: FlowChapter(
                index: 0,
                title: 'Fallback table',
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
      );
      await tester.pumpAndSettle();
      final widget = tester.widget<FlowTableLayout>(
        find.byType(FlowTableLayout),
      );
      expect(widget.grid, isNull);
      expect(widget.collapsedLayout, isNull);
      if (source.contains('rowspan="2"')) {
        for (final cell in tester.renderObjectList<RenderFlowTableCell>(
          find.byType(FlowTableCellBox),
        )) {
          expect(cell.size.height, greaterThanOrEqualTo(80));
        }
      }
      for (final word in ['A', 'B', 'C']) {
        expect(
          tester
              .renderObjectList<RenderParagraph>(find.byType(RichText))
              .where((p) => p.text.toPlainText() == word),
          hasLength(1),
        );
      }
      expect(tester.getSize(find.byType(FlowTableLayout)).width, lessThan(390));
      expect(tester.takeException(), isNull);
    }
  });
  testWidgets(
    'styled cells retain intrinsic-safe formula layout and readable following text',
    (tester) async {
      final parsed = parseFlowHtml(
        '<table><tr><td rowspan="2" style="padding:2%;border:1px solid #6688aa"><math><msqrt><mi>x</mi></msqrt></math></td>'
        '<td colspan="2" style="padding:1em"><math><mfenced><mfrac><mi>a</mi><mi>b</mi></mfrac></mfenced></math></td></tr>'
        '<tr><td>Second row</td><td>Next</td></tr></table><p>After</p>',
        preserveBlockStyles: true,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: sourcePreviewTheme(buildFbooksTheme(Brightness.light)),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: FlowChapterRenderer(
              chapter: FlowChapter(
                index: 0,
                title: 'Formula table',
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
      );
      await tester.pumpAndSettle();
      expect(find.byType(ReaderFormula), findsNWidgets(2));
      expect(find.text('After'), findsOneWidget);
      final table = tester.renderObject<RenderFlowTableLayout>(
        find.byType(FlowTableLayout),
      );
      expect(table.size.width.isFinite, isTrue);
      expect(table.size.height, greaterThan(0));
      // 公式依赖的干布局用零子基线估算，实际合并尺寸必须仍由真实布局决定。
      final estimate = table.getDryLayout(table.constraints);
      expect(estimate.width, table.size.width);
      expect(estimate.height.isFinite, isTrue);
      expect(estimate.height, greaterThanOrEqualTo(table.size.height));
      for (final cell in tester.renderObjectList<RenderFlowTableCell>(
        find.byType(FlowTableCellBox),
      )) {
        expect(cell.contentRect.top, greaterThanOrEqualTo(0));
        expect(
          cell.contentRect.bottom,
          lessThanOrEqualTo(cell.size.height + .001),
        );
      }
      expect(tester.takeException(), isNull);
    },
  );
  for (final width in [390.0, 800.0, 1280.0]) {
    for (final dark in [false, true]) {
      for (final merged in [false, true]) {
        testWidgets(
          'styled table paints, scrolls, selects and recovers image width=$width dark=$dark merged=$merged',
          (tester) async {
            tester.view.physicalSize = Size(width, 1024);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final direction = dark ? 'rtl' : 'ltr';
            final fallbackDirection = direction == 'rtl' ? 'ltr' : 'rtl';
            final cssDirection = direction == 'rtl' ? r'\72 tl' : r'\6c tr';
            final words = List.filled(32, 'wide').join(' ');
            final headerSpan = merged ? 'rowspan="0"' : '';
            final wideSpan = merged ? 'colspan="2"' : '';
            final rowBackground = merged
                ? 'background-color:rgba(32,128,64,.2);'
                : '';
            final tail = List.generate(
              60,
              (i) =>
                  '<p>Tail $i. Reading anchors stay stable across table reflow.</p>',
            ).join();
            final source =
                '<table dir="$fallbackDirection" style="direction:$cssDirection;border-spacing:.5em .25em"><tr>'
                '<th $headerSpan style="padding:1em 1e0%;border:2px outset #6688aa;background:rgba(48,96,144,.5) url(cell.png) right bottom/contain no-repeat;vertical-align:top">Alpha title</th>'
                '<td $wideSpan style="height:6em;padding:.5em;border-inline-start:3px inset #884422;text-align:left;vertical-align:bottom">Start $words Omega</td></tr>'
                '<tr><td style="$rowBackground padding:0;border:1px ridge #6688aa">Three<br>Line<br>Text</td>'
                '<td style="padding:3px 1em;background-color:rgba(32,128,64,.2);text-align:right">Beta</td></tr></table>'
                '<p>Selection below.</p><table dir="$fallbackDirection" style="direction:$cssDirection;border-spacing:0"><colgroup style="width:8em"><col style="width:6em"><col></colgroup><tr style="height:4em">'
                '<td style="width:8em;padding:3px;border:1px solid #6688aa">PickAlpha</td>'
                '<td style="padding:3px;border:1px solid #6688aa">PickOmega</td></tr></table>$tail';
            late FlowChapter chapter;
            var position = const TextOffsetLocator(chapterIndex: 0, offset: 0);
            FlowPagination? pages;
            TextOffsetLocator? selected;
            String? quote;
            Future<void> pump(bool damaged, double fontSize) async {
              final parsed = parseFlowHtml(
                source,
                preserveBlockStyles: true,
                resolveImage: (_) =>
                    damaged ? Uint8List.fromList([1, 2, 3]) : raster,
              );
              chapter = FlowChapter(
                index: 0,
                title: 'Styled tables',
                text: parsed.text,
                blocks: parsed.blocks,
              );
              await tester.pumpWidget(
                MaterialApp(
                  theme: sourcePreviewTheme(
                    buildFbooksTheme(dark ? Brightness.dark : Brightness.light),
                  ),
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  home: RepaintBoundary(
                    key: const Key('table-preview'),
                    child: Scaffold(
                      body: FlowChapterRenderer(
                        chapter: chapter,
                        initialPosition: position,
                        preferences: TextReadingPreferences(
                          fontSize: fontSize,
                          direction: dark
                              ? FlowReadingDirection.rightToLeft
                              : FlowReadingDirection.leftToRight,
                          appearance: dark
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
                ),
              );
              await tester.pumpAndSettle();
              final context = tester.element(find.byType(FlowChapterRenderer));
              final backgrounds = tester
                  .widgetList<ReaderBackgroundImage>(
                    find.byType(ReaderBackgroundImage),
                  )
                  .toList();
              expect(backgrounds, isNotEmpty);
              // 等实际背景解码完成，固定延时不能保证并发全量中的像素已就绪。
              await tester.runAsync(() async {
                await Future.wait([
                  for (final background in backgrounds)
                    precacheImage(
                      MemoryImage(background.background.bytes),
                      context,
                      onError: (_, _) {},
                    ),
                ]);
              });
              await tester.pumpAndSettle();
            }

            List<RenderFlowTableCell> cells() => tester
                .renderObjectList<RenderFlowTableCell>(
                  find.byType(FlowTableCellBox),
                )
                .toList();
            RenderParagraph paragraph(String word) => tester
                .renderObjectList<RenderParagraph>(find.byType(RichText))
                .firstWhere((p) => p.text.toPlainText().contains(word));
            Rect wordRect(String word) {
              final p = paragraph(word);
              final start = p.text.toPlainText().indexOf(word);
              final box = p
                  .getBoxesForSelection(
                    TextSelection(
                      baseOffset: start,
                      extentOffset: start + word.length,
                    ),
                  )
                  .single
                  .toRect();
              return box.shift(p.localToGlobal(Offset.zero));
            }

            Offset imagePoint() {
              final box = cells().first;
              return box.localToGlobal(
                Offset(box.size.width - 5, box.size.height - 5),
              );
            }

            await pump(false, 18);
            final index = FlowTextIndex(chapter);
            final table = tester
                .renderObjectList<RenderFlowTableLayout>(
                  find.byType(FlowTableLayout),
                )
                .first;
            final header = cells().first;
            expect(cells()[1].size.height, closeTo(126, .001));
            expect(cells()[4].size.height, closeTo(72, .001));
            expect(cells()[5].size.height, closeTo(72, .001));
            // 列宽是下限，默认测试字体也必须允许正文撑宽。
            double columnWidth(String word, double minimum) =>
                (paragraph(word).getMaxIntrinsicWidth(double.infinity) + 8)
                    .clamp(minimum, double.infinity);
            expect(
              cells()[4].size.width,
              closeTo(columnWidth('PickAlpha', 152), .001),
            );
            expect(
              cells()[5].size.width,
              closeTo(columnWidth('PickOmega', 144), .001),
            );
            final reference =
                (header.constraints as FlowTableCellConstraints).tableWidth;
            expect(reference, table.logicalWidth);
            expect(
              tester
                  .renderObjectList<RenderFlowTableCell>(
                    find.byType(FlowTableCellBox),
                  )
                  .length,
              6,
            );
            final headerOrigin = header.localToGlobal(Offset.zero);
            final nextOrigin = cells()[1].localToGlobal(Offset.zero);
            expect(
              dark
                  ? headerOrigin.dx - nextOrigin.dx - cells()[1].size.width
                  : nextOrigin.dx - headerOrigin.dx - header.size.width,
              closeTo(9, .1),
            );
            expect(
              cells()[2].localToGlobal(Offset.zero).dy -
                  (merged ? cells()[1] : header).localToGlobal(Offset.zero).dy -
                  (merged ? cells()[1] : header).size.height,
              closeTo(4.5, .1),
            );
            expect(header.contentRect.left, closeTo(2 + reference * .01, .1));
            expect(header.contentRect.top, 20);
            expect(
              cells()[1].contentRect.bottom,
              closeTo(cells()[1].size.height - 9, .1),
            );
            final good = await pixelAt(tester, imagePoint());
            expect(good.r, greaterThan(good.b));
            final beta = cells()[merged ? 2 : 3];
            expect(cells()[3].size.height, cells()[2].size.height);
            final rowColor = await pixelAt(
              tester,
              beta.localToGlobal(
                Offset(dark ? beta.size.width - 5 : 5, beta.size.height - 5),
              ),
            );
            expect(rowColor.g, greaterThan(rowColor.r));
            expect(
              await pixelAt(
                tester,
                header.localToGlobal(Offset(1, header.size.height / 2)),
              ),
              const Color(0xff9cb2c8), // outset 左侧的浅色面。
            );
            await captureSourcePreview(
              tester,
              const Key('table-preview'),
              merged
                  ? '/tmp/fbooks-merged-table-$width-$dark.png'
                  : '/tmp/fbooks-styled-table-$width-$dark.png',
            );
            await pump(true, 18);
            final failed = await pixelAt(tester, imagePoint());
            expect(failed.b, greaterThan(failed.r));
            expect(tester.takeException(), isNull);
            await pump(false, 18);
            expect(await pixelAt(tester, imagePoint()), good);
            for (final (from, to, expected) in [
              if (merged)
                (
                  'Alpha',
                  'Three',
                  ['AlphatitleStart', 'wide' * 32, 'OmegaThree'].join(),
                ),
              ('PickAlpha', 'PickOmega', 'PickAlphaPickOmega'),
            ]) {
              for (final reverse in [false, true]) {
                selected = null;
                quote = null;
                final start = wordRect(reverse ? to : from);
                final end = wordRect(reverse ? from : to);
                await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
                final gesture = await tester.startGesture(
                  Offset(
                    reverse ? start.right - .1 : start.left + .1,
                    start.center.dy,
                  ),
                  kind: PointerDeviceKind.mouse,
                );
                await gesture.moveTo(
                  Offset(
                    reverse ? end.left + .1 : end.right - .1,
                    end.center.dy,
                  ),
                );
                await gesture.up();
                await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
                await tester.pumpAndSettle();
                final area = find.byType(SelectionArea);
                final state = tester.state<SelectionAreaState>(area);
                final menu =
                    tester.widget<SelectionArea>(area).contextMenuBuilder!(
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
                expect(FlowTextIndex.normalize(quote!), expected);
                expect(selected!.textRange!.start, index.text.indexOf(from));
              }
            }
            final scroll = tester
                .stateList<ScrollableState>(find.byType(Scrollable))
                .firstWhere(
                  (state) =>
                      (state.widget.axisDirection == AxisDirection.left ||
                          state.widget.axisDirection == AxisDirection.right) &&
                      state.position.maxScrollExtent > 0,
                );
            final viewport = scroll.context.findRenderObject()! as RenderBox;
            final initialPage = pages!.pageIndex;
            final swipes =
                (scroll.position.maxScrollExtent / viewport.size.width).ceil() +
                3;
            for (
              var i = 0;
              i < swipes &&
                  scroll.position.pixels < scroll.position.maxScrollExtent - .1;
              i++
            ) {
              await tester.dragFrom(
                viewport.localToGlobal(viewport.size.center(Offset.zero)),
                Offset((dark ? 1 : -1) * viewport.size.width * 1.5, 0),
              );
              await tester.pumpAndSettle();
            }
            expect(scroll.position.pixels, greaterThan(0));
            final target = wordRect(dark ? 'Start' : 'Omega');
            final viewportRect =
                viewport.localToGlobal(Offset.zero) & viewport.size;
            expect(target.left, greaterThanOrEqualTo(viewportRect.left - .1));
            expect(target.right, lessThanOrEqualTo(viewportRect.right + .1));
            expect(pages!.pageIndex, initialPage);
            expect(pages!.pageCount, greaterThan(1));
            pages!.onPageSelected(1);
            await tester.pumpAndSettle();
            final before = position.textRange!;
            await pump(false, 24);
            expect(cells()[4].size.height, closeTo(96, .001));
            expect(
              cells()[4].size.width,
              closeTo(columnWidth('PickAlpha', 200), .001),
            );
            final resizedTable = tester
                .renderObjectList<RenderFlowTableLayout>(
                  find.byType(FlowTableLayout),
                )
                .first;
            expect(
              resizedTable.logicalWidth -
                  resizedTable.getMaxIntrinsicWidth(double.infinity),
              closeTo(0, .1),
            );
            final firstOrigin = cells()[0].localToGlobal(Offset.zero);
            final secondOrigin = cells()[1].localToGlobal(Offset.zero);
            expect(
              dark
                  ? firstOrigin.dx - secondOrigin.dx - cells()[1].size.width
                  : secondOrigin.dx - firstOrigin.dx - cells()[0].size.width,
              closeTo(12, .1),
            );
            expect(position.textRange!.start, before.start);
            expect(position.textRange!.revision, before.revision);
            expect(tester.takeException(), isNull);
          },
          variant: TargetPlatformVariant.only(TargetPlatform.macOS),
        );
      }
    }
  }
}
