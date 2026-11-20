import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/epub_conversion_fixture.dart';
import '../../../support/source_visual_capture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadSourcePreviewFonts);
  for (final width in [390.0, 800.0, 1280.0]) {
    for (final dark in [false, true]) {
      testWidgets('converted EPUB links and reflow at $width dark=$dark', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 720);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final conversion = await tester.runAsync(
          () => EpubFlowConverter().convert(epubConversionFixture()),
        );
        final chapter = (await tester.runAsync(
          () => conversion!.book.chapter(0),
        ))!;
        final index = FlowTextIndex(chapter);
        final range = index.range(0, 'First中文bold'.length);
        FlowLinkTarget? selected;
        Future<void> pump(double font) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: sourcePreviewTheme(
                buildFbooksTheme(dark ? Brightness.dark : Brightness.light),
              ),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: RepaintBoundary(
                key: const Key('conversion-preview'),
                child: Scaffold(
                  body: FlowChapterRenderer(
                    chapter: chapter,
                    initialPosition: const TextOffsetLocator(
                      chapterIndex: 0,
                      offset: 0,
                    ),
                    preferences: TextReadingPreferences(
                      mode: TextReadingMode.scroll,
                      fontSize: font,
                      appearance: dark
                          ? TextReadingAppearance.dark
                          : TextReadingAppearance.light,
                    ),
                    onPositionChanged: (_) {},
                    onChapterSelected: (_) {},
                    onLinkSelected: (target) => selected = target,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        await pump(18);
        expect(find.byType(FlowChapterRenderer), findsOneWidget);
        expect(tester.takeException(), isNull);
        final paragraph = tester.renderObject<RenderParagraph>(
          find.byWidgetPredicate(
            (widget) =>
                widget is RichText && widget.text.toPlainText() == 'Next',
          ),
        );
        final glyph = paragraph
            .getBoxesForSelection(
              const TextSelection(baseOffset: 0, extentOffset: 4),
            )
            .first
            .toRect();
        await tester.tapAt(paragraph.localToGlobal(glyph.center));
        await tester.pumpAndSettle();
        expect(selected?.chapterIndex, 1);
        expect(selected?.anchor, 'target');
        expect(index.textFor(range), 'First 中文 bold');
        await captureSourcePreview(
          tester,
          const Key('conversion-preview'),
          '/private/tmp/fbooks-conversion-$width-$dark.png',
        );
        await pump(26);
        expect(tester.takeException(), isNull);
        expect(index.validate(range), TextRangeStatus.resolved);
        expect(index.textFor(range), 'First 中文 bold');
      });
    }
  }
}
