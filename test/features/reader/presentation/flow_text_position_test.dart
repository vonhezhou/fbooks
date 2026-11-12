import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'page boundary skips the previous paragraph trailing layout space',
    (tester) async {
      const chapter = FlowChapter(
        index: 0,
        sourceKey: 'text:body',
        title: '',
        text: 'Previous page\nCurrent page',
      );
      final index = FlowTextIndex(chapter);
      FlowPagination? pagination;
      TextOffsetLocator? saved;
      Widget reader(TextOffsetLocator position) => MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 400,
              height: 160,
              child: FlowContentViewport(
                textIndex: index,
                position: position,
                mode: TextReadingMode.horizontal,
                onPositionChanged: (value) => saved = value,
                onPaginationChanged: (value) => pagination = value,
                controlsBuilder: (_, _) => const SizedBox.shrink(),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: 200, child: Text('Previous page')),
                    SizedBox(height: 200, child: Text('Current page')),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(
        reader(const TextOffsetLocator(chapterIndex: 0, offset: 0)),
      );
      await tester.pumpAndSettle();
      pagination!.onPageSelected(1);
      await tester.pumpAndSettle();
      final position = saved!;
      expect(
        position.textRange!.start,
        FlowTextIndex.normalize('Previous page').length,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(reader(position));
      await tester.pumpAndSettle();
      expect(pagination!.pageIndex, 1);
      expect(tester.takeException(), isNull);
    },
  );

  final paragraphs = List.generate(
    80,
    (i) => '第 $i 段。阅读位置随窗口与字体变化保持稳定。 café 😀 End of paragraph.',
  );
  final text = paragraphs.join('\n');
  FlowChapter chapter({bool epub = false, bool merged = false}) => FlowChapter(
    index: 0,
    sourceKey: epub ? 'epub:body.xhtml#' : 'text:body',
    title: 'Chapter',
    text: text,
    transitionalHtml: epub
        ? (merged
              ? '<p>${paragraphs.join(' ')}</p>'
              : '<p>${paragraphs.join('</p><p>')}</p>')
        : null,
  );
  TextOffsetLocator? saved;
  Widget reader(
    FlowChapter chapter, {
    TextOffsetLocator? position,
    TextReadingPreferences preferences = TextReadingPreferences.defaults,
  }) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: FlowChapterRenderer(
        chapter: chapter,
        initialPosition:
            position ?? const TextOffsetLocator(chapterIndex: 0, offset: 0),
        preferences: preferences,
        onPositionChanged: (value) => saved = value,
        onChapterSelected: (_) {},
      ),
    ),
  );

  for (final width in [390.0, 800.0, 1280.0]) {
    for (final epub in [false, true]) {
      testWidgets(
        '${epub ? 'EPUB' : 'TXT'} range survives persistence, layout changes and modes at $width',
        (tester) async {
          saved = null;
          await tester.binding.setSurfaceSize(Size(width, 700));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          await tester.pumpWidget(reader(chapter(epub: epub)));
          await tester.pumpAndSettle();
          for (var i = 0; i < 2; i++) {
            await tester.tap(find.byTooltip('Next page'));
            await tester.pumpAndSettle();
          }
          final original = saved!;
          expect(original.textRange, isNotNull);
          expect(original.textRange!.start, greaterThan('Chapter'.length));
          final stored = ReadingLocatorCodec.encode(original);
          final restored = ReadingLocatorCodec.decode(
            type: stored.type,
            value: stored.value,
          ) as TextOffsetLocator;
          // 旧渲染树的段落和像素故意指向错误位置，新范围仍应准确恢复。
          final position = TextOffsetLocator(
            chapterIndex: 0,
            offset: 0,
            paragraphIndex: 999,
            characterOffset: 999,
            textRange: restored.textRange,
          );
          await tester.pumpWidget(const SizedBox());
          saved = null;
          await tester.pumpWidget(
            reader(
              chapter(epub: epub, merged: true),
              position: position,
              preferences: const TextReadingPreferences(
                mode: TextReadingMode.scroll,
                fontSize: 24,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('flow-position-unavailable')),
            findsNothing,
          );
          expect(saved!.textRange!.start, original.textRange!.start);
          final scrollable = tester.state<ScrollableState>(
            find
                .descendant(
                  of: find.byKey(const Key('flow-content-scroll')),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          expect(scrollable.position.pixels, greaterThan(0));
          await tester.binding.setSurfaceSize(const Size(1000, 800));
          await tester.pumpAndSettle();
          expect(saved!.textRange!.start, original.textRange!.start);
          await tester.pumpWidget(
            reader(
              chapter(epub: epub, merged: true),
              position: saved,
              preferences: const TextReadingPreferences(fontSize: 28),
            ),
          );
          await tester.pumpAndSettle();
          expect(saved!.textRange!.start, original.textRange!.start);
          expect(saved!.offset, greaterThan(0));
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  for (final failure in ['revision', 'chapter', 'version', 'bounds']) {
    for (final mode in [TextReadingMode.paged, TextReadingMode.scroll]) {
      testWidgets(
        '$failure failure retains saved progress until intentional navigation in $mode',
        (tester) async {
          final document = chapter();
          final index = FlowTextIndex(document);
          final range = TextRange(
            chapterKey: failure == 'chapter' ? 'missing' : index.chapterKey,
            revision: failure == 'revision' ? 'old' : index.revision,
            version: failure == 'version' ? 2 : 1,
            start: 50,
            end: failure == 'bounds' ? index.text.length + 10 : 50,
          );
          saved = null;
          await tester.pumpWidget(
            reader(
              document,
              preferences: TextReadingPreferences(mode: mode),
              position: TextOffsetLocator(
                chapterIndex: 0,
                offset: 900,
                paragraphIndex: 1,
                characterOffset: 200,
                textRange: range,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('flow-position-unavailable')),
            findsOneWidget,
          );
          expect(saved, isNull);
          if (mode == TextReadingMode.scroll) {
            await tester.drag(
              find.byKey(const Key('flow-content-scroll')),
              const Offset(0, -300),
            );
          } else {
            await tester.tap(find.byTooltip('Next page'));
          }
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('flow-position-unavailable')),
            findsNothing,
          );
          expect(saved!.textRange, isNotNull);
          expect(index.validate(saved!.textRange!), TextRangeStatus.resolved);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('paragraph boundary resolves to the following paragraph', (
    tester,
  ) async {
    const document = FlowChapter(
      index: 0,
      sourceKey: 'text:body',
      title: '',
      text: 'FirstSecond',
    );
    final index = FlowTextIndex(document);
    FlowPagination? pagination;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SizedBox(
            height: 300,
            child: FlowContentViewport(
              textIndex: index,
              position: TextOffsetLocator(
                chapterIndex: 0,
                offset: 0,
                textRange: index.range(5, 8),
              ),
              mode: TextReadingMode.paged,
              onPositionChanged: (value) => saved = value,
              onPaginationChanged: (value) => pagination = value,
              child: const Column(
                children: [
                  SizedBox(height: 300, child: Text('First')),
                  SizedBox(height: 300, child: Text('Second')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(pagination!.pageIndex, 1);
    expect(saved!.textRange!.start, 5);
    expect(saved!.textRange!.end, 8);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'legacy paragraph anchors upgrade to canonical text coordinates',
    (tester) async {
      final document = chapter();
      await tester.pumpWidget(
        reader(
          document,
          position: const TextOffsetLocator(
            chapterIndex: 0,
            offset: 900,
            paragraphIndex: 1,
            characterOffset: 12,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        saved!.textRange!.start,
        FlowTextIndex.normalizedOffset(document.text, 12),
      );
      expect(
        FlowTextIndex(document).validate(saved!.textRange!),
        TextRangeStatus.resolved,
      );
      expect(find.byKey(const Key('flow-position-unavailable')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'unmapped hidden duplicate text reports failure instead of guessing',
    (tester) async {
      const document = FlowChapter(
        index: 0,
        sourceKey: 'epub:body.xhtml#',
        title: 'Chapter',
        text: '重复重复最后',
        transitionalHtml: '<p>重复</p><p>最后</p>',
      );
      final range = FlowTextIndex(document).range(2, 4);
      saved = null;
      await tester.pumpWidget(
        reader(
          document,
          position: TextOffsetLocator(
            chapterIndex: 0,
            offset: 100,
            textRange: range,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('flow-position-unavailable')),
        findsOneWidget,
      );
      expect(saved, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('empty text caret reopens without a restore warning', (
    tester,
  ) async {
    const document = FlowChapter(
      index: 0,
      sourceKey: 'text:body',
      title: 'Empty',
      text: '',
    );
    final range = FlowTextIndex(document).range(0, 0);
    await tester.pumpWidget(
      reader(
        document,
        position: TextOffsetLocator(
          chapterIndex: 0,
          offset: 0,
          textRange: range,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('flow-position-unavailable')), findsNothing);
    expect(saved!.textRange!.start, 0);
    expect(tester.takeException(), isNull);
  });
}
