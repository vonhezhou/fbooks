import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/features/reader/presentation/flow_layout_notice.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final width in [390.0, 800.0, 1280.0]) {
    for (final semantic in [false, true]) {
      testWidgets(
        'layout notice preserves normal selection at width=$width semantic=$semantic',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 844);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          const text = 'Stable text. Source coordinates stay readable.';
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
                    title: 'Layout',
                    text: text,
                    blocks: semantic
                        ? const [
                            FlowBlock.text([FlowInline(text: text)]),
                          ]
                        : const [],
                    transitionalHtml: semantic ? null : '<p>$text</p>',
                    layoutFeatures: const {
                      FlowLayoutFeature.fixedLayout,
                      FlowLayoutFeature.verticalWriting,
                    },
                  ),
                  initialPosition: const TextOffsetLocator(
                    chapterIndex: 0,
                    offset: 0,
                  ),
                  preferences: TextReadingPreferences.defaults,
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
          expect(find.byType(FlowLayoutNotice), findsOneWidget);
          expect(
            tester
                .widget<FlowContentViewport>(find.byType(FlowContentViewport))
                .leadingNonContentParagraphs,
            2,
          );
          final paragraph = tester
              .renderObjectList<RenderParagraph>(find.byType(RichText))
              .firstWhere((p) => p.text.toPlainText().contains(text));
          final box = paragraph
              .getBoxesForSelection(
                const TextSelection(baseOffset: 0, extentOffset: 6),
              )
              .first;
          final rect = box.toRect();
          final gesture = await tester.startGesture(
            paragraph.localToGlobal(Offset(rect.left + .1, rect.center.dy)),
            kind: PointerDeviceKind.mouse,
          );
          await gesture.moveTo(
            paragraph.localToGlobal(Offset(rect.right - .1, rect.center.dy)),
          );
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
          expect(quote, 'Stable');
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      );
    }
  }
}
