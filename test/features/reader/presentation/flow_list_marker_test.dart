import '../../../support/source_visual_capture.dart';

import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/reader/presentation/flow_margin_layout.dart';
import 'package:fbooks/features/reader/presentation/reader_background_image.dart';
import 'package:fbooks/features/reader/presentation/flow_text_decoration.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

void main() {
  setUpAll(loadSourcePreviewFonts);
  testWidgets(
    'none list slot preserves plain paragraph glyph geometry across line heights',
    (tester) async {
      tester.view.physicalSize = const Size(390, 820);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final height in [1.0, 1.7, 2.2]) {
        List<Rect>? baseline;
        for (final list in [false, true]) {
          final source = list
              ? '<ol dir="rtl" style="list-style-type:none"><li>Alpha one. Long paragraph wraps across several lines in a narrow viewport.</li><li>Beta two. The second paragraph keeps the same shape.</li></ol>'
              : '<div dir="rtl"><p>Alpha one. Long paragraph wraps across several lines in a narrow viewport.</p><p>Beta two. The second paragraph keeps the same shape.</p></div>';
          final parsed = parseFlowHtml(
            source,
            listMarkerMode: FlowListMarkerMode.decoration,
          );
          await tester.pumpWidget(
            MaterialApp(
              theme: sourcePreviewTheme(ThemeData()),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: FlowChapterRenderer(
                  chapter: FlowChapter(
                    index: 0,
                    title: 'Geometry',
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
            ),
          );
          await tester.pumpAndSettle();
          final rects = <Rect>[];
          for (final word in ['Alpha', 'Beta']) {
            final paragraph = tester
                .renderObjectList<RenderParagraph>(find.byType(RichText))
                .firstWhere((p) => p.text.toPlainText().contains(word));
            final offset = paragraph.text.toPlainText().indexOf(word);
            rects.add(paragraph.localToGlobal(Offset.zero) & paragraph.size);
            rects.add(
              paragraph
                  .getBoxesForSelection(
                    TextSelection(
                      baseOffset: offset,
                      extentOffset: offset + word.length,
                    ),
                  )
                  .first
                  .toRect()
                  .shift(paragraph.localToGlobal(Offset.zero)),
            );
          }
          if (!list) {
            baseline = rects;
          } else {
            expect(rects, baseline);
          }
          expect(tester.takeException(), isNull);
        }
      }
    },
  );
  for (final width in [390.0, 800.0, 1280.0]) {
    for (final rtl in [false, true]) {
      for (final image in [
        'none',
        'inside',
        'outside',
        'inside-damaged',
        'outside-damaged',
        'background',
        'background-damaged',
        'padding',
        'padding-damaged',
        'logical-padding',
        'logical-padding-damaged',
        'border',
        'border-damaged',
        'logical-border',
        'logical-border-damaged',
        'logical-margin',
        'logical-margin-damaged',
        'text-alpha',
        'text-position-inside',
        'text-position-outside',
        'text-position-initial',
        'text-position-outside-pad',
        'text-roman',
        'text-cjk',
        'text-greek',
        'text-kana',
        'text-arabic',
        'text-armenian',
        'text-georgian',
        'text-hebrew',
        'text-stem',
        'text-chinese-formal',
        'text-japanese',
        'text-korean',
        'text-ethiopic',
        'text-custom',
        'text-custom-media',
        'text-custom-space',
        'text-custom-empty',
        'text-custom-pad',
        'text-custom-extends',
        'text-custom-missing',
        'text-custom-escaped',
        'custom-damaged',
        'text-none',
        'alpha-damaged',
        'roman-damaged',
      ]) {
        testWidgets(
          'decorative numbering excludes selection and preserves reflow range width=$width rtl=$rtl image=$image',
          (tester) async {
            tester.view.physicalSize = Size(width, 820);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            const png =
                'iVBORw0KGgoAAAANSUhEUgAAAAIAAAADCAYAAAC56t6BAAAAEUlEQVR4nGNwTOn5D8IMGAwAqiUNIaGw7yQAAAAASUVORK5CYII=';
            final textOnly = image == 'none' || image.startsWith('text-');
            final counterType = switch (image) {
              'text-alpha' || 'alpha-damaged' => 'upper-alpha',
              'text-position-inside' ||
              'text-position-outside' ||
              'text-position-initial' => 'decimal',
              'text-roman' || 'roman-damaged' => 'upper-roman',
              'text-cjk' => 'cjk-decimal',
              'text-greek' => 'lower-greek',
              'text-kana' => 'hiragana',
              'text-arabic' => 'arabic-indic',
              'text-armenian' => 'lower-armenian',
              'text-georgian' => 'georgian',
              'text-hebrew' => 'hebrew',
              'text-stem' => 'cjk-heavenly-stem',
              'text-chinese-formal' => 'simp-chinese-formal',
              'text-japanese' => 'japanese-formal',
              'text-korean' => 'korean-hangul-formal',
              'text-ethiopic' => 'ethiopic-numeric',
              'text-custom' || 'custom-damaged' => 'Binary',
              'text-custom-media' => 'Media',
              'text-custom-space' => 'Spaced',
              'text-custom-empty' => 'Empty',
              'text-custom-pad' || 'text-position-outside-pad' => 'Padded',
              'text-custom-extends' => 'Extended',
              'text-custom-missing' => 'Missing',
              'text-custom-escaped' => r'\45 scaped',
              'text-none' => 'none',
              _ => null,
            };
            final rasterStyle = textOnly
                ? ''
                : 'list-style-image:url(data:image/png;base64,${image.endsWith('damaged') ? 'AQID' : png});list-style-position:${image.startsWith('inside') ? 'inside' : 'outside'}';
            final positionStyle = image.startsWith('text-position-')
                ? 'list-style-position:${image.endsWith('inside')
                      ? 'inside'
                      : image.endsWith('initial')
                      ? 'initial'
                      : 'outside'};'
                : '';
            final imageStyle =
                '$rasterStyle;$positionStyle${counterType == null ? '' : 'list-style-type:$counterType'}';
            const counterStyles =
                '<style>'
                '@counter-style Binary {system:numeric;symbols:"0" "1";prefix:"[";suffix:"]";}'
                '@counter-style Spaced {system:numeric;symbols:"0" "1";suffix:")  ";}'
                '@counter-style Empty {system:cyclic;symbols:"";suffix:"";}'
                '@counter-style Padded {system:numeric;symbols:"0" "1";pad:6 "0";suffix:":";}'
                '@counter-style Extended {system:extends Padded;prefix:"[";suffix:"] ";}'
                '@media screen {@media all {@counter-style Media {system:extends Binary;}}}'
                '@media print {@counter-style Media {system:cyclic;symbols:"bad";}}'
                r'@counter-style \45 scaped {system:extends Padded;prefix:"(";suffix:")";}'
                '</style>';
            final content =
                '<ol start="7" style="$imageStyle" dir="${rtl ? 'rtl' : 'ltr'}"><li>Alpha one.</li><li value="12">Beta two.</li></ol>${List.generate(60, (i) => '<p>Tail $i. ${'A long paragraph retains stable text across pagination and font changes. ' * 3}</p>').join()}';
            final hasLogicalPadding = image.startsWith('logical-padding');
            final hasLogicalBorder = image.startsWith('logical-border');
            final hasMargin = image.startsWith('logical-margin');
            final hasLogical =
                hasLogicalPadding || hasLogicalBorder || hasMargin;
            final hasBorder = image.startsWith('border') || hasLogicalBorder;
            final hasPadding =
                image.startsWith('padding') || hasLogical || hasBorder;
            final hasBox = image.startsWith('background') || hasPadding;
            final paddingStyle = hasLogicalPadding
                ? 'padding-block:18px 1em;padding-inline-start:12px;padding-inline-end:5%;'
                : 'padding:18px 5% 1em 12px;';
            final marginStyle = hasMargin
                ? 'margin-block:24px -18px;margin-inline:2% -5px;'
                : '';
            final borderColor = rtl ? '#90caf9' : '#165b96';
            final borderEdges = hasLogicalBorder
                ? 'border-inline:4px solid $borderColor;border-inline-end-width:2px;border-block:3px solid $borderColor;'
                : 'border:4px solid $borderColor;';
            final borderStyle = hasBorder
                ? '${borderEdges}background-color:${rtl ? '#16324f' : '#dbeafe'};'
                : '';
            final bodySource = hasBox
                ? '<div style="$marginStyle${hasPadding ? paddingStyle : ''}background:url(data:image/png;base64,${image.endsWith('damaged') ? 'AQID' : png}) center / cover no-repeat;$borderStyle">${hasPadding ? content.replaceFirst('Alpha', '<a href="#beta">Alpha</a>') : content}</div>'
                : content;
            final source = '$counterStyles$bodySource';
            final parsed = parseFlowHtml(
              source,
              preserveBlockStyles: true,
              resolveLink: (ref) => ref == '#beta'
                  ? const FlowLinkTarget(chapterIndex: 0, anchor: 'beta')
                  : null,
              listMarkerMode: FlowListMarkerMode.decoration,
            );
            if (hasBox) {
              expect(parsed.blocks, hasLength(1));
              expect(parsed.blocks.single.kind, FlowBlockKind.group);
              expect(
                parsed.text,
                parseFlowHtml(
                  content,
                  listMarkerMode: FlowListMarkerMode.decoration,
                ).text,
              );
            }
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
            FlowLinkTarget? followed;
            Future<void> pump({double fontSize = 18, bool? rootRtl}) async {
              await tester.pumpWidget(
                MaterialApp(
                  theme: sourcePreviewTheme(
                    ThemeData(
                      brightness: rtl ? Brightness.dark : Brightness.light,
                    ),
                  ),
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  home: Scaffold(
                    body: RepaintBoundary(
                      key: const Key('semantic-list-preview'),
                      child: FlowChapterRenderer(
                        chapter: chapter,
                        initialPosition: position,
                        preferences: TextReadingPreferences(
                          fontSize: fontSize,
                          direction: hasLogical && (rootRtl ?? rtl)
                              ? FlowReadingDirection.rightToLeft
                              : FlowReadingDirection.automatic,
                          appearance: rtl
                              ? TextReadingAppearance.dark
                              : TextReadingAppearance.light,
                        ),
                        onPositionChanged: (value) => position = value,
                        onPaginationChanged: (value) => pages = value,
                        onChapterSelected: (_) {},
                        onLinkSelected: (target) => followed = target,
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
              if (!textOnly) {
                await tester.runAsync(() async {
                  for (final element
                      in find.byType(ReaderBackgroundImage).evaluate()) {
                    final background =
                        (element.widget as ReaderBackgroundImage).background;
                    await precacheImage(
                      MemoryImage(background.bytes),
                      element,
                      onError: (_, _) {},
                    );
                  }
                  for (final element in find.byType(Image).evaluate()) {
                    await precacheImage(
                      (element.widget as Image).image,
                      element,
                      onError: (_, _) {},
                    );
                  }
                });
                await tester.pumpAndSettle();
              }
            }

            await pump();
            Border logicalBorder() => tester
                .widgetList<FlowMarginLayout>(find.byType(FlowMarginLayout))
                .map((w) => w.decoration)
                .whereType<BoxDecoration>()
                .map((d) => d.border)
                .whereType<Border>()
                .firstWhere(
                  (b) => b.top.width == 3 && b.top.style == BorderStyle.solid,
                );
            if (hasLogicalBorder) {
              expect(logicalBorder().left.width, rtl ? 2 : 4);
              expect(logicalBorder().right.width, rtl ? 4 : 2);
            }
            if (textOnly) {
              final markers = switch (image) {
                'text-alpha' => ['G. ', 'L. '],
                'text-roman' => ['VII. ', 'XII. '],
                'text-cjk' => ['七、 ', '一二、 '],
                'text-greek' => ['η. ', 'μ. '],
                'text-kana' => ['き、 ', 'し、 '],
                'text-arabic' => ['٧. ', '١٢. '],
                'text-armenian' => ['է. ', 'ժբ. '],
                'text-georgian' => ['ზ. ', 'იბ. '],
                'text-hebrew' => ['ז. ', 'יב. '],
                'text-stem' => ['庚、 ', '12、 '],
                'text-chinese-formal' => ['柒、 ', '壹拾贰、 '],
                'text-japanese' => ['七、 ', '壱拾弐、 '],
                'text-korean' => ['칠, ', '일십이, '],
                'text-ethiopic' => ['፯/ ', '፲፪/ '],
                'text-custom' || 'text-custom-media' => ['[111]', '[1100]'],
                'text-custom-space' => ['111)  ', '1100)  '],
                'text-custom-empty' => <String>[],
                'text-custom-pad' ||
                'text-position-outside-pad' => ['000111:', '001100:'],
                'text-custom-extends' => ['[000111] ', '[001100] '],
                'text-custom-missing' => ['7. ', '12. '],
                'text-custom-escaped' => ['(000111)', '(001100)'],
                'text-none' => <String>[],
                _ => ['7. ', '12. '],
              };
              for (final marker in markers) {
                expect(find.text(marker), findsOneWidget);
                if (image.startsWith('text-position-') &&
                    image != 'text-position-inside') {
                  final rect = tester.getRect(find.text(marker));
                  expect(rect.left, greaterThanOrEqualTo(24 - .01));
                  expect(rect.right, lessThanOrEqualTo(width - 24 + .01));
                }
              }
              expect(find.byType(Image), findsNothing);
              expect(
                find.byType(FlowTextDecoration),
                findsNWidgets(markers.length),
              );
            } else {
              expect(find.byType(Image), findsNWidgets(2));
              if (!image.endsWith('damaged')) {
                expect(find.byType(RawImage), findsNWidgets(2));
                expect(
                  tester
                      .widgetList<RawImage>(find.byType(RawImage))
                      .every((widget) => widget.image != null),
                  isTrue,
                );
              }
              expect(
                tester.getSize(find.byType(Image).first),
                const Size(18, 18),
              );
            }
            final body = tester
                .renderObjectList<RenderParagraph>(find.byType(RichText))
                .firstWhere((p) => p.text.toPlainText().contains('Alpha one.'));
            final second = tester
                .renderObjectList<RenderParagraph>(find.byType(RichText))
                .firstWhere((p) => p.text.toPlainText().contains('Beta two.'));
            if (hasPadding) {
              final rect = tester.getRect(find.byType(ReaderBackgroundImage));
              final origin = body.localToGlobal(Offset.zero);
              expect(origin.dy - rect.top, closeTo(36, .01));
              expect(origin.dx - rect.left, greaterThanOrEqualTo(12));
            }
            if (image.startsWith('text-position-')) {
              final decoration = tester.renderObject<RenderFlowTextDecoration>(
                find.byType(FlowTextDecoration).first,
              );
              expect(
                decoration.size.width,
                image == 'text-position-inside' ? greaterThan(0) : 0,
              );
            }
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
            if (!textOnly) {
              final markerBounds = tester.getRect(find.byType(Image).first);
              final origin = body.localToGlobal(Offset.zero);
              expect(markerBounds.left, greaterThanOrEqualTo(0));
              expect(markerBounds.right, lessThanOrEqualTo(width));
              if (rtl) {
                expect(
                  markerBounds.left,
                  greaterThanOrEqualTo(origin.dx + firstBox.right),
                );
              } else {
                expect(
                  markerBounds.right,
                  lessThanOrEqualTo(origin.dx + firstBox.left),
                );
              }
              await captureSourcePreview(
                tester,
                const Key('semantic-list-preview'),
                '/tmp/fbooks-semantic-list-${width.toInt()}-$rtl-$image.png',
              );
            }
            if (textOnly && counterType != null) {
              await captureSourcePreview(
                tester,
                const Key('semantic-list-preview'),
                '/tmp/fbooks-semantic-list-${width.toInt()}-$rtl-$image.png',
              );
            }
            final from = body.localToGlobal(
              Offset(firstBox.left + .1, firstBox.center.dy),
            );
            final to = second.localToGlobal(
              Offset(secondBox.right - .1, secondBox.center.dy),
            );
            if (hasPadding) {
              await tester.tapAt(body.localToGlobal(firstBox.center));
              await tester.pumpAndSettle();
              expect(followed?.anchor, 'beta');
            }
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
            await pump(fontSize: 24, rootRtl: hasLogical ? !rtl : null);
            if (hasLogicalPadding) {
              final padding = tester
                  .widget<FlowMarginLayout>(
                    find.byWidgetPredicate(
                      (w) => w is FlowMarginLayout && w.padding.top == 18,
                    ),
                  )
                  .padding;
              final targetWidth = width == 1280 ? 390 : 1280;
              expect(
                padding.left,
                closeTo(!rtl ? (targetWidth - 48) * .05 : 12, .01),
              );
              expect(padding.bottom, 24);
            }
            if (hasLogicalBorder) {
              expect(logicalBorder().left.width, rtl ? 4 : 2);
              expect(logicalBorder().right.width, rtl ? 2 : 4);
            }
            expect(position.textRange!.revision, before.revision);
            expect(position.textRange!.start, before.start);
            expect(tester.takeException(), isNull);
          },
          variant: TargetPlatformVariant.only(TargetPlatform.macOS),
        );
      }
    }
  }
}
