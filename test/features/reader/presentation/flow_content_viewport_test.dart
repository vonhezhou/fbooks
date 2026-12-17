import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/features/reader/presentation/reader_assistance.dart';

import 'dart:ui' as ui;

import 'package:fbooks/application/reader/flow_text_index.dart';

import 'package:fbooks/features/reader/presentation/page_curl/curl_painter.dart';
import 'package:fbooks/features/reader/presentation/page_curl/page_curl_viewport.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fbooks/l10n/app_localizations.dart';

void main() {
  testWidgets('notice stays visible on remeasure until explicit paragraph navigation', (
    tester,
  ) async {
    const chapter = FlowChapter(index: 0, title: 'Title', text: 'Caption');
    final index = FlowTextIndex(chapter);
    var position = TextOffsetLocator(chapterIndex: 0, offset: 0);
    Future<void> show(double imageHeight, {int request = 0}) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlowContentViewport(
              position: position,
              positionRequest: request,
              textIndex: index,
              leadingNonContentParagraphs: 2,
              mode: TextReadingMode.scroll,
              onPositionChanged: (value) => position = value,
              child: Column(
                children: [
                  const Text('Title'),
                  const Text('Preview'),
                  SizedBox(height: imageHeight),
                  const Text('Caption'),
                  const SizedBox(height: 800),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(0);
    final initial = tester.getTopLeft(find.text('Preview'));
    await show(700);
    expect(tester.getTopLeft(find.text('Preview')), initial);
    await show(700);
    expect(tester.getTopLeft(find.text('Preview')), initial);
    position = TextOffsetLocator(
      chapterIndex: 0, offset: 0, textRange: index.range(0, 7),
    );
    await show(700, request: 1);
    expect(tester.getTopLeft(find.text('Caption')).dy, closeTo(0, 1));
  });


  testWidgets(
    'scroll anchor skips a paragraph whose text is above its remaining line gap',
    (tester) async {
      tester.view.physicalSize = const Size(390, 240);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const first = 'First line\nSecond line';
      const second = 'Visible next paragraph';
      const last = 'Last first\nLast second';
      final blocks = [
        for (final text in [first, second, last])
          FlowBlock.text([FlowInline(text: text)]),
      ];
      final chapter = FlowChapter(
        index: 0,
        title: '',
        sourceKey: 'source',
        text: flowBlocksText(blocks),
        blocks: blocks,
      );
      final index = FlowTextIndex(chapter);
      TextOffsetLocator? saved;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlowContentViewport(
              position: TextOffsetLocator(
                chapterIndex: 0,
                offset: 0,
                textRange: index.range(0, 0),
              ),
              textIndex: index,
              mode: TextReadingMode.scroll,
              onPositionChanged: (value) => saved = value,
              child: const Column(
                children: [
                  SizedBox(
                    height: 160,
                    child: Text(
                      first,
                      key: Key('gap-first'),
                      style: TextStyle(fontSize: 18, height: 1.7),
                    ),
                  ),
                  Text(second, style: TextStyle(fontSize: 18, height: 1.7)),
                  SizedBox(
                    height: 1000,
                    child: Text(
                      last,
                      style: TextStyle(fontSize: 18, height: 1.7),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final scroll = find.descendant(
        of: find.byKey(const Key('flow-content-scroll')),
        matching: find.byType(Scrollable),
      );
      tester.state<ScrollableState>(scroll).position.jumpTo(100);
      await tester.pumpAndSettle();
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byKey(const Key('gap-first')),
          matching: find.byType(RichText),
        ),
      );
      final boxes = paragraph.getBoxesForSelection(
        const TextSelection(baseOffset: 0, extentOffset: first.length),
      );
      final lastGlyphBottom = boxes
          .map((b) => paragraph.localToGlobal(Offset(0, b.bottom)).dy)
          .reduce((a, b) => a > b ? a : b);
      expect(
        lastGlyphBottom,
        lessThan(
          tester.getTopLeft(find.byKey(const Key('flow-content-scroll'))).dy,
        ),
      );
      expect(
        saved!.textRange!.start,
        greaterThanOrEqualTo(FlowTextIndex.normalize(first).length),
      );
      expect(saved!.paragraphIndex, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  for (final prefix in [false, true]) {
    testWidgets(
      'oversized first span does not create a blank page prefix=$prefix',
      (tester) async {
        tester.view.physicalSize = const Size(390, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: FlowContentViewport(
                position: const TextOffsetLocator(chapterIndex: 0, offset: 0),
                mode: TextReadingMode.paged,
                onPositionChanged: (_) {},
                controlsBuilder: (_, _) => const SizedBox.shrink(),
                child: Column(
                  children: [
                    if (prefix)
                      const SizedBox(height: 50, child: Text('Earlier text')),
                    Padding(
                      padding: const EdgeInsets.only(top: .25),
                      child: Semantics(
                        image: true,
                        child: const SizedBox(
                          height: 1800,
                          width: double.infinity,
                          child: ColoredBox(color: Colors.blue),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final clip = tester.renderObject<RenderClipRect>(
          find.byType(ClipRect).last,
        );
        // 有前文时在超高块前断页；没有前文时不能仅为小数像素留白创建一页。
        expect(clip.clipper!.getClip(clip.size).height, prefix ? 50.25 : 700);
        expect(tester.takeException(), isNull);
      },
    );
  }
  for (final width in [390.0, 800.0, 1280.0]) {
    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
      testWidgets('ordinary $kind drag turns text pages at $width', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final text = List.filled(
          100,
          'Reading text with selectable words.\n',
        ).join();
        FlowPagination? pagination;
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: FlowContentViewport(
                position: const TextOffsetLocator(chapterIndex: 0, offset: 0),
                mode: TextReadingMode.horizontal,
                textIndex: FlowTextIndex(
                  FlowChapter(index: 0, title: '', text: text),
                ),
                onAnnotate: (_, _) {},
                onPositionChanged: (_) {},
                onPaginationChanged: (value) => pagination = value,
                controlsBuilder: (_, _) => const SizedBox.shrink(),
                child: Text(text),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final canceled = await tester.startGesture(
          Offset(width * .7, 20),
          kind: kind,
        );
        await canceled.moveBy(Offset(-width * .6, 0));
        await tester.pumpAndSettle();
        await canceled.cancel();
        await tester.pumpAndSettle();
        expect(pagination!.pageIndex, 0);
        final drag = await tester.startGesture(
          Offset(width * .7, 20),
          kind: kind,
        );
        await drag.moveBy(Offset(-width * .6, 0));
        await tester.pumpAndSettle();
        await drag.up();
        await tester.pumpAndSettle();
        expect(pagination!.pageIndex, 1);
        final listener = tester.widget<SelectionContainer>(
          find.byType(SelectionContainer).first,
        );
        expect(listener.delegate!.getSelection(), isNull);
        expect(find.text('Copy'), findsNothing);
      });
    }
  }

  for (final (operation, kind, modifier) in [
    ('touch long press', PointerDeviceKind.touch, false),
    ('mouse modifier', PointerDeviceKind.mouse, true),
    ('mouse long press', PointerDeviceKind.mouse, false),
  ]) {
    testWidgets(
      '$operation selection keeps the page and restores normal dragging',
      (tester) async {
        final text = List.filled(
          100,
          'Reading text with selectable words.\n',
        ).join();
        FlowPagination? pagination;
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: FlowContentViewport(
                position: const TextOffsetLocator(chapterIndex: 0, offset: 0),
                mode: TextReadingMode.horizontal,
                textIndex: FlowTextIndex(
                  FlowChapter(index: 0, title: '', text: text),
                ),
                onAnnotate: (_, _) {},
                onPositionChanged: (_) {},
                onPaginationChanged: (value) => pagination = value,
                controlsBuilder: (_, _) => const SizedBox.shrink(),
                child: Text(text),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final paragraph = tester.renderObject<RenderParagraph>(
          find.byType(RichText).first,
        );
        final box = paragraph
            .getBoxesForSelection(
              const TextSelection(baseOffset: 1, extentOffset: 5),
            )
            .single;
        final origin = paragraph.localToGlobal(box.toRect().center);
        if (modifier) {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        }
        final selection = await tester.startGesture(origin, kind: kind);
        if (!modifier) {
          await tester.pump(
            kLongPressTimeout + const Duration(milliseconds: 50),
          );
        }
        await selection.moveBy(const Offset(180, 0));
        await tester.pump();
        await selection.up();
        if (modifier) {
          await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        }
        await tester.pumpAndSettle();
        expect(pagination!.pageIndex, 0);
        final listener = tester.widget<SelectionContainer>(
          find.byType(SelectionContainer).first,
        );
        final range = listener.delegate!.getSelection()!;
        expect(range.endOffset, greaterThan(range.startOffset));
        final area = tester.state<SelectionAreaState>(
          find.byType(SelectionArea),
        );
        expect(
          area.selectableRegion.contextMenuButtonItems.any(
            (item) => item.type == ContextMenuButtonType.copy,
          ),
          isTrue,
        );
        area.selectableRegion.hideToolbar();
        area.selectableRegion.clearSelection();
        await tester.pumpAndSettle();
        final drag = await tester.startGesture(
          const Offset(600, 20),
          kind: kind,
        );
        await drag.moveBy(const Offset(-500, 0));
        await tester.pumpAndSettle();
        await drag.up();
        await tester.pumpAndSettle();
        expect(pagination!.pageIndex, 1);
      },
      variant: TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.macOS,
      }),
    );
  }

  testWidgets('vector image semantics keep the entire graphic on one page', (
    tester,
  ) async {
    FlowPagination? pagination;
    TextOffsetLocator? saved;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 300,
            height: 320,
            child: FlowContentViewport(
              position: const TextOffsetLocator(chapterIndex: 0, offset: 0),
              mode: TextReadingMode.horizontal,
              onPositionChanged: (value) => saved = value,
              onPaginationChanged: (value) => pagination = value,
              controlsBuilder: (_, _) => const SizedBox.shrink(),
              child: Column(
                children: [
                  const SizedBox(
                    height: 200,
                    child: Align(
                      alignment: Alignment.bottomLeft,
                      child: Text('Before'),
                    ),
                  ),
                  Semantics(
                    image: true,
                    child: const SizedBox(
                      key: Key('vector-graphic'),
                      width: 300,
                      height: 240,
                      child: ColoredBox(color: Colors.blue),
                    ),
                  ),
                  const SizedBox(height: 120, child: Text('After')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    pagination!.onNextPage();
    await tester.pumpAndSettle();
    expect(saved!.offset, 200);
    final graphic = tester.getRect(find.byKey(const Key('vector-graphic')));
    final viewport = tester.getRect(find.byType(FlowContentViewport));
    expect(graphic.top, closeTo(viewport.top, .01));
    expect(graphic.bottom, lessThanOrEqualTo(viewport.bottom));
  });

  testWidgets('missing image glyphs preserve stable text mapping', (
    tester,
  ) async {
    const chapter = FlowChapter(
      index: 0,
      title: 'Chapter',
      text: 'Before\nAfter',
      sourceKey: 'chapter',
      blocks: [
        FlowBlock.text([FlowInline(text: 'Before')]),
        FlowBlock.image(null, alternativeText: 'Missing image'),
        FlowBlock.text([FlowInline(text: 'After')]),
      ],
    );
    final range = FlowTextIndex(chapter).range(6, 6);
    TextOffsetLocator? saved;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: FlowChapterRenderer(
            chapter: chapter,
            initialPosition: TextOffsetLocator(
              chapterIndex: 0,
              offset: 0,
              textRange: range,
            ),
            preferences: TextReadingPreferences.defaults,
            onPositionChanged: (value) => saved = value,
            onChapterSelected: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
    expect(find.textContaining('could not be restored'), findsNothing);
    expect(saved?.textRange?.chapterKey, 'chapter');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'auto scroll moves real content, stops at the end and requests one chapter transition',
    (tester) async {
      FlowPagination? pagination;
      final positions = <TextOffsetLocator>[];
      var requests = 0;
      Widget reader({bool next = false}) => MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: FlowContentViewport(
          key: ValueKey(next),
          position: const TextOffsetLocator(chapterIndex: 0, offset: 0),
          mode: TextReadingMode.scroll,
          onPositionChanged: positions.add,
          onPaginationChanged: (value) => pagination = value,
          onNextChapter: next ? () => requests++ : null,
          child: Column(
            children: [
              for (var i = 0; i < 30; i++)
                SizedBox(height: 100, child: Text('Paragraph $i')),
            ],
          ),
        ),
      );
      await tester.pumpWidget(reader());
      await tester.pumpAndSettle();
      expect(pagination!.scrollBy!(100), ReaderScrollResult.moved);
      await tester.pumpAndSettle();
      expect(positions.last.offset, greaterThan(0));
      pagination!.scrollBy!(100000);
      await tester.pumpAndSettle();
      expect(pagination!.scrollBy!(10), ReaderScrollResult.end);
      await tester.pumpWidget(reader(next: true));
      await tester.pumpAndSettle();
      pagination!.scrollBy!(100000);
      await tester.pumpAndSettle();
      expect(pagination!.scrollBy!(10), ReaderScrollResult.waiting);
      expect(pagination!.scrollBy!(10), ReaderScrollResult.waiting);
      expect(requests, 1);
    },
  );

  for (final rtl in [false, true]) {
    testWidgets(
      'double pages rtl=$rtl render adjacent content, capture four faces and turn by two',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetDevicePixelRatio);
        FlowPagination? pagination;
        final positions = <TextOffsetLocator>[];
        const colors = [
          Colors.red,
          Colors.blue,
          Colors.green,
          Colors.amber,
          Colors.purple,
        ];
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 600,
                height: 300,
                child: RepaintBoundary(
                  key: const Key('spread-paint'),
                  child: FlowContentViewport(
                    position: const TextOffsetLocator(
                      chapterIndex: 0,
                      offset: 0,
                    ),
                    mode: TextReadingMode.paged,
                    doublePage: true,
                    rightToLeft: rtl,
                    onPositionChanged: positions.add,
                    onPaginationChanged: (value) => pagination = value,
                    controlsBuilder: (_, _) => const SizedBox.shrink(),
                    child: Column(
                      children: [
                        for (final color in colors)
                          SizedBox(
                            height: 300,
                            child: ColoredBox(
                              color: color,
                              child: const SizedBox.expand(),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final right = find.byKey(const Key('flow-content-right-page'));
        expect(tester.getSize(right).width, 300);
        expect(pagination!.pageCount, 5);
        final curl = tester.widget<PageCurlViewport>(
          find.byType(PageCurlViewport),
        );
        final pages = await curl.prepareTurn(1);
        expect(pages!.spread, isTrue);
        expect(pages.images, hasLength(4));
        for (var index = 0; index < 4; index++) {
          final image = pages.images[index];
          expect((image.width, image.height), (300, 300));
          final data = await tester.runAsync(
            () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
          );
          final color = colors[index];
          expect(data!.buffer.asUint8List().sublist(0, 4), [
            (color.r * 255).round(),
            (color.g * 255).round(),
            (color.b * 255).round(),
            255,
          ]);
        }
        pages.dispose();
        Future<void> expectPaintedRightPage(Color color) async {
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(const Key('spread-paint')),
          );
          final image = boundary.toImageSync();
          final data = await tester.runAsync(
            () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
          );
          final pixel = (150 * image.width + 450) * 4;
          expect(data!.buffer.asUint8List().sublist(pixel, pixel + 4), [
            (color.r * 255).round(),
            (color.g * 255).round(),
            (color.b * 255).round(),
            255,
          ]);
          image.dispose();
        }

        await expectPaintedRightPage(rtl ? Colors.red : Colors.blue);
        pagination!.onNextPage();
        await tester.pump();
        await expectPaintedRightPage(rtl ? Colors.green : Colors.amber);
        await tester.pumpAndSettle();
        expect(pagination!.pageIndex, 2);
        expect(positions.last.offset, 600);
        pagination!.onNextPage();
        await tester.pumpAndSettle();
        expect(pagination!.pageIndex, 4);
        expect(pagination!.canGoForward, isFalse);
        expect(right, findsNothing);
        pagination!.onPreviousPage();
        await tester.pump();
        await expectPaintedRightPage(rtl ? Colors.green : Colors.amber);
        await tester.pumpAndSettle();
        expect(pagination!.pageIndex, 2);
        pagination!.onPreviousPage();
        await tester.pump();
        await expectPaintedRightPage(rtl ? Colors.red : Colors.blue);
        await tester.pumpAndSettle();
        pagination!.onPageSelected(3);
        await tester.pump();
        await expectPaintedRightPage(rtl ? Colors.green : Colors.amber);
        await tester.pumpAndSettle();
        expect(pagination!.pageIndex, 2);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final mode in [TextReadingMode.paged, TextReadingMode.horizontal]) {
    for (final doublePage in [false, true]) {
      testWidgets(
        'EPUB $mode doublePage=$doublePage has no scrollable on any frame',
        (tester) async {
          FlowPagination? pagination;
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(platform: TargetPlatform.macOS),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: FlowChapterRenderer(
                chapter: FlowChapter(
                  index: 0,
                  title: 'Paginated EPUB',
                  text: '',
                  transitionalHtml:
                      '<p>${List.filled(500, '分页内容保持稳定。').join()}</p>',
                ),
                initialPosition: const TextOffsetLocator(
                  chapterIndex: 0,
                  offset: 0,
                ),
                preferences: TextReadingPreferences(
                  mode: mode,
                  doublePage: doublePage,
                ),
                onPositionChanged: (_) {},
                onChapterSelected: (_) {},
                onPaginationChanged: (value) => pagination = value,
              ),
            ),
          );
          final viewport = find.byType(FlowContentViewport);
          void expectNoScrolling() {
            expect(
              find.descendant(of: viewport, matching: find.byType(Scrollable)),
              findsNothing,
            );
            expect(
              find.descendant(of: viewport, matching: find.byType(Scrollbar)),
              findsNothing,
            );
          }

          expectNoScrolling();
          await tester.pumpAndSettle();
          expectNoScrolling();
          expect(pagination!.canGoForward, isTrue);
          pagination!.onNextPage();
          await tester.pump();
          expectNoScrolling();
          expect(pagination!.pageIndex, doublePage ? 2 : 1);
          final page = pagination!.pageIndex;
          final mouse = await tester.createGesture(
            kind: ui.PointerDeviceKind.mouse,
          );
          await mouse.addPointer(location: const Offset(200, 200));
          await tester.sendEventToBinding(
            const PointerScrollEvent(
              position: Offset(200, 200),
              scrollDelta: Offset(0, 300),
            ),
          );
          await tester.pumpAndSettle();
          expect(pagination!.pageIndex, page);
          expectNoScrolling();
          await mouse.removePointer();
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'previous chapter snapshots include both pages of its final spread',
    (tester) async {
      final controller = FlowPageSnapshotController();
      await tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 600,
              height: 300,
              child: FlowContentViewport(
                snapshotController: controller,
                previewOnly: true,
                position: const TextOffsetLocator(chapterIndex: 0, offset: 0),
                mode: TextReadingMode.paged,
                doublePage: true,
                onPositionChanged: (_) {},
                controlsBuilder: (_, _) => const SizedBox.shrink(),
                child: Column(
                  children: [
                    for (final color in [
                      Colors.red,
                      Colors.blue,
                      Colors.green,
                      Colors.amber,
                    ])
                      SizedBox(
                        height: 300,
                        child: ColoredBox(
                          color: color,
                          child: const SizedBox.expand(),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final pending = controller.captureBoundary(fromEnd: true);
      await tester.pump();
      await tester.pumpAndSettle();
      final image = await pending;
      final data = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      final bytes = data!.buffer.asUint8List();
      expect(bytes.sublist(0, 4), [76, 175, 80, 255]);
      expect(bytes.sublist(image!.width * 2, image.width * 2 + 4), [
        255,
        193,
        7,
        255,
      ]);
      image.dispose();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('direct navigation during release invalidates the old commit', (
    tester,
  ) async {
    FlowPagination? pagination;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: FlowChapterRenderer(
          chapter: FlowChapter(
            index: 0,
            title: 'Long chapter',
            text: List.filled(100, 'Stable navigation and anchors.\n').join(),
          ),
          initialPosition: const TextOffsetLocator(chapterIndex: 0, offset: 0),
          preferences: TextReadingPreferences.defaults,
          onPositionChanged: (_) {},
          onChapterSelected: (_) {},
          onPaginationChanged: (value) => pagination = value,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final drag = await tester.startGesture(const Offset(740, 300));
    await drag.moveTo(const Offset(140, 320));
    await tester.pump();
    await drag.up();
    await tester.pump(const Duration(milliseconds: 20));
    pagination!.onNextPage();
    await tester.pumpAndSettle();
    expect(pagination!.pageIndex, 1);
    expect(find.byKey(const Key('reader-page-curl')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'captures bounded real page regions and commits only after release',
    (tester) async {
      tester.view.physicalSize = const Size(390, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final positions = <TextOffsetLocator>[];
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 390,
              height: 700,
              child: FlowContentViewport(
                position: const TextOffsetLocator(chapterIndex: 0, offset: 0),
                mode: TextReadingMode.paged,
                pagePadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 20,
                ),
                paperColor: Colors.black,
                onPositionChanged: positions.add,
                controlsBuilder: (_, _) => const SizedBox.shrink(),
                child: const Column(
                  children: [
                    SizedBox(
                      height: 660,
                      child: ColoredBox(
                        color: Colors.red,
                        child: SizedBox.expand(),
                      ),
                    ),
                    SizedBox(
                      height: 660,
                      child: ColoredBox(
                        color: Colors.blue,
                        child: SizedBox.expand(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final drag = await tester.startGesture(const Offset(350, 300));
      await drag.moveTo(const Offset(80, 320));
      await tester.pump();
      expect(positions.last.offset, 0);
      final painter =
          tester
                  .widget<CustomPaint>(
                    find.byKey(const Key('reader-page-curl')),
                  )
                  .painter!
              as CurlPainter;
      expect(painter.images.map((i) => (i.width, i.height)), [
        (390, 700),
        (390, 700),
      ]);
      for (var i = 0; i < 2; i++) {
        final data = await tester.runAsync(
          () =>
              painter.images[i].toByteData(format: ui.ImageByteFormat.rawRgba),
        );
        final bytes = data!.buffer.asUint8List();
        final center = (350 * 390 + 195) * 4;
        expect(
          bytes.sublist(center, center + 4),
          i == 0 ? [244, 67, 54, 255] : [33, 150, 243, 255],
        );
        expect(bytes.sublist(0, 4), [0, 0, 0, 255]);
      }
      await drag.up();
      await tester.pumpAndSettle();
      expect(positions.last.offset, 660);
      expect(positions.last.chapterIndex, 0);
      expect(tester.takeException(), isNull);
    },
  );

  for (final rtl in [false, true]) {
    testWidgets(
      'rtl=$rtl failed adjacent chapter preparation preserves the source and allows retry',
      (tester) async {
        var attempts = 0, commits = 0;
        final positions = <TextOffsetLocator>[];
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: SizedBox.expand(
              child: FlowChapterRenderer(
                chapter: const FlowChapter(
                  index: 0,
                  title: 'Source',
                  text: 'Original',
                ),
                initialPosition: const TextOffsetLocator(
                  chapterIndex: 0,
                  offset: 0,
                ),
                preferences: TextReadingPreferences(
                  doublePage: true,
                  direction: rtl
                      ? FlowReadingDirection.rightToLeft
                      : FlowReadingDirection.leftToRight,
                ),
                onPositionChanged: positions.add,
                onChapterSelected: (_) {},
                onNextChapter: () => commits++,
                onPaginationChanged: (_) {},
                loadAdjacentChapter: (_) async {
                  if (++attempts == 1) throw StateError('unavailable');
                  return const FlowChapter(
                    index: 1,
                    title: 'Target',
                    text: 'Loaded',
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.dragFrom(
          Offset(rtl ? 60 : 740, 300),
          Offset(rtl ? 600 : -600, 20),
        );
        await tester.pumpAndSettle();
        expect(commits, 0);
        expect(
          positions.every((p) => p.chapterIndex == 0 && p.offset == 0),
          isTrue,
        );
        final retry = await tester.startGesture(Offset(rtl ? 60 : 740, 300));
        await retry.moveTo(Offset(rtl ? 660 : 140, 320));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('reader-page-curl')), findsOneWidget);
        expect(commits, 0);
        await retry.up();
        await tester.pumpAndSettle();
        expect(commits, 1);
        expect(attempts, 2);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'EPUB typography preferences override chapter CSS during reflow',
    (tester) async {
      FlowPagination? pagination;
      final chapter = FlowChapter(
        index: 0,
        title: 'Styled chapter',
        text: '',
        transitionalHtml:
            '<style>p { font-size: 12px; line-height: 100%; color: #ffffff; }</style>'
            '<p style="font-size: 10px; line-height: 100%">'
            '${List.filled(300, '阅读排版内容。').join()}</p>',
      );
      Future<void> render(double fontSize, double lineHeight) async {
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: FlowChapterRenderer(
                chapter: chapter,
                initialPosition: const TextOffsetLocator(
                  chapterIndex: 0,
                  offset: 0,
                ),
                preferences: TextReadingPreferences(
                  fontSize: fontSize,
                  lineHeight: lineHeight,
                  appearance: TextReadingAppearance.dark,
                ),
                onPositionChanged: (_) {},
                onChapterSelected: (_) {},
                onPaginationChanged: (value) => pagination = value,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await render(18, 1.3);
      final smallPageCount = pagination!.pageCount;
      await render(28, 2.1);
      expect(pagination!.pageCount, greaterThan(smallPageCount));
      final body = tester
          .renderObjectList<RenderParagraph>(find.byType(RichText))
          .firstWhere(
            (paragraph) => paragraph.text.toPlainText().contains('阅读排版内容'),
          );
      final position = body.getPositionForOffset(Offset.zero);
      final style = body.text.getSpanForPosition(position)!.style!;
      expect(style.fontSize, 28);
      expect(style.height, 2.1);
      expect(style.color, const Color(0xFFE0E0E0));
    },
  );

  final text = List.generate(
    100,
    (i) =>
        'Paragraph $i: 阅读内容随窗口宽度换行。 👨‍👩‍👧‍👦 café ABCDEFGHIJKLMNOPQRSTUVWXYZ\n',
  ).join();
  TextOffsetLocator? saved;
  Widget reader({
    TextReadingPreferences preferences = TextReadingPreferences.defaults,
    TextOffsetLocator position = const TextOffsetLocator(
      chapterIndex: 0,
      offset: 0,
    ),
    bool html = false,
  }) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: FlowChapterRenderer(
        chapter: FlowChapter(
          index: 0,
          title: 'A chapter',
          text: text,
          transitionalHtml: html
              ? '<p>${text.replaceAll('\n', '</p><p>')}</p>'
              : null,
        ),
        initialPosition: position,
        preferences: preferences,
        onPositionChanged: (value) => saved = value,
        onChapterSelected: (_) {},
      ),
    ),
  );

  for (final width in [390.0, 768.0, 1440.0]) {
    for (final html in [false, true]) {
      testWidgets(
        '${html ? 'EPUB' : 'TXT'} paginates at $width without cutting lines',
        (tester) async {
          await tester.binding.setSurfaceSize(Size(width, 700));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          await tester.pumpWidget(reader(html: html));
          await tester.pumpAndSettle();
          final pageFinder = find.byKey(const Key('flow-content-page'));
          expect(tester.getSize(pageFinder).width, width - 48);
          double pageOffset() =>
              tester.getTopLeft(pageFinder).dy -
              tester
                  .getTopLeft(
                    find
                        .descendant(
                          of: pageFinder,
                          matching: find.byType(SizeChangedLayoutNotifier),
                        )
                        .first,
                  )
                  .dy;
          expect(pageOffset(), 0);
          var pages = 0;
          var previousEnd = 0.0;
          while (true) {
            final clipFinder = find
                .ancestor(of: pageFinder, matching: find.byType(ClipRect))
                .first;
            final clip = tester.widget<ClipRect>(clipFinder);
            final rect = clip.clipper!.getClip(tester.getSize(clipFinder));
            final origin = tester.getTopLeft(pageFinder);
            expect(pageOffset(), closeTo(previousEnd, 0.1));
            previousEnd = pageOffset() + rect.height;
            for (final paragraph in tester.renderObjectList<RenderParagraph>(
              find.byType(RichText),
            )) {
              if (!paragraph.text.toPlainText().contains('Paragraph')) continue;
              for (final box in paragraph.getBoxesForSelection(
                TextSelection(
                  baseOffset: 0,
                  extentOffset: paragraph.text.toPlainText().length,
                ),
              )) {
                final top =
                    paragraph.localToGlobal(Offset(0, box.top)).dy - origin.dy;
                final bottom =
                    paragraph.localToGlobal(Offset(0, box.bottom)).dy -
                    origin.dy;
                expect(
                  top < rect.height - 0.1 && bottom > rect.height + 0.1,
                  isFalse,
                  reason: 'Page ends inside a line',
                );
                expect(
                  top < -0.1 && bottom > 0.1,
                  isFalse,
                  reason: 'Page starts inside a line',
                );
              }
            }
            pages++;
            final next = tester.widget<IconButton>(
              find.widgetWithIcon(IconButton, Icons.chevron_right),
            );
            if (next.onPressed == null) break;
            await tester.tap(find.byTooltip('Next page'));
            await tester.pumpAndSettle();
            expect(pages, lessThan(100));
          }
          expect(pages, greaterThan(1));
          expect(saved!.characterOffset, isNotNull);
          final lastOffset = pageOffset();
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
          await tester.pumpAndSettle();
          expect(pageOffset(), lessThan(lastOffset));
          expect(pageOffset(), closeTo(saved!.offset.toDouble(), 0.51));
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  for (final width in [390.0, 800.0, 1200.0]) {
    testWidgets('EPUB double pages reflow and preserve the anchor at $width', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(reader(html: true));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Next page'));
      await tester.pumpAndSettle();
      final anchor = saved!;
      await tester.pumpWidget(
        reader(
          html: true,
          preferences: const TextReadingPreferences(doublePage: true),
        ),
      );
      await tester.pumpAndSettle();
      final right = find.byKey(const Key('flow-content-right-page'));
      expect(tester.getSize(right).width, width / 2 - 48);
      expect(saved!.paragraphIndex, anchor.paragraphIndex);
      expect(saved!.characterOffset, anchor.characterOffset);
      final position = saved!;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        reader(
          html: true,
          position: position,
          preferences: const TextReadingPreferences(doublePage: true),
        ),
      );
      await tester.pumpAndSettle();
      expect(saved!.paragraphIndex, position.paragraphIndex);
      expect(saved!.characterOffset, position.characterOffset);
      await tester.tap(find.byTooltip('Next page'));
      await tester.pumpAndSettle();
      expect(saved!.offset, greaterThan(position.offset));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('reflows, switches modes and restores a text anchor', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(reader());
    await tester.pumpAndSettle();
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byTooltip('Next page'));
      await tester.pumpAndSettle();
    }
    final anchor = saved!;
    await tester.binding.setSurfaceSize(const Size(1440, 800));
    await tester.pumpAndSettle();
    expect(saved!.paragraphIndex, anchor.paragraphIndex);
    expect(saved!.characterOffset, lessThanOrEqualTo(anchor.characterOffset!));
    expect(saved!.characterOffset, greaterThan(0));
    final reflowed = saved!;
    await tester.pumpWidget(
      reader(
        preferences: const TextReadingPreferences(
          mode: TextReadingMode.scroll,
          fontSize: 24,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('flow-page-progress')), findsNothing);
    expect(saved!.characterOffset, closeTo(reflowed.characterOffset!, 100));
    await tester.drag(
      find.byKey(const Key('flow-content-scroll')),
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();
    expect(saved!.characterOffset, greaterThan(reflowed.characterOffset!));
    final resume = saved!;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(reader(position: resume));
    await tester.pumpAndSettle();
    expect(saved!.paragraphIndex, resume.paragraphIndex);
    expect(saved!.characterOffset, lessThanOrEqualTo(resume.characterOffset!));
    expect(saved!.characterOffset, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('clamps an old pixel position beyond the last page', (
    tester,
  ) async {
    await tester.pumpWidget(
      reader(
        position: const TextOffsetLocator(chapterIndex: 0, offset: 1 << 31),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.chevron_right),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.chevron_left),
          )
          .onPressed,
      isNotNull,
    );
    expect(saved!.offset, lessThan(1 << 31));
    expect(tester.takeException(), isNull);
  });

  testWidgets('equivalent locator instances retain the anchor on rebuild', (
    tester,
  ) async {
    TextOffsetLocator start() => TextOffsetLocator(chapterIndex: 0, offset: 0);
    await tester.pumpWidget(reader(position: start(), html: true));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byTooltip('Next page'));
      await tester.pumpAndSettle();
    }
    final anchor = saved!;
    await tester.pumpWidget(
      reader(
        position: start(),
        html: true,
        preferences: const TextReadingPreferences(fontSize: 26, lineHeight: 2),
      ),
    );
    await tester.pumpAndSettle();
    expect(saved!.paragraphIndex, anchor.paragraphIndex);
    expect(saved!.characterOffset, anchor.characterOffset);

    // 真正的外部跳转仍需生效。
    await tester.pumpWidget(reader(position: anchor, html: true));
    await tester.pumpAndSettle();
    await tester.pumpWidget(reader(position: start(), html: true));
    await tester.pumpAndSettle();
    expect(saved!.offset, 0);
    expect(tester.takeException(), isNull);
  });
}
