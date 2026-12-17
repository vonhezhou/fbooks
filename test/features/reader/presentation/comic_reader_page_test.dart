import '../../../support/memory_reading_statistics.dart';

import 'dart:ui' as ui;
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fbooks/domain/reading/reading_mode.dart';
import 'package:flutter/gestures.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fbooks/features/reader/presentation/page_curl/curl_painter.dart';
import 'package:flutter/services.dart';
import 'package:fbooks/features/reader/presentation/page_curl/page_curl_viewport.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/reader/comic_reader_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/collection/book_collection.dart';
import 'package:fbooks/domain/collection/book_collection_repository.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:fbooks/domain/reading/comic_document.dart';
import 'package:fbooks/domain/reading/comic_archive_file_name_encoding.dart';
import 'package:fbooks/domain/reading/comic_archive_file_name_encoding_repository.dart';
import 'package:fbooks/domain/reading/comic_reading_preferences.dart';
import 'package:fbooks/domain/reading/comic_reading_preferences_repository.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress_repository.dart';
import 'package:fbooks/features/reader/presentation/comic_reader_page.dart';
import 'package:fbooks/features/reader/presentation/reader_chrome.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/reader_settings_expectations.dart';

void main() {
  for (final localPage in <int?>[null, 0]) {
    testWidgets('远端初始页仅在没有本地进度时使用 local=$localPage', (tester) async {
      final progress = _ReadingProgressRepository(
        localPage == null
            ? null
            : ReadingProgress(
                publicationId: 'bobby',
                locator: ComicPageLocator(localPage),
                updatedAt: DateTime(2026),
              ),
      );
      await _pumpReader(
        tester,
        progress: progress,
        session: const _RemoteInitialComicSession(),
        showControls: true,
      );
      expect(
        _pagePosition(localPage == null ? '3 / 3' : '1 / 3'),
        findsOneWidget,
      );
      expect(progress.saved, isEmpty);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'reopened comic waits for fresh progress before restoring a cached page',
    (tester) async {
      final repository = _ReadingProgressRepository(
        ReadingProgress(
          publicationId: 'bobby',
          locator: const ComicPageLocator(0),
          updatedAt: DateTime(2026),
        ),
      );
      await _pumpReader(
        tester,
        progress: repository,
        showControls: false,
        readerKey: const ValueKey('first-reader'),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ComicReaderPage)),
      );
      final refresh = Completer<ReadingProgress?>();
      repository.pendingLoad = refresh.future;
      container.invalidate(readingProgressProvider('bobby'));
      await _pumpReader(
        tester,
        progress: repository,
        showControls: false,
        readerKey: const ValueKey('reopened-reader'),
        settle: false,
      );
      expect(find.byKey(const Key('comic-reader-stage-gesture')), findsNothing);
      expect(find.byTooltip('Close').hitTestable(), findsOneWidget);
      expect(repository.saved, isEmpty);
      refresh.complete(
        ReadingProgress(
          publicationId: 'bobby',
          locator: const ComicPageLocator(2),
          updatedAt: DateTime(2026),
        ),
      );
      await tester.pumpAndSettle();
      expect(_pagePosition('3 / 3'), findsOneWidget);
      expect(repository.saved, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets(
    'background and app exit commit the visible comic page before scroll debounce',
    (tester) async {
      final repository = _ReadingProgressRepository();
      await _pumpReader(
        tester,
        progress: repository,
        showControls: false,
        session: const _FingerprintComicSession(['a', 'b', 'c']),
        preferences: _ComicReadingPreferencesRepository(
          const ComicReadingPreferences(
            readingMode: ReadingMode.verticalScroll,
          ),
        ),
      );
      await tester.runAsync(
        () => precacheImage(
          MemoryImage(_FingerprintComicSession._imageBytes),
          tester.element(find.byType(ListView).first),
        ),
      );
      await tester.pumpAndSettle();
      final scroll = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      scroll.position.jumpTo(1000);
      await tester.pump();
      // 滚动会懒创建下一页，完成其异步布局时保持防抖计时不变。
      await tester.pump();
      expect(repository.saved, isEmpty);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      expect(
        (repository.saved.single.locator as ComicPageLocator).pageIndex,
        1,
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      scroll.position.jumpTo(0);
      await tester.pump();
      await tester.pump();
      expect(repository.saved, hasLength(1));
      await tester.binding.handleRequestAppExit();
      expect((repository.saved.last.locator as ComicPageLocator).pageIndex, 0);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'an older save cannot clear a later retry for the same comic page',
    (tester) async {
      final blocker = Completer<void>();
      final repository = _ReadingProgressRepository()
        ..firstWrite = blocker
        ..failOnCall = 3;
      await _pumpReader(tester, progress: repository);
      for (final index in [1, 2, 1]) {
        await tapReaderAction(tester, 'Table of contents');
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(Key('comic-toc-$index')));
        await tester.pumpAndSettle();
      }
      expect(repository.saveCalls, 1);
      blocker.complete();
      await tester.pump();
      await tester.pump();
      expect(repository.saveCalls, 3);
      repository.failOnCall = null;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      expect(repository.saveCalls, 4);
      expect((repository.saved.last.locator as ComicPageLocator).pageIndex, 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'restores changed archives by page identity and saves new identity after navigation',
    (tester) async {
      final repository = _ReadingProgressRepository(
        ReadingProgress(
          publicationId: 'bobby',
          locator: const ComicPageLocator(
            0,
            documentRevision: 'old',
            pageFingerprint: 'b',
          ),
          updatedAt: DateTime(2026),
        ),
      );
      await _pumpReader(
        tester,
        session: const _FingerprintComicSession(['inserted', 'a', 'b']),
        progress: repository,
      );
      expect(_pagePosition('3 / 3'), findsOneWidget);
      expect(repository.saved, isEmpty);
      await tapReaderAction(tester, 'Table of contents');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('comic-toc-1')));
      await tester.pumpAndSettle();
      final locator = repository.saved.last.locator as ComicPageLocator;
      expect(locator.pageIndex, 1);
      expect(locator.pageFingerprint, 'a');
      expect(locator.documentRevision, 'new');
      expect(tester.takeException(), isNull);
    },
  );

  for (final vertical in [false, true]) {
    testWidgets(
      'failed comic recovery retains old progress through background and close vertical=$vertical',
      (tester) async {
        final repository = _ReadingProgressRepository(
          ReadingProgress(
            publicationId: 'bobby',
            locator: const ComicPageLocator(
              2,
              documentRevision: 'old',
              pageFingerprint: 'missing',
            ),
            updatedAt: DateTime(2026),
          ),
        );
        final preferences = _ComicReadingPreferencesRepository(
          ComicReadingPreferences(
            readingMode: vertical
                ? ReadingMode.verticalScroll
                : ReadingMode.paperCurl,
          ),
        );
        await _pumpReader(
          tester,
          session: const _FingerprintComicSession(['a', 'b', 'c']),
          progress: repository,
          preferences: preferences,
          showControls: false,
        );
        await tester.pump(const Duration(milliseconds: 200));
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        expect(repository.saved, isEmpty);
        expect(
          (repository.progress!.locator as ComicPageLocator).pageFingerprint,
          'missing',
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('background retries the latest failed comic save', (
    tester,
  ) async {
    final repository = _ReadingProgressRepository()..failWrites = true;
    await _pumpReader(
      tester,
      progress: repository,
      session: const _FingerprintComicSession(['a', 'b', 'c']),
    );
    await tapReaderAction(tester, 'Table of contents');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('comic-toc-1')));
    await tester.pumpAndSettle();
    expect(repository.saved, isEmpty);
    repository.failWrites = false;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump();
    expect((repository.saved.single.locator as ComicPageLocator).pageIndex, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(repository.saved, hasLength(1));
  });

  for (final size in [
    const Size(390, 844),
    const Size(800, 1000),
    const Size(1200, 820),
  ]) {
    testWidgets(
      'starts with hidden controls and opens page contents at $size',
      (tester) async {
        await _setWindow(tester, size);
        final progress = _ReadingProgressRepository();
        await _pumpReader(tester, showControls: false, progress: progress);
        expect(
          tester
              .widget<AnimatedOpacity>(
                find.byKey(const Key('comic-reader-toolbar-visibility')),
              )
              .opacity,
          0,
        );
        expect(
          find.byKey(const Key('comic-turn-right')).hitTestable(),
          findsNothing,
        );
        await tester.tapAt(
          tester.getCenter(find.byKey(const Key('comic-reader-stage-gesture'))),
        );
        await tester.pump(kDoubleTapTimeout);
        await tester.pumpAndSettle();
        await tapReaderAction(tester, 'Table of contents');
        await tester.pumpAndSettle();
        expect(find.text('3.png'), findsOneWidget);
        await tester.tap(find.byKey(const Key('comic-toc-2')));
        await tester.pumpAndSettle();
        expect(_pagePosition('3 / 3'), findsOneWidget);
        expect(
          find.text('You have reached the end of the book'),
          findsOneWidget,
        );
        expect((progress.saved.last.locator as ComicPageLocator).pageIndex, 2);
        expect(progress.saved.last.progression, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final size in [
    const Size(390, 844),
    const Size(800, 1000),
    const Size(1200, 820),
  ]) {
    testWidgets(
      'comic outline opens at the restored page and follows page jumps at $size',
      (tester) async {
        await _setWindow(tester, size);
        final progress = _ReadingProgressRepository(
          ReadingProgress(
            publicationId: 'bobby',
            locator: const ComicPageLocator(180),
            updatedAt: DateTime(2026),
          ),
        );
        await _pumpReader(
          tester,
          session: const _LongComicReaderSession(),
          progress: progress,
        );
        await tapReaderAction(tester, 'Table of contents');
        await tester.pumpAndSettle();
        final current = find.byKey(const Key('comic-toc-180'));
        expect(current.hitTestable(), findsOneWidget);
        expect(tester.widget<ListTile>(current).selected, isTrue);
        expect(find.text('Current position · Page 181 of 200'), findsOneWidget);
        await tester.tap(find.byKey(const Key('comic-toc-181')));
        await tester.pumpAndSettle();
        await tapReaderAction(tester, 'Table of contents');
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<ListTile>(find.byKey(const Key('comic-toc-181')))
              .selected,
          isTrue,
        );
        expect(find.text('Current position · Page 182 of 200'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final mode in ComicReadingMode.values) {
    for (final doublePage in [false, true]) {
      testWidgets('comic side taps follow $mode with doublePage=$doublePage', (
        tester,
      ) async {
        await _setWindow(tester, const Size(800, 1000));
        final progress = _ReadingProgressRepository(
          ReadingProgress(
            publicationId: 'bobby',
            locator: const ComicPageLocator(1),
            updatedAt: DateTime(2026),
          ),
        );
        await _pumpReader(
          tester,
          showControls: false,
          session: const _ManyComicReaderSession(),
          progress: progress,
          preferences: _ComicReadingPreferencesRepository(
            ComicReadingPreferences(mode: mode, doublePage: doublePage),
          ),
        );
        final rtl = mode == ComicReadingMode.rightToLeft;
        await tester.tapAt(Offset(rtl ? 800 / 6 : 800 * 5 / 6, 400));
        await tester.pump(kDoubleTapTimeout);
        await tester.pumpAndSettle();
        expect(
          (progress.saved.last.locator as ComicPageLocator).pageIndex,
          doublePage && mode != ComicReadingMode.vertical ? 3 : 2,
        );
        expect(
          tester
              .widget<AnimatedOpacity>(
                find.byKey(const Key('comic-reader-toolbar-visibility')),
              )
              .opacity,
          0,
        );
        await tester.tapAt(Offset(rtl ? 800 * 5 / 6 : 800 / 6, 400));
        await tester.pump(kDoubleTapTimeout);
        await tester.pumpAndSettle();
        expect((progress.saved.last.locator as ComicPageLocator).pageIndex, 1);
        await tester.tapAt(const Offset(400, 400));
        await tester.pump(kDoubleTapTimeout);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<AnimatedOpacity>(
                find.byKey(const Key('comic-reader-toolbar-visibility')),
              )
              .opacity,
          1,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final mode in ComicReadingMode.values) {
    testWidgets('double tap resets zoom without toggling controls in $mode', (
      tester,
    ) async {
      await _setWindow(tester, const Size(390, 844));
      final session = _CountingComicReaderSession();
      await _pumpReader(
        tester,
        session: session,
        showControls: false,
        preferences: _ComicReadingPreferencesRepository(
          ComicReadingPreferences(mode: mode),
        ),
      );
      final viewerFinder = find.byType(InteractiveViewer).first;
      final transform = tester
          .widget<InteractiveViewer>(viewerFinder)
          .transformationController!;
      final reads = session.readCalls;
      transform.value = Matrix4.diagonal3Values(2, 2, 1);
      await tester.pumpAndSettle();
      final point = tester.getTopLeft(viewerFinder) + const Offset(100, 80);
      await tester.tapAt(point);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(point);
      await tester.pump(kDoubleTapTimeout);
      await tester.pumpAndSettle();
      expect(transform.value, Matrix4.identity());
      expect(find.byKey(const Key('comic-reset-zoom')), findsNothing);
      expect(
        tester
            .widget<AnimatedOpacity>(
              find.byKey(const Key('comic-reader-toolbar-visibility')),
            )
            .opacity,
        0,
      );
      expect(session.readCalls, reads);
      if (mode != ComicReadingMode.vertical) {
        expect(
          tester
              .widget<PageCurlViewport>(find.byType(PageCurlViewport))
              .enabled,
          isTrue,
        );
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('page input validates and saves jumps in $mode', (
      tester,
    ) async {
      await _setWindow(tester, const Size(390, 844));
      final progress = _ReadingProgressRepository();
      await _pumpReader(
        tester,
        progress: progress,
        preferences: _ComicReadingPreferencesRepository(
          ComicReadingPreferences(mode: mode),
        ),
      );
      final input = find.byKey(const Key('reader-page-input'));
      for (final invalid in ['0', '4', '']) {
        await tester.enterText(input, invalid);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(input).controller!.text, '1');
        expect(progress.saved, isEmpty);
      }
      await tester.enterText(input, '3');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(_pagePosition('3 / 3'), findsOneWidget);
      expect(tester.widget<TextField>(input).controller!.text, '3');
      expect((progress.saved.last.locator as ComicPageLocator).pageIndex, 2);
      await tester.enterText(input, '1');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(_pagePosition('1 / 3'), findsOneWidget);
      expect((progress.saved.last.locator as ComicPageLocator).pageIndex, 0);
      expect(tester.takeException(), isNull);
    });
  }

  for (final size in [
    const Size(390, 844),
    const Size(800, 1000),
    const Size(1200, 820),
  ]) {
    testWidgets('Chinese comic settings are localized at $size', (
      tester,
    ) async {
      await _setWindow(tester, size);
      await _pumpReader(tester, locale: const Locale('zh'));
      await tester.tap(find.byTooltip('阅读设置'));
      await tester.pumpAndSettle();
      expectCommonReaderSettings(tester);
      await selectShaderRenderer(tester);
      expect(find.text('从左向右').last, findsOneWidget);
      expect(find.text('从右向左').last, findsOneWidget);
      expect(find.text('上下滚动').last, findsOneWidget);
      await tester.tap(find.text('上下滚动').last);
      await tester.pumpAndSettle();
      expect(find.text('仅在横向阅读模式下可用。'), findsOneWidget);
      expect(find.text('压缩包文件名编码'), findsOneWidget);
      expect(find.text('自动识别'), findsOneWidget);
      final encoding = find.byType(
        DropdownButtonFormField<ComicArchiveFileNameEncoding>,
      );
      await tester.ensureVisible(encoding);
      await tester.tap(encoding);
      await tester.pumpAndSettle();
      expect(find.text('EUC-KR（不可用）').last, findsOneWidget);
      expect(find.text('CP737（希腊文）').last, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('page input maps a selected page to its double-page spread', (
    tester,
  ) async {
    await _setWindow(tester, const Size(800, 1000));
    final progress = _ReadingProgressRepository();
    await _pumpReader(
      tester,
      progress: progress,
      preferences: _ComicReadingPreferencesRepository(
        const ComicReadingPreferences(doublePage: true),
      ),
    );
    final input = find.byKey(const Key('reader-page-input'));
    await tester.enterText(input, '3');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(_pagePosition('2–3 / 3'), findsOneWidget);
    expect(tester.widget<TextField>(input).controller!.text, '2');
    expect((progress.saved.last.locator as ComicPageLocator).pageIndex, 1);
    await tester.enterText(input, '3');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(input).controller!.text, '2');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a side tap turns a zoomed comic while a double tap resets it', (
    tester,
  ) async {
    await _setWindow(tester, const Size(800, 1000));
    final progress = _ReadingProgressRepository();
    await _pumpReader(tester, showControls: false, progress: progress);
    final transform = tester
        .widget<InteractiveViewer>(find.byType(InteractiveViewer))
        .transformationController!;
    transform.value = Matrix4.diagonal3Values(2, 2, 1);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(700, 400));
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();
    expect((progress.saved.last.locator as ComicPageLocator).pageIndex, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('resets a zoomed comic with the quick action and Ctrl+0', (
    tester,
  ) async {
    await _setWindow(tester, const Size(1200, 820));
    final session = _CountingComicReaderSession();
    await _pumpReader(tester, session: session, showControls: false);
    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    final transform = viewer.transformationController!;
    final reads = session.readCalls;
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendEventToBinding(
      PointerScrollEvent(
        kind: PointerDeviceKind.mouse,
        position: tester.getCenter(find.byType(InteractiveViewer)),
        scrollDelta: const Offset(0, -200),
      ),
    );
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(transform.value.getMaxScaleOnAxis(), greaterThan(1));
    expect(find.byKey(const Key('comic-reset-zoom')), findsOneWidget);
    expect(
      tester.widget<PageCurlViewport>(find.byType(PageCurlViewport)).enabled,
      isFalse,
    );
    await tester.tap(find.byKey(const Key('comic-reset-zoom')));
    await tester.pumpAndSettle();
    expect(transform.value.getMaxScaleOnAxis(), 1);
    expect(find.byKey(const Key('comic-reset-zoom')), findsNothing);
    expect(
      tester.widget<PageCurlViewport>(find.byType(PageCurlViewport)).enabled,
      isTrue,
    );
    transform.value = Matrix4.diagonal3Values(3, 3, 1);
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit0);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(transform.value.getMaxScaleOnAxis(), 1);
    expect(session.readCalls, reads);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'failed page preparation stays on source and retries without a stale commit',
    (tester) async {
      await _setWindow(tester, const Size(390, 844));
      final session = _RetryComicReaderSession();
      final progress = _ReadingProgressRepository();
      await _pumpReader(tester, session: session, progress: progress);
      await tester.tap(find.byKey(const Key('comic-turn-right')));
      await tester.pumpAndSettle();
      expect(_pagePosition('1 / 3'), findsOneWidget);
      expect(progress.saved, isEmpty);
      await tester.tap(find.byKey(const Key('comic-turn-right')));
      await tester.pumpAndSettle();
      expect(_pagePosition('2 / 3'), findsOneWidget);
      expect((progress.saved.single.locator as ComicPageLocator).pageIndex, 1);
      expect(session.failures, 1);
      expect(tester.takeException(), isNull);
    },
  );

  for (final rtl in [false, true]) {
    testWidgets('double-page paper turn preserves page mapping with rtl=$rtl', (
      tester,
    ) async {
      await _setWindow(tester, const Size(800, 1000));
      final progress = _ReadingProgressRepository(
        ReadingProgress(
          publicationId: 'bobby',
          locator: const ComicPageLocator(1),
          updatedAt: DateTime(2026),
        ),
      );
      await _pumpReader(
        tester,
        showControls: false,
        session: const _ManyComicReaderSession(),
        progress: progress,
        preferences: _ComicReadingPreferencesRepository(
          ComicReadingPreferences(
            doublePage: true,
            mode: rtl
                ? ComicReadingMode.rightToLeft
                : ComicReadingMode.leftToRight,
          ),
        ),
      );
      expect(_pagePosition('2–3 / 8'), findsOneWidget);
      final rect = tester.getRect(find.byType(PageCurlViewport));
      final start = Offset(
        rtl ? rect.left + 24 : rect.right - 24,
        rect.center.dy,
      );
      final end = Offset(
        rtl ? rect.right - 24 : rect.left + 24,
        rect.center.dy + 20,
      );
      final drag = await tester.startGesture(start);
      await drag.moveTo(end);
      await tester.pumpAndSettle();
      final painter =
          tester
                  .widget<CustomPaint>(
                    find.byKey(const Key('reader-page-curl')),
                  )
                  .painter!
              as CurlPainter;
      expect(painter.spread, isTrue);
      expect(painter.images, hasLength(4));
      expect(_pagePosition('2–3 / 8'), findsOneWidget);
      await drag.up();
      await tester.pumpAndSettle();
      expect(_pagePosition('4–5 / 8'), findsOneWidget);
      expect((progress.saved.last.locator as ComicPageLocator).pageIndex, 3);
      expect(tester.takeException(), isNull);
    });
  }

  for (final rtl in [false, true]) {
    testWidgets('comic drag commits only after release with rtl=$rtl', (
      tester,
    ) async {
      await _setWindow(tester, const Size(390, 844));
      final progress = _ReadingProgressRepository();
      await _pumpReader(
        tester,
        showControls: false,
        progress: progress,
        preferences: _ComicReadingPreferencesRepository(
          ComicReadingPreferences(
            mode: rtl
                ? ComicReadingMode.rightToLeft
                : ComicReadingMode.leftToRight,
          ),
        ),
      );
      final rect = tester.getRect(find.byType(PageCurlViewport));
      final start = Offset(
        rtl ? rect.left + 24 : rect.right - 24,
        rect.center.dy,
      );
      final end = Offset(
        rtl ? rect.right - 24 : rect.left + 24,
        rect.center.dy + 20,
      );
      final drag = await tester.startGesture(start);
      await drag.moveTo(end);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reader-page-curl')), findsOneWidget);
      expect(_pagePosition('1 / 3'), findsOneWidget);
      await drag.up();
      await tester.pumpAndSettle();
      expect(_pagePosition('2 / 3'), findsOneWidget);
      expect((progress.saved.last.locator as ComicPageLocator).pageIndex, 1);
      await tester.sendKeyEvent(
        rtl ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight,
      );
      await tester.pumpAndSettle();
      expect(_pagePosition('3 / 3'), findsOneWidget);
      expect((progress.saved.last.locator as ComicPageLocator).pageIndex, 2);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'pinch zoom owns multi-touch and disables paper dragging until restored',
    (tester) async {
      await _setWindow(tester, const Size(390, 844));
      await _pumpReader(tester);
      final center = tester.getCenter(find.byType(PageCurlViewport));
      final first = await tester.startGesture(
        center - const Offset(25, 0),
        pointer: 1,
      );
      final second = await tester.startGesture(
        center + const Offset(25, 0),
        pointer: 2,
      );
      await first.moveTo(center - const Offset(70, 0));
      await second.moveTo(center + const Offset(70, 0));
      await tester.pump();
      await first.up();
      await second.up();
      await tester.pumpAndSettle();
      final viewer = tester.widget<InteractiveViewer>(
        find.byType(InteractiveViewer),
      );
      expect(
        viewer.transformationController!.value.getMaxScaleOnAxis(),
        greaterThan(1),
      );
      expect(
        tester.widget<PageCurlViewport>(find.byType(PageCurlViewport)).enabled,
        isFalse,
      );
      await tester.dragFrom(center, const Offset(-100, 0));
      await tester.pumpAndSettle();
      expect(_pagePosition('1 / 3'), findsOneWidget);
      expect(find.byKey(const Key('reader-page-curl')), findsNothing);
      viewer.transformationController!.value = Matrix4.identity();
      await tester.pumpAndSettle();
      expect(
        tester.widget<PageCurlViewport>(find.byType(PageCurlViewport)).enabled,
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final size in [
    const Size(390, 844),
    const Size(800, 1000),
    const Size(1200, 820),
  ]) {
    testWidgets(
      'overlays controls without shrinking the comic at ${size.width}',
      (tester) async {
        await _setWindow(tester, size);
        await _pumpReader(tester);

        final stage = find.byKey(
          Key(
            size.width >= 900
                ? 'comic-reader-desktop-stage'
                : 'comic-reader-compact-stage',
          ),
        );
        expect(
          tester.getRect(stage),
          Offset.zero & Size(size.width, size.height),
        );
        expect(
          tester.getTopLeft(find.byKey(const Key('comic-reader-toolbar'))),
          Offset.zero,
        );
        expect(_pagePosition('1 / 3'), findsOneWidget);
        expect(find.byTooltip('Reading settings'), findsOneWidget);
        expect(
          tester.widget<Image>(find.byType(Image).first).fit,
          BoxFit.contain,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'opens theme-aware comic settings and persists archive encoding',
    (tester) async {
      await _setWindow(tester, const Size(1200, 820));
      final encoding = _ArchiveEncodingRepository();
      final preferences = _ComicReadingPreferencesRepository();
      await _pumpReader(tester, encoding: encoding, preferences: preferences);
      await tester.tap(find.byTooltip('Reading settings'));
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsNothing);
      expect(
        find.byKey(const Key('comic-reader-desktop-settings')),
        findsOneWidget,
      );
      final surface = tester.widget<Material>(
        find.byKey(const Key('comic-reading-settings-surface')),
      );
      expect(
        surface.color,
        Theme.of(
          tester.element(
            find.byKey(const Key('comic-reading-settings-surface')),
          ),
        ).colorScheme.surface,
      );
      await tester.ensureVisible(
        find.byType(DropdownButtonFormField<ComicArchiveFileNameEncoding>),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byType(DropdownButtonFormField<ComicArchiveFileNameEncoding>),
      );
      await tester.pumpAndSettle();
      final unsupported = tester
          .widget<DropdownMenuItem<ComicArchiveFileNameEncoding>>(
            find
                .widgetWithText(
                  DropdownMenuItem<ComicArchiveFileNameEncoding>,
                  'EUC-KR (unavailable)',
                )
                .last,
          );
      expect(unsupported.enabled, false);
      await tester.tap(find.text('GBK').last);
      await tester.pumpAndSettle();
      expect(encoding.values['bobby'], 'gbk');
      await tester.ensureVisible(
        find.byType(DropdownButtonFormField<ComicReaderBackground>),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byType(DropdownButtonFormField<ComicReaderBackground>),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Light').last);
      await tester.pumpAndSettle();
      expect(preferences.preferences.background, ComicReaderBackground.light);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
        Colors.white,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('keeps direction and layout controls usable in a phone sheet', (
    tester,
  ) async {
    await _setWindow(tester, const Size(390, 844));
    final preferences = _ComicReadingPreferencesRepository();
    await _pumpReader(tester, preferences: preferences);
    await tester.tap(find.byTooltip('Reading settings'));
    await tester.pumpAndSettle();
    await _selectComicMode(tester, 'Right to left');
    await tester.tap(find.text('Double page'));
    await tester.pumpAndSettle();
    expect(preferences.preferences.mode, ComicReadingMode.rightToLeft);
    expect(preferences.preferences.doublePage, isTrue);
    await tester.tap(find.byTooltip('Close settings'));
    await tester.pumpAndSettle();
    expect(_pagePosition('1 / 3'), findsOneWidget);
    expect(
      tester.widget<PageCurlViewport>(find.byType(PageCurlViewport)).rtl,
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'restores a saved page and preserves it when controls are toggled',
    (tester) async {
      await _setWindow(tester, const Size(1200, 820));
      final session = _CountingComicReaderSession();
      await _pumpReader(
        tester,
        session: session,
        progress: _ReadingProgressRepository(
          ReadingProgress(
            publicationId: 'bobby',
            locator: ComicPageLocator(1),
            updatedAt: DateTime(2026),
          ),
        ),
      );
      expect(_pagePosition('2 / 3'), findsOneWidget);
      final reads = session.readCalls;

      await tester.tapAt(const Offset(600, 400));
      await tester.pump(kDoubleTapTimeout);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<AnimatedOpacity>(
              find.byKey(const Key('comic-reader-toolbar-visibility')),
            )
            .opacity,
        0,
      );
      expect(
        tester
            .widget<AnimatedOpacity>(
              find.byKey(const Key('comic-reader-progress-visibility')),
            )
            .opacity,
        0,
      );
      expect(
        tester.widget<Slider>(find.byKey(const Key('comic-page-slider'))).value,
        1,
      );
      expect(session.readCalls, reads);

      await tester.tapAt(const Offset(600, 400));
      await tester.pump(kDoubleTapTimeout);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<AnimatedOpacity>(
              find.byKey(const Key('comic-reader-toolbar-visibility')),
            )
            .opacity,
        1,
      );
      expect(_pagePosition('2 / 3'), findsOneWidget);
      expect(session.readCalls, reads);
    },
  );

  testWidgets('maps physical turn buttons to RTL and saves the final page', (
    tester,
  ) async {
    await _setWindow(tester, const Size(1200, 820));
    final progress = _ReadingProgressRepository();
    final collections = _BookCollectionRepository();
    await _pumpReader(
      tester,
      preferences: _ComicReadingPreferencesRepository(
        const ComicReadingPreferences(mode: ComicReadingMode.rightToLeft),
      ),
      progress: progress,
      collections: collections,
    );
    expect(
      Directionality.of(
        tester.element(find.byKey(const Key('comic-page-slider'))),
      ),
      TextDirection.rtl,
    );
    expect(_turnButton(tester, 'comic-turn-right').onPressed, isNull);
    expect(_turnButton(tester, 'comic-turn-left').onPressed, isNotNull);

    await tester.tap(find.byKey(const Key('comic-turn-left')));
    await tester.pumpAndSettle();
    expect(_pagePosition('2 / 3'), findsOneWidget);
    await tester.tap(find.byKey(const Key('comic-turn-left')));
    await tester.pumpAndSettle();
    expect(_pagePosition('3 / 3'), findsOneWidget);
    expect(_turnButton(tester, 'comic-turn-left').onPressed, isNull);
    expect((progress.saved.last.locator as ComicPageLocator).pageIndex, 2);
    expect(
      collections.memberships[SystemBookCollections.finished],
      contains('bobby'),
    );
    expect(
      tester
          .widget<AnimatedOpacity>(
            find.byKey(const Key('comic-reader-toolbar-visibility')),
          )
          .opacity,
      1,
    );
  });

  testWidgets('keeps the page while switching spreads and vertical mode', (
    tester,
  ) async {
    await _setWindow(tester, const Size(800, 1000));
    final preferences = _ComicReadingPreferencesRepository(
      const ComicReadingPreferences(doublePage: true),
    );
    await _pumpReader(
      tester,
      preferences: preferences,
      progress: _ReadingProgressRepository(
        ReadingProgress(
          publicationId: 'bobby',
          locator: ComicPageLocator(1),
          updatedAt: DateTime(2026),
        ),
      ),
    );
    expect(_pagePosition('2–3 / 3'), findsOneWidget);
    await tester.tap(find.byTooltip('Reading settings'));
    await tester.pumpAndSettle();
    await _selectComicMode(tester, 'Vertical scroll');
    final layout = tester.widget<SegmentedButton<bool>>(
      find.byKey(const Key('comic-reading-page-layout')),
    );
    expect(layout.onSelectionChanged, isNull);
    expect(preferences.preferences.readingMode, ReadingMode.verticalScroll);
    expect(preferences.preferences.doublePage, isTrue);
    await tester.tap(find.byTooltip('Close settings'));
    await tester.pumpAndSettle();
    expect(find.byType(PageView), findsNothing);
    expect(_pagePosition('2 / 3'), findsOneWidget);

    await tester.tap(find.byTooltip('Reading settings'));
    await tester.pumpAndSettle();
    await _selectComicMode(tester, 'Right to left');
    await _selectComicMode(tester, 'Page curl');
    await tester.tap(find.byTooltip('Close settings'));
    await tester.pumpAndSettle();
    expect(_pagePosition('2–3 / 3'), findsOneWidget);
    expect(
      tester.widget<PageCurlViewport>(find.byType(PageCurlViewport)).rtl,
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'late preceding images preserve the page after switching to vertical',
    (tester) async {
      await _setWindow(tester, const Size(800, 600));
      final session = _DelayedPrecedingComicSession();
      final progress = _ReadingProgressRepository(
        ReadingProgress(
          publicationId: 'bobby',
          locator: const ComicPageLocator(3),
          updatedAt: DateTime(2026),
        ),
      );
      await _pumpReader(
        tester,
        session: session,
        progress: progress,
        preferences: _ComicReadingPreferencesRepository(
          const ComicReadingPreferences(
            mode: ComicReadingMode.rightToLeft,
            doublePage: true,
          ),
        ),
      );
      await tester.runAsync(() async {
        for (final bytes in session.images) {
          await precacheImage(
            MemoryImage(bytes),
            tester.element(find.byType(ComicReaderPage)),
          );
        }
      });
      await tester.pumpAndSettle();
      expect(_pagePosition('4–5 / 5'), findsOneWidget);
      session.delayPreceding = true;
      await tester.tap(find.byTooltip('Reading settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vertical scroll').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      // 前三页的文件读取晚于目标页完成，真实图片高度随后撑开列表。
      session.precedingReady.complete();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Close settings'));
      await tester.pumpAndSettle();
      expect(_pagePosition('4 / 5'), findsOneWidget);
      expect(progress.saved, isNotEmpty);
      expect(
        progress.saved.map(
          (value) => (value.locator as ComicPageLocator).pageIndex,
        ),
        everyElement(3),
      );
      final targetImage = find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is MemoryImage &&
            identical((widget.image as MemoryImage).bytes, session.images[3]),
      );
      expect(targetImage, findsOneWidget);
      final viewport = tester.getRect(find.byType(ListView).first);
      final page = tester.getRect(targetImage);
      expect(page.contains(viewport.center), isTrue);
      // 真正跨过目标图片末边，使下一页覆盖视口中心，而非只靠近其页顶。
      await tester.drag(
        find.byType(ListView).first,
        Offset(0, viewport.center.dy - page.bottom - 100),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(_pagePosition('5 / 5'), findsOneWidget);
      expect((progress.saved.last.locator as ComicPageLocator).pageIndex, 4);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('horizontal scroll preserves RTL and the restored comic page', (
    tester,
  ) async {
    await _setWindow(tester, const Size(800, 1000));
    final preferences = _ComicReadingPreferencesRepository(
      const ComicReadingPreferences(mode: ComicReadingMode.rightToLeft),
    );
    await _pumpReader(tester, preferences: preferences);
    await tester.tap(find.byTooltip('Reading settings'));
    await tester.pumpAndSettle();
    await _selectComicMode(tester, 'Horizontal scroll');
    await tester.tap(find.byTooltip('Close settings'));
    await tester.pumpAndSettle();
    final viewport = tester.widget<PageCurlViewport>(
      find.byType(PageCurlViewport),
    );
    expect(viewport.slide, isTrue);
    expect(viewport.rtl, isTrue);
    await tester.dragFrom(const Offset(200, 450), const Offset(500, 0));
    await tester.pumpAndSettle();
    expect(_pagePosition('2 / 3'), findsOneWidget);
    expect(preferences.preferences.mode, ComicReadingMode.rightToLeft);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows empty comics even when an old page has been saved', (
    tester,
  ) async {
    await _setWindow(tester, const Size(390, 844));
    await _pumpReader(
      tester,
      session: const _EmptyComicReaderSession(),
      progress: _ReadingProgressRepository(
        ReadingProgress(
          publicationId: 'bobby',
          locator: ComicPageLocator(10),
          updatedAt: DateTime(2026),
        ),
      ),
    );
    expect(
      find.text('This comic does not contain any readable image pages.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('comic-page-slider')), findsNothing);
    expect(find.byTooltip('Close'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps a close action when the comic file is unavailable', (
    tester,
  ) async {
    await _setWindow(tester, const Size(390, 844));
    await _pumpReader(
      tester,
      openError: const FileSystemException('Missing comic'),
    );
    expect(find.text('File unavailable'), findsOneWidget);
    expect(find.byTooltip('Close'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Finder _pagePosition(String label) {
  final parts = label.split(' / ');
  final pages = parts.first.split('–');
  final suffix = pages.length == 1
      ? '/ ${parts.last}'
      : '–${pages.last} / ${parts.last}';
  return find.byWidgetPredicate(
    (widget) =>
        widget is Row &&
        widget.children.any((child) => child is Text && child.data == suffix) &&
        widget.children.whereType<SizedBox>().any(
          (box) =>
              box.child is ReaderPageInput &&
              (box.child! as ReaderPageInput).currentPage ==
                  int.parse(pages.first),
        ),
  );
}

Future<void> _selectComicMode(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

Future<void> _setWindow(WidgetTester tester, Size size) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  await tester.binding.setSurfaceSize(size);
  addTearDown(() async {
    await tester.binding.setSurfaceSize(null);
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

IconButton _turnButton(WidgetTester tester, String key) =>
    tester.widget<IconButton>(
      find.descendant(
        of: find.byKey(Key(key)),
        matching: find.byType(IconButton),
      ),
    );

Future<void> _pumpReader(
  WidgetTester tester, {
  ComicReaderSession session = const _ComicReaderSession(),
  Object? openError,
  _ComicReadingPreferencesRepository? preferences,
  _ArchiveEncodingRepository? encoding,
  _ReadingProgressRepository? progress,
  _BookCollectionRepository? collections,
  bool showControls = true,
  Locale? locale,
  Key? readerKey,
  bool settle = true,
}) async {
  const publication = Publication(
    id: 'bobby',
    source: LibrarySource(
      id: 'local-library',
      kind: LibrarySourceKind.local,
      name: 'Local library',
    ),
    title: 'Bobby Make-Believe',
    format: PublicationFormat.comicArchive,
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        readingStatisticsRepositoryProvider.overrideWith((ref) {
          final repository = MemoryReadingStatistics();
          ref.onDispose(repository.close);
          return repository;
        }),
        readingStatisticsPreferencesRepositoryProvider.overrideWithValue(
          MemoryReadingStatisticsPreferences(),
        ),
        publicationRepositoryProvider.overrideWithValue(
          const _PublicationRepository(publication),
        ),
        comicReaderSessionFactoryProvider.overrideWithValue(
          _ComicReaderSessionFactory(session: session, openError: openError),
        ),
        comicReadingPreferencesRepositoryProvider.overrideWithValue(
          preferences ?? _ComicReadingPreferencesRepository(),
        ),
        comicArchiveFileNameEncodingRepositoryProvider.overrideWithValue(
          encoding ?? _ArchiveEncodingRepository(),
        ),
        readingProgressRepositoryProvider.overrideWithValue(
          progress ?? _ReadingProgressRepository(),
        ),
        bookCollectionRepositoryProvider.overrideWithValue(
          collections ?? _BookCollectionRepository(),
        ),
      ],
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ComicReaderPage(
          key: readerKey,
          publicationId: 'bobby',
          title: 'Bobby Make-Believe',
          curlDecoder: _testDecode,
        ),
      ),
    ),
  );
  if (!settle) {
    await tester.pump();
    return;
  }
  await tester.pumpAndSettle();
  if (showControls && openError == null && session.document.pages.isNotEmpty) {
    await tester.tapAt(
      tester.getCenter(find.byKey(const Key('comic-reader-stage-gesture'))),
    );
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();
  }
}

class _PublicationRepository implements PublicationRepository {
  const _PublicationRepository(this.publication);

  final Publication publication;

  @override
  Future<void> delete(PublicationId id) async {}

  @override
  Future<Publication?> findByAssetLocation(Uri location) async => null;

  @override
  Future<Publication?> findById(PublicationId id) async =>
      id == publication.id ? publication : null;

  @override
  Future<List<Publication>> listPublications() async => [publication];

  @override
  Future<void> save(Publication publication) async {}

  @override
  Stream<List<Publication>> watchPublications() async* {
    yield [publication];
  }
}

class _ComicReaderSessionFactory implements ComicReaderSessionFactory {
  const _ComicReaderSessionFactory({
    this.session = const _ComicReaderSession(),
    this.openError,
  });

  final ComicReaderSession session;
  final Object? openError;

  @override
  Future<ComicReaderSession> open(Publication publication) async {
    if (openError != null) throw openError!;
    return session;
  }
}

class _ComicReaderSession implements ComicReaderSession {
  const _ComicReaderSession();

  @override
  ComicDocument get document => const ComicDocument(
    publicationId: 'bobby',
    pages: [
      ComicPageDescriptor(index: 0, name: '1.png'),
      ComicPageDescriptor(index: 1, name: '2.png'),
      ComicPageDescriptor(index: 2, name: '3.png'),
    ],
  );

  @override
  Future<Uint8List> readPage(int pageIndex) async => Uint8List.fromList([
    137,
    80,
    78,
    71,
    13,
    10,
    26,
    10,
    0,
    0,
    0,
    13,
    73,
    72,
    68,
    82,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    1,
    8,
    6,
    0,
    0,
    0,
    31,
    21,
    196,
    137,
    0,
    0,
    0,
    13,
    73,
    68,
    65,
    84,
    8,
    215,
    99,
    248,
    207,
    192,
    240,
    31,
    0,
    5,
    0,
    1,
    255,
    137,
    153,
    61,
    29,
    0,
    0,
    0,
    0,
    73,
    69,
    78,
    68,
    174,
    66,
    96,
    130,
  ]);

  @override
  Future<void> close() async {}
}

class _ComicReadingPreferencesRepository
    implements ComicReadingPreferencesRepository {
  _ComicReadingPreferencesRepository([
    this.preferences = ComicReadingPreferences.defaults,
  ]);

  ComicReadingPreferences preferences;

  @override
  Future<ComicReadingPreferences> load() async => preferences;

  @override
  Future<void> save(ComicReadingPreferences preferences) async {
    this.preferences = preferences;
  }
}

class _ArchiveEncodingRepository
    implements ComicArchiveFileNameEncodingRepository {
  final values = <String, String>{};

  @override
  Future<void> delete(PublicationId publicationId) async {
    values.remove(publicationId);
  }

  @override
  Future<String?> load(PublicationId publicationId) async =>
      values[publicationId];

  @override
  Future<void> save(PublicationId publicationId, String? encodingName) async {
    if (encodingName == null) {
      values.remove(publicationId);
    } else {
      values[publicationId] = encodingName;
    }
  }
}

class _ReadingProgressRepository implements ReadingProgressRepository {
  _ReadingProgressRepository([this.progress]);

  ReadingProgress? progress;
  bool failWrites = false;
  int? failOnCall;
  int saveCalls = 0;
  Completer<void>? firstWrite;
  Future<ReadingProgress?>? pendingLoad;
  final saved = <ReadingProgress>[];

  @override
  Future<ReadingProgress?> load(PublicationId publicationId) async =>
      pendingLoad == null ? progress : await pendingLoad;

  @override
  Future<void> save(ReadingProgress progress) async {
    final call = ++saveCalls;
    if (call == 1) await firstWrite?.future;
    if (failWrites || call == failOnCall) {
      throw StateError('Storage unavailable');
    }
    this.progress = progress;
    saved.add(progress);
  }
}

class _CountingComicReaderSession extends _ComicReaderSession {
  var readCalls = 0;

  @override
  Future<Uint8List> readPage(int pageIndex) {
    readCalls++;
    return super.readPage(pageIndex);
  }
}

class _EmptyComicReaderSession extends _ComicReaderSession {
  const _EmptyComicReaderSession();

  @override
  ComicDocument get document =>
      const ComicDocument(publicationId: 'bobby', pages: []);
}

class _BookCollectionRepository implements BookCollectionRepository {
  final memberships = <String, Set<PublicationId>>{};

  @override
  Future<void> setPublications(
    String collectionId,
    Set<PublicationId> publicationIds, {
    required bool included,
  }) async {
    for (final id in publicationIds) {
      if (included) {
        await addPublication(collectionId, id);
      } else {
        await removePublication(collectionId, id);
      }
    }
  }

  @override
  Future<void> addPublication(
    String collectionId,
    PublicationId publicationId,
  ) async {
    memberships.putIfAbsent(collectionId, () => {}).add(publicationId);
  }

  @override
  Future<void> removePublication(
    String collectionId,
    PublicationId publicationId,
  ) async {
    memberships[collectionId]?.remove(publicationId);
  }

  @override
  Future<List<PublicationId>> listPublicationIds(String collectionId) async =>
      memberships[collectionId]?.toList() ?? [];
  @override
  Stream<List<PublicationId>> watchPublicationIds(String collectionId) async* {
    yield await listPublicationIds(collectionId);
  }

  @override
  Future<List<BookCollection>> listCollections() async => [];
  @override
  Future<BookCollection?> findById(String id) async => null;
  @override
  Future<void> createWithPublications(
    BookCollection collection,
    Set<PublicationId> publicationIds,
  ) async {
    await save(collection);
    await setPublications(collection.id, publicationIds, included: true);
  }

  @override
  Future<void> save(BookCollection collection) async {}
  @override
  Future<void> delete(String id) async {}
  @override
  Stream<List<BookCollection>> watchCollections() async* {
    yield [];
  }
}

// 图片解码是外部异步边界；导航测试使用同步生成的纹理，真实编解码另做像素回归。
Future<ui.Image> _testDecode(
  Uint8List bytes, {
  required int maxWidth,
  required int maxHeight,
}) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder)
      .drawRect(const Rect.fromLTWH(0, 0, 16, 16), Paint()..color = Colors.red);
  final picture = recorder.endRecording();
  try {
    return picture.toImageSync(16, 16);
  } finally {
    picture.dispose();
  }
}

class _RetryComicReaderSession extends _ComicReaderSession {
  var failures = 0;
  @override
  Future<Uint8List> readPage(int index) async {
    if (index == 1 && failures == 0) {
      failures++;
      throw StateError('Transient page failure');
    }
    return super.readPage(index);
  }
}

class _ManyComicReaderSession extends _ComicReaderSession {
  const _ManyComicReaderSession();
  @override
  ComicDocument get document => ComicDocument(
    publicationId: 'bobby',
    pages: [
      for (var i = 0; i < 8; i++) ComicPageDescriptor(index: i, name: '$i.png'),
    ],
  );
}

class _LongComicReaderSession extends _ComicReaderSession {
  const _LongComicReaderSession();
  @override
  ComicDocument get document => ComicDocument(
    publicationId: 'bobby',
    pages: [
      for (var index = 0; index < 200; index++)
        ComicPageDescriptor(index: index, name: '$index.png'),
    ],
  );
}

class _FingerprintComicSession extends _ComicReaderSession {
  const _FingerprintComicSession(this.fingerprints);
  final List<String> fingerprints;
  @override
  Future<Uint8List> readPage(int pageIndex) async => _imageBytes;
  static final _imageBytes = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAIAAAADCAYAAAC56t6BAAAAEUlEQVR4nGNwTOn5D8IMGAwAqiUNIaGw7yQAAAAASUVORK5CYII=',
  );
  @override
  ComicDocument get document => ComicDocument(
    publicationId: 'bobby',
    revision: 'new',
    pages: [
      for (final (index, fingerprint) in fingerprints.indexed)
        ComicPageDescriptor(
          index: index,
          name: '$index.png',
          fingerprint: fingerprint,
        ),
    ],
  );
}

class _DelayedPrecedingComicSession extends _FingerprintComicSession {
  _DelayedPrecedingComicSession() : super(['a', 'b', 'c', 'd', 'e']);

  final images = List.generate(
    5,
    (_) => Uint8List.fromList(_FingerprintComicSession._imageBytes),
  );
  final precedingReady = Completer<void>();
  bool delayPreceding = false;

  @override
  Future<Uint8List> readPage(int pageIndex) async {
    if (delayPreceding && pageIndex < 3) await precedingReady.future;
    return images[pageIndex];
  }
}

class _RemoteInitialComicSession extends _ComicReaderSession {
  const _RemoteInitialComicSession();
  @override
  ComicDocument get document => ComicDocument(
    publicationId: 'bobby',
    initialPageIndex: 2,
    pages: [
      for (var i = 0; i < 3; i++) ComicPageDescriptor(index: i, name: '$i.png'),
    ],
  );
}
