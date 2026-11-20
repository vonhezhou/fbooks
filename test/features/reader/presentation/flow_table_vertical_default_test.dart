import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/reader/presentation/flow_table_layout.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/source_visual_capture.dart';

void main() {
  setUpAll(loadSourcePreviewFonts);
  for (final width in [390.0, 800.0, 1280.0]) {
    for (final dark in [false, true]) {
      testWidgets(
        'table vertical defaults reach actual layout width=$width dark=$dark',
        (tester) async {
          tester.view.physicalSize = Size(width, 820);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final source =
              '''<table dir="${dark ? 'rtl' : 'ltr'}" style="border-spacing:4px">
          <tbody style="vertical-align:top"><tr style="height:120px"><th style="padding:4px;background:#22668833">Top</th><td>One<br>Two<br>Three</td></tr></tbody>
          <tbody style="vertical-align:bottom"><tr style="height:120px"><th style="padding:4px;background:#22668833">Bottom</th><td>One<br>Two<br>Three</td></tr></tbody>
          <tbody style="vertical-align:top"><tr style="height:120px;vertical-align:middle"><th style="padding:4px;background:#22668833">Middle</th><td>One<br>Two<br>Three</td></tr></tbody>
        </table><p id="tail">After table.</p>''';
          final old = parseFlowHtml(source);
          final parsed = parseFlowHtml(source, preserveBlockStyles: true);
          FlowChapter chapter(FlowHtmlContent content) => FlowChapter(
            index: 0,
            title: 'Table alignment',
            text: content.text,
            blocks: content.blocks,
          );
          final before = FlowTextIndex(chapter(old));
          final after = FlowTextIndex(chapter(parsed));
          expect(after.revision, before.revision);
          expect(
            after.validate(before.range(0, before.text.length)),
            TextRangeStatus.resolved,
          );
          expect(parsed.anchors, old.anchors);
          Future<void> pump(double size) async {
            await tester.pumpWidget(
              MaterialApp(
                theme: sourcePreviewTheme(
                  buildFbooksTheme(dark ? Brightness.dark : Brightness.light),
                ),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: Scaffold(
                  body: RepaintBoundary(
                    key: const Key('vertical-preview'),
                    child: FlowChapterRenderer(
                      chapter: chapter(parsed),
                      initialPosition: const TextOffsetLocator(
                        chapterIndex: 0,
                        offset: 0,
                      ),
                      preferences: TextReadingPreferences(
                        fontSize: size,
                        appearance: dark
                            ? TextReadingAppearance.dark
                            : TextReadingAppearance.light,
                      ),
                      onPositionChanged: (_) {},
                      onChapterSelected: (_) {},
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
          }

          for (final size in [18.0, 22.0]) {
            await pump(size);
            final cells = tester
                .renderObjectList<RenderFlowTableCell>(
                  find.byType(FlowTableCellBox),
                )
                .toList();
            expect(cells, hasLength(6));
            expect(
              cells[0].verticalAlignment,
              FlowTableCellVerticalAlignment.top,
            );
            expect(
              cells[2].verticalAlignment,
              FlowTableCellVerticalAlignment.bottom,
            );
            expect(
              cells[4].verticalAlignment,
              FlowTableCellVerticalAlignment.middle,
            );
            expect(cells[0].contentRect.top, closeTo(4, .01));
            expect(
              cells[2].contentRect.bottom,
              closeTo(cells[2].size.height - 4, .01),
            );
            expect(
              cells[4].contentRect.center.dy,
              closeTo(cells[4].size.height / 2, .01),
            );
            expect(
              cells[2].contentRect.top,
              greaterThan(cells[4].contentRect.top),
            );
            expect(
              cells[4].contentRect.top,
              greaterThan(cells[0].contentRect.top),
            );
            for (final table in tester.renderObjectList<RenderFlowTableLayout>(
              find.byType(FlowTableLayout),
            )) {
              expect(table.getDryLayout(table.constraints), table.size);
            }
            expect(tester.takeException(), isNull);
          }
          await captureSourcePreview(
            tester,
            const Key('vertical-preview'),
            '/tmp/fbooks-table-vertical-$width-$dark.png',
          );
        },
      );
    }
  }
}
