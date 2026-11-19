import 'dart:convert';
import 'dart:typed_data';

import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/reader/presentation/reader_counter_marker.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/source_visual_capture.dart';

const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAIAAAADCAYAAAC56t6BAAAAEUlEQVR4nGNwTOn5D8IMGAwAqiUNIaGw7yQAAAAASUVORK5CYII=';

Iterable<FlowBlock> _blocks(Iterable<FlowBlock> blocks) sync* {
  for (final block in blocks) {
    yield block;
    yield* _blocks(block.children);
  }
}

FlowChapter _chapter(String source, {Uint8List? Function(String)? resolve}) {
  final parsed = parseFlowHtml(
    source,
    preserveBlockStyles: true,
    listMarkerMode: FlowListMarkerMode.decoration,
    resolveImage: resolve,
  );
  return FlowChapter(
    index: 0,
    title: 'Markers',
    sourceKey: 'epub:markers',
    text: parsed.text,
    blocks: parsed.blocks,
  );
}

Future<void> _pump(
  WidgetTester tester,
  FlowChapter chapter, {
  double textScale = 1,
}) async {
  tester.view.physicalSize = const Size(390, 720);
  tester.view.devicePixelRatio = 1;
  await tester.pumpWidget(
    MaterialApp(
      theme: sourcePreviewTheme(ThemeData()),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: RepaintBoundary(
        key: const Key('counter-layout-preview'),
        child: Scaffold(
          body: FlowChapterRenderer(
            chapter: chapter,
            initialPosition: const TextOffsetLocator(
              chapterIndex: 0,
              offset: 0,
            ),
            preferences: const TextReadingPreferences(fontSize: 18),
            onPositionChanged: (_) {},
            onChapterSelected: (_) {},
          ),
        ),
      ),
    ),
  );
  final context = tester.element(find.byType(FlowChapterRenderer));
  await tester.runAsync(() async {
    await Future.wait([
      for (final bytes
          in _blocks(chapter.blocks)
              .expand(
                (block) => block.markerParts ?? const <FlowListMarkerPart>[],
              )
              .whereType<FlowListMarkerRaster>()
              .map((part) => part.bytes)
              .toSet())
        precacheImage(MemoryImage(bytes), context, onError: (_, _) {}),
    ]);
  });
  await tester.pumpAndSettle();
}

Rect _word(WidgetTester tester, String word) {
  final paragraph = tester
      .renderObjectList<RenderParagraph>(find.byType(RichText))
      .singleWhere((p) => p.text.toPlainText().contains(word));
  final start = paragraph.text.toPlainText().indexOf(word);
  return paragraph
      .getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: start + word.length),
      )
      .first
      .toRect()
      .shift(paragraph.localToGlobal(Offset.zero));
}

void main() {
  setUpAll(loadSourcePreviewFonts);
  for (final position in ['inside', 'outside']) {
    testWidgets(
      'wide $position counter uses full fallback and leaves body readable',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final chapter = _chapter(
          '<style>@counter-style N {symbols:url(a.png);prefix:"[";suffix:"]";}</style><ol start="60" style="list-style-type:N;list-style-position:$position"><li>Alpha body remains readable.</li></ol>',
          resolve: (_) => base64Decode(_png),
        );
        await _pump(tester, chapter);
        expect(find.byType(ReaderCounterMarker), findsNothing);
        expect(find.byType(Image), findsNothing);
        expect(
          tester
              .renderObjectList<RenderParagraph>(find.byType(RichText))
              .any((p) => p.text.toPlainText().contains('[60]')),
          isTrue,
        );
        expect(_word(tester, 'Alpha').right, lessThan(390));
        await captureSourcePreview(
          tester,
          const Key('counter-layout-preview'),
          '/tmp/fbooks-counter-wide-$position.png',
        );
        expect(FlowTextIndex(chapter).text, 'Alphabodyremainsreadable.');
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final scale in [1.0, 2.0]) {
    testWidgets('counter pictures apply system text scaling once at $scale', (
      tester,
    ) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final chapter = _chapter(
        '<style>@counter-style N {system:cyclic;symbols:url(a.png);suffix:"";}</style><ol style="list-style-type:N;list-style-position:outside"><li>Alpha</li></ol>',
        resolve: (_) => base64Decode(_png),
      );
      await _pump(tester, chapter, textScale: scale);
      expect(find.byType(ReaderCounterMarker), findsOneWidget);
      final image = find.descendant(
        of: find.byType(ReaderCounterMarker),
        matching: find.byType(Image),
      );
      expect(tester.getRect(image).width, closeTo(18 * scale, .01));
      expect(tester.getRect(image).height, closeTo(18 * scale, .01));
      await captureSourcePreview(
        tester,
        const Key('counter-layout-preview'),
        '/tmp/fbooks-counter-scale-$scale.png',
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'actual reader decode recovery preserves body geometry and old ranges',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const source =
          '<style>@counter-style N {system:alphabetic;symbols:url(a.png) url(b.png);prefix:"[";suffix:"]";}</style><ol start="4" style="list-style-type:N;list-style-position:outside"><li>Alpha body.</li></ol>';
      final failed = _chapter(
        source,
        resolve: (path) => path == 'b.png'
            ? Uint8List.fromList([1, 2, 3])
            : base64Decode(_png),
      );
      await _pump(tester, failed);
      final before = _word(tester, 'Alpha');
      expect(find.byType(ReaderCounterMarker), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      expect(find.text('[4]'), findsOneWidget);
      await captureSourcePreview(
        tester,
        const Key('counter-layout-preview'),
        '/tmp/fbooks-counter-damaged.png',
      );
      final restored = _chapter(source, resolve: (_) => base64Decode(_png));
      await _pump(tester, restored);
      expect(find.byType(Image), findsNWidgets(2));
      expect(find.text('[4]'), findsNothing);
      expect(_word(tester, 'Alpha'), before);
      await captureSourcePreview(
        tester,
        const Key('counter-layout-preview'),
        '/tmp/fbooks-counter-restored.png',
      );
      final old = FlowTextIndex(failed), current = FlowTextIndex(restored);
      expect(current.revision, old.revision);
      expect(current.validate(old.range(0, 5)), TextRangeStatus.resolved);
      expect(current.textFor(old.range(0, 5)), 'Alpha');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'image-only marker with empty fallback keeps its line slot after failure',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final chapter = _chapter(
        '<style>@counter-style Blank {symbols:"";suffix:"";} @counter-style N {system:cyclic;symbols:url(a.png);fallback:Blank;suffix:"";}</style><ol style="list-style-type:N;list-style-position:outside"><li>Alpha</li></ol>',
        resolve: (_) => Uint8List.fromList([1, 2, 3]),
      );
      await _pump(tester, chapter);
      expect(find.byType(ReaderCounterMarker), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      expect(_word(tester, 'Alpha').height, greaterThan(0));
      expect(FlowTextIndex(chapter).text, 'Alpha');
      expect(tester.takeException(), isNull);
    },
  );
}
