import 'dart:io';

import 'package:fbooks/app/theme.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/source_visual_capture.dart';

void main() {
  setUpAll(loadSourcePreviewFonts);
  for (final width in [390.0, 800.0, 1280.0]) {
    for (final dark in [false, true]) {
      testWidgets(
        'publication fallback, default reset and user override width=$width dark=$dark',
        (tester) async {
          tester.view.physicalSize = Size(width, 820);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final tails = List.generate(
            60,
            (i) =>
                '<p>Tail $i. ${'Font changes preserve the current reading range. ' * 3}</p>',
          ).join();
          final source =
              '<div style="font-family:SourceAlternate">'
                  '<p style="font-family:SourceSubset,SourceAlternate,SourcePreview">Alpha <code>Code <span style="font-family:initial">Reset</span></code> Omega.</p>'
              '<pre>Pre <span style="font-family:initial">PreReset</span></pre>'
              '<ol style="font-family:SourceAlternate"><li><span style="font-family:SourcePreview">Inner item</span></li></ol>'
              '<table style="font:18px SourceAlternate"><tr><th>Header</th><td style="font-family:initial">Cell</td></tr></table>'
              '$tails</div>';
          final parsed = parseFlowHtml(
            source,
            preserveBlockStyles: true,
            listMarkerMode: FlowListMarkerMode.decoration,
          );
          final chapter = FlowChapter(
            index: 0,
            title: 'Font families',
            text: parsed.text,
            blocks: parsed.blocks,
          );
          var position = const TextOffsetLocator(chapterIndex: 0, offset: 0);
          FlowPagination? pages;
          final realFallback =
              Platform.environment['FBOOKS_VISUAL_ALTERNATE_FONT'] != null &&
              Platform.environment['FBOOKS_VISUAL_SUBSET_FONT'] != null;
          Future<void> pump(bool userFont) async {
            final theme = sourcePreviewTheme(
              buildFbooksTheme(dark ? Brightness.dark : Brightness.light),
            );
            // 固定可检查的应用字体，无预览环境时 Widget 仍使用测试字体替身。
            final textTheme = theme.textTheme.apply(
              fontFamily: 'SourcePreview',
            );
            await tester.pumpWidget(
              MaterialApp(
                theme: theme.copyWith(
                  textTheme: textTheme.copyWith(
                    bodyLarge: textTheme.bodyLarge!.copyWith(
                      fontFamilyFallback: userFont
                          ? const ['SourceAlternate']
                          : const [],
                    ),
                  ),
                ),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: RepaintBoundary(
                  key: const Key('family-preview'),
                  child: Scaffold(
                    body: FlowChapterRenderer(
                      chapter: chapter,
                      initialPosition: position,
                      preferences: TextReadingPreferences(
                        fontSize: 18,
                        fontId: userFont ? 'selected-font' : '',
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
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
          }

          RenderParagraph paragraph(String text) => tester
              .renderObjectList<RenderParagraph>(find.byType(RichText))
              .firstWhere((p) => p.text.toPlainText().contains(text));
          TextStyle style(String paragraphText, String token) {
            final p = paragraph(paragraphText);
            return p.text
                .getSpanForPosition(
                  TextPosition(offset: p.text.toPlainText().indexOf(token)),
                )!
                .style!;
          }

          await pump(false);
          expect(style('Alpha', 'Alpha').fontFamily, 'SourceSubset');
          expect(style('Alpha', 'Alpha').fontFamilyFallback, [
            'SourceAlternate',
            'SourcePreview',
          ]);
          expect(style('Alpha', 'Code').fontFamily, 'monospace');
          expect(style('Alpha', 'Reset').fontFamily, 'SourcePreview');
          expect(style('PreReset', 'PreReset').fontFamily, 'SourcePreview');
          expect(style('PreReset', 'Pre').fontFamily, 'monospace');
          expect(style('Inner item', 'Inner').fontFamily, 'SourcePreview');
          expect(style('Header', 'Header').fontFamily, 'SourceAlternate');
          expect(style('Cell', 'Cell').fontFamily, 'SourcePreview');
          final marker = tester
              .renderObjectList<RenderParagraph>(find.byType(RichText))
              .singleWhere((p) => p.text.toPlainText() == '1. ');
          expect(
            marker.text
                .getSpanForPosition(const TextPosition(offset: 0))!
                .style!
                .fontFamily,
            'SourceAlternate',
          );
          final markerRect = marker.localToGlobal(Offset.zero) & marker.size;
          expect(markerRect.left, greaterThanOrEqualTo(24 - .01));
          expect(markerRect.right, lessThanOrEqualTo(width - 24 + .01));
          double glyphWidth() {
            final p = paragraph('Alpha');
            final start = p.text.toPlainText().indexOf('Alpha');
            return p
                .getBoxesForSelection(
                  TextSelection(baseOffset: start, extentOffset: start + 5),
                )
                .single
                .toRect()
                .width;
          }

          final publicationWidth = glyphWidth();
          if (realFallback) {
            final expected = TextPainter(
              text: TextSpan(
                text: 'Alpha',
                style: style('Alpha', 'Alpha').copyWith(
                  fontFamily: 'SourceAlternate',
                  fontFamilyFallback: const [],
                ),
              ),
              textDirection: paragraph('Alpha').textDirection,
            )..layout();
            expect(publicationWidth, closeTo(expected.width, .05));
            expected.dispose();
          }
          await captureSourcePreview(
            tester,
            const Key('family-preview'),
            '/tmp/fbooks-font-family-${width.toInt()}-$dark-default.png',
          );
          await pump(true);
          expect(style('Alpha', 'Alpha').fontFamily, 'SourcePreview');
          expect(style('Alpha', 'Alpha').fontFamilyFallback, [
            'SourceAlternate',
          ]);
          expect(style('Alpha', 'Code').fontFamily, 'SourcePreview');
          expect(style('Header', 'Header').fontFamily, 'SourcePreview');
          final overriddenMarker = tester
              .renderObjectList<RenderParagraph>(find.byType(RichText))
              .singleWhere((p) => p.text.toPlainText() == '1. ');
          expect(
            overriddenMarker.text
                .getSpanForPosition(const TextPosition(offset: 0))!
                .style!
                .fontFamily,
            'SourcePreview',
          );
          if (realFallback) {
            expect((publicationWidth - glyphWidth()).abs(), greaterThan(.5));
          }
          await captureSourcePreview(
            tester,
            const Key('family-preview'),
            '/tmp/fbooks-font-family-${width.toInt()}-$dark-user.png',
          );
          expect(pages!.pageCount, greaterThan(1));
          pages!.onPageSelected(1);
          await tester.pumpAndSettle();
          final before = position.textRange!;
          await pump(false);
          expect(position.textRange!.start, before.start);
          expect(position.textRange!.revision, before.revision);
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      );
    }
  }
}
