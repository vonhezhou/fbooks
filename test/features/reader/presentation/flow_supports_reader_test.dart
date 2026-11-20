import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/reader/presentation/reader_counter_marker.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/source_visual_capture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadSourcePreviewFonts);
  _register(false);
  _register(true);
  _register(true, descriptors: true);
}

Iterable<FlowBlock> _blocks(Iterable<FlowBlock> blocks) sync* {
  for (final block in blocks) {
    yield block;
    yield* _blocks(block.children);
  }
}

void _register(bool mixed, {bool descriptors = false}) {
  for (final width in [390.0, 800.0, 1280.0]) {
    for (final dark in [false, true]) {
      testWidgets(
        'assessed supports mixed=$mixed descriptors=$descriptors preserve cross-list ranges $width dark=$dark',
        (tester) async {
          tester.view.physicalSize = Size(width, 720);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final background = dark ? '#27313b' : '#eef4ff';
          final body =
              '<p>Before</p><ol start="${descriptors ? -1 : 2}" style="list-style-type:Named"><li class="other\tentry" data-role="urn:entry]#fake.fake-part" data-tags="yes\tword" lang="en">Alpha</li><li value="${descriptors ? -2 : 4}" class="other\tentry" data-role="urn:entry]#fake.fake-part" data-tags="yes\tword" lang="en">Beta</li></ol><p>After</p>';
          const png =
              'iVBORw0KGgoAAAANSUhEUgAAAAIAAAADCAYAAAC56t6BAAAAEUlEQVR4nGNwTOn5D8IMGAwAqiUNIaGw7yQAAAAASUVORK5CYII=';
          final symbols = descriptors
              ? 'system:numeric;symbols:"0" "1";prefix:URL("data:image/png;base64,$png");suffix:URL("data:image/png;base64,$png");negative:URL("data:image/png;base64,$png");pad:3 URL("data:image/png;base64,$png");'
              : mixed
              ? 'system:numeric;symbols:URL("data:image/png;base64,$png") "X";suffix:")";'
              : 'system:cyclic;symbols:"YES";suffix:")";';
          final parsed = parseFlowHtml(
            '''<style>
          @counter-style Named {system:cyclic;symbols:"BASE";suffix:")";}
          @supports (font-weight:700.0) and (padding-inline-start:40px) and (list-style-type:Named) and (text-align:start) and (direction:rtl) and (text-decoration-line:underline) and (background-size:contain) and (background-position:25% 75%) and (background-image:URL(probe.png)) and (background:url(probe.png) center/contain no-repeat scroll padding-box border-box) and (not future-tech(url(probe.png))) and (not (future url(probe.png))) and selector(li:nth-last-\\63 hild(odd)) and selector(li:nth-last-of-\\74 ype(2\\6e/**/+1):/* not head */n\\6f t(|*):/* not head */n\\6f t(/* before */*/* prefix */|/* type */\\64 iv/* after */):/* not head */n\\6f t(/* before */div/**/>/**/.entry[|lang=EN],#missing.note/* after */):/* not head */n\\6f t(/* before */:/* nth head */nth-\\63 hild(3\\6e/**/+0)/* after */):/* not head */n\\6f t([/**/data-\\72 ole/**/^/**/="\\55 RN" \\73])) and selector(:/* root \\70 */r\\6f ot) and selector(p:/* empty */\\65 mpty) and selector(*/* \\70 : ) url(probe.png) */|/* type */\\6c i./* class ) #fake */\\65 ntry/**/[/**/data-\\72 ole/**/|/**/="\\55 RN:ENTRY]#FAKE.FAKE" i][data-tags~=W\\4f RD/**/\\69/**/][data-tags^=YES i][data-tags\$=word s][data-tags*=WORD I][*|LANG|=EN]:/* nth head */nth-\\63 hild(-\\6e /* ) url(probe.png) */+1):nth-of-\\74 ype(/* before */\\4f DD/* after */):/* not head */n\\6f t(|*):/* not head */n\\6f t(/* before */*/* prefix */|/* type */\\64 iv/* after */):/* not head */n\\6f t(/* before */div/**/>/**/.entry[|lang=EN],#missing.note/* after */):/* not head */n\\6f t(/* before */:/* nth head */nth-\\63 hild(3\\6e/**/+0)/* after */):/* not head */n\\6f t([/**/data-\\72 ole/**/^/**/="\\55 RN" \\73])) {
            @media screen {
              @counter-style Named {$symbols}
              ol{padding-inline-start:40px;border:6px groove #557799;background:$background}
              :/* root \\70 */r\\6f ot */* \\70 : ) url(probe.png) */|/* type */\\6c i./* class ) #fake */\\65 ntry/**/[/**/data-\\72 ole/**/|/**/="\\55 RN:ENTRY]#FAKE.FAKE" i][data-tags~=W\\4f RD/**/\\69/**/][data-tags^=YES i][data-tags\$=word s][data-tags*=WORD I][*|LANG|=EN]:/* nth head */nth-\\63 hild(-\\6e /* ) url(probe.png) */+1):nth-of-\\74 ype(/* before */\\4f DD/* after */):/* not head */n\\6f t(|*):/* not head */n\\6f t(/* before */*/* prefix */|/* type */\\64 iv/* after */):/* not head */n\\6f t(/* before */div/**/>/**/.entry[|lang=EN],#missing.note/* after */):/* not head */n\\6f t(/* before */:/* nth head */nth-\\63 hild(3\\6e/**/+0)/* after */):/* not head */n\\6f t([/**/data-\\72 ole/**/^/**/="\\55 RN" \\73]), :/* root \\70 */r\\6f ot */* \\70 : ) url(probe.png) */|/* type */\\6c i./* class ) #fake */\\65 ntry/**/[/**/data-\\72 ole/**/|/**/="\\55 RN:ENTRY]#FAKE.FAKE" i][data-tags~=W\\4f RD/**/\\69/**/][data-tags^=YES i][data-tags\$=word s][data-tags*=WORD I][*|LANG|=EN]:nth-last-\\63 hild(-\\6e/**/+1):nth-last-of-\\74 ype(2\\6e/**/+1):/* not head */n\\6f t(|*):/* not head */n\\6f t(/* before */*/* prefix */|/* type */\\64 iv/* after */):/* not head */n\\6f t(/* before */div/**/>/**/.entry[|lang=EN],#missing.note/* after */):/* not head */n\\6f t(/* before */:/* nth head */nth-\\63 hild(3\\6e/**/+0)/* after */):/* not head */n\\6f t([/**/data-\\72 ole/**/^/**/="\\55 RN" \\73]){font-weight:bold;text-decoration-line:underline}
          @media screen\u000bbad{.entry{font-style:normal}}
          @import "bad.css" screen\u000bbad;
          :scope > body .entry{font-style:italic;font-style:normal\u000bitalic;font-\u000bstyle:normal}
            }
          }
          @supports (display:grid) {@counter-style Named {symbols:"BAD";}}
          @supports (font-weight:bold)or(font-style:italic) {@counter-style Named{symbols:"BAD";}}
          </style>$body''',
            preserveBlockStyles: true,
            listMarkerMode: FlowListMarkerMode.decoration,
          );
          final old = parseFlowHtml(
            body,
            listMarkerMode: FlowListMarkerMode.decoration,
          );
          final chapter = FlowChapter(
            index: 0,
            title: descriptors
                ? 'Counter descriptors'
                : mixed
                ? 'Counter symbols'
                : 'Supports reader',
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
          expect(index.revision, oldIndex.revision);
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
                  key: const Key('supports-preview'),
                  child: Scaffold(
                    body: FlowChapterRenderer(
                      chapter: chapter,
                      initialPosition: position,
                      preferences: TextReadingPreferences(
                        fontSize: font,
                        appearance: dark
                            ? TextReadingAppearance.dark
                            : TextReadingAppearance.light,
                        direction: dark
                            ? FlowReadingDirection.rightToLeft
                            : FlowReadingDirection.leftToRight,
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
            if (mixed) {
              final bytes = _blocks(parsed.blocks)
                  .expand(
                    (block) =>
                        block.markerParts ?? const <FlowListMarkerPart>[],
                  )
                  .whereType<FlowListMarkerRaster>()
                  .map((part) => part.bytes)
                  .toSet();
              final context = tester.element(find.byType(FlowChapterRenderer));
              await tester.runAsync(
                () => Future.wait([
                  for (final image in bytes)
                    precacheImage(MemoryImage(image), context),
                ]),
              );
            }
            await tester.pumpAndSettle();
          }

          await pump(18);
          final paragraphs = tester.renderObjectList<RenderParagraph>(
            find.byType(RichText),
          );
          if (mixed) {
            expect(find.byType(ReaderCounterMarker), findsNWidgets(2));
            expect(
              find.descendant(
                of: find.byType(ReaderCounterMarker),
                matching: find.byType(Image),
              ),
              findsNWidgets(descriptors ? 7 : 3),
            );
          } else {
            expect(
              paragraphs.where((p) => p.text.toPlainText().contains('YES)')),
              hasLength(2),
            );
          }
          expect(
            paragraphs.any(
              (p) =>
                  p.text.toPlainText().contains('BASE)') ||
                  p.text.toPlainText().contains('BAD'),
            ),
            isFalse,
          );
          final alpha = paragraphs.singleWhere(
            (p) => p.text.toPlainText().contains('Alpha'),
          );
          expect(
            alpha.text
                .getSpanForPosition(
                  TextPosition(
                    offset: alpha.text.toPlainText().indexOf('Alpha'),
                  ),
                )
                ?.style
                ?.decoration
                ?.contains(TextDecoration.underline),
            isTrue,
          );
          await captureSourcePreview(
            tester,
            const Key('supports-preview'),
            '/tmp/fbooks-${descriptors
                ? 'counter-descriptors'
                : mixed
                ? 'counter-marker'
                : 'supports-reader'}-$width-$dark.png',
          );
          Rect word(String text) {
            final p = tester
                .renderObjectList<RenderParagraph>(find.byType(RichText))
                .singleWhere((p) => p.text.toPlainText().contains(text));
            final start = p.text.toPlainText().indexOf(text);
            return p
                .getBoxesForSelection(
                  TextSelection(
                    baseOffset: start,
                    extentOffset: start + text.length,
                  ),
                )
                .map((b) => b.toRect().shift(p.localToGlobal(Offset.zero)))
                .reduce((a, b) => a.expandToInclude(b));
          }

          for (final reverse in [false, true]) {
            selected = null;
            quote = null;
            final start = word(reverse ? 'Beta' : 'Alpha');
            final end = word(reverse ? 'Alpha' : 'Beta');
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
            expect(
              index.validate(selected!.textRange!),
              TextRangeStatus.resolved,
            );
            expect(
              oldIndex.validate(selected!.textRange!),
              TextRangeStatus.resolved,
            );
            expect(FlowTextIndex.normalize(quote!), 'AlphaBeta');
            expect(selected!.textRange!.start, index.text.indexOf('Alpha'));
            expect(selected!.textRange!.end, index.text.indexOf('Alpha') + 9);
          }
          await pump(24);
          expect(index.validate(position.textRange!), TextRangeStatus.resolved);
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      );
    }
  }
}
