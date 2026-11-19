import 'dart:convert';

import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_background_image.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/reader/presentation/reader_background_image.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as raster;

import '../../../support/source_visual_capture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadSourcePreviewFonts);
  for (final width in [390.0, 800.0, 1280.0]) {
    for (final dark in [false, true]) {
      testWidgets('axis repeat keeps semantic text geometry $width dark=$dark', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final bytes = raster.encodePng(
          raster.Image(width: 12, height: 12)
            ..clear(raster.ColorRgb8(190, 210, 230))
            ..setPixelRgb(0, 0, 90, 120, 150),
        );
        const values = [
          'repeat repeat',
          'repeat no-repeat',
          'no-repeat repeat',
          'no-repeat no-repeat',
        ];
        FlowTextIndex? original;
        List<Rect>? originalRects;
        for (final decorated in [false, true]) {
          final body = [
            for (var i = 0; i < values.length; i++)
              '<div style="padding:12px;border:2px solid #557799;${decorated ? 'background:url(data:image/png;base64,${base64Encode(bytes)}) left top ${values[i]}' : ''}"><p>Tile ${i + 1}: ${values[i]}</p><p>Text keeps its stable position.</p></div>',
          ].join();
          final parsed = parseFlowHtml(
            body,
            preserveBlockStyles: true,
            listMarkerMode: FlowListMarkerMode.decoration,
          );
          final chapter = FlowChapter(
            index: 0,
            title: 'Background axes',
            text: parsed.text,
            blocks: parsed.blocks,
          );
          final index = FlowTextIndex(chapter);
          original ??= index;
          expect(index.text, original.text);
          expect(index.revision, original.revision);
          expect(
            index.validate(original.range(0, 4)),
            TextRangeStatus.resolved,
          );
          await tester.pumpWidget(
            MaterialApp(
              theme: sourcePreviewTheme(
                buildFbooksTheme(dark ? Brightness.dark : Brightness.light),
              ),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: RepaintBoundary(
                  key: const Key('repeat-preview'),
                  child: FlowChapterRenderer(
                    chapter: chapter,
                    initialPosition: const TextOffsetLocator(
                      chapterIndex: 0,
                      offset: 0,
                    ),
                    preferences: TextReadingPreferences(
                      fontSize: 18,
                      appearance: dark
                          ? TextReadingAppearance.dark
                          : TextReadingAppearance.light,
                    ),
                    onPositionChanged: (_) {},
                    onPaginationChanged: (_) {},
                    onChapterSelected: (_) {},
                  ),
                ),
              ),
            ),
          );
          if (decorated) {
            await tester.runAsync(
              () => precacheImage(
                MemoryImage(bytes),
                tester.element(find.byType(FlowChapterRenderer)),
              ),
            );
          }
          await tester.pumpAndSettle();
          final backgrounds = tester.widgetList<ReaderBackgroundImage>(
            find.byType(ReaderBackgroundImage),
          );
          expect(
            backgrounds.map((w) => w.background.repeat),
            decorated ? FlowBackgroundRepeat.values : isEmpty,
          );
          final rects = tester
              .renderObjectList<RenderParagraph>(find.byType(RichText))
              .where(
                (p) =>
                    p.text.toPlainText().startsWith('Tile') ||
                    p.text.toPlainText().startsWith('Text keeps'),
              )
              .map((p) => p.localToGlobal(Offset.zero) & p.size)
              .toList();
          expect(rects, hasLength(8));
          if (decorated) {
            expect(rects, originalRects);
            await captureSourcePreview(
              tester,
              const Key('repeat-preview'),
              '/tmp/fbooks-background-repeat-$width-$dark.png',
            );
          } else {
            originalRects = rects;
          }
          expect(tester.takeException(), isNull);
        }
      }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
    }
  }
}
