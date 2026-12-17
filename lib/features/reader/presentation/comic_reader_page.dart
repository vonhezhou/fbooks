import 'package:fbooks/features/reader/presentation/reader_pair_navigation.dart';
import 'package:fbooks/features/reader/presentation/reader_pane_scope.dart';
import 'package:fbooks/features/reader/presentation/reader_progress_gate.dart';

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:fbooks/application/statistics/reading_timer.dart';
import 'package:fbooks/features/reader/presentation/reader_assistance.dart';
import 'package:fbooks/features/reader/presentation/reader_bookmarks_panel.dart';
import 'package:fbooks/domain/reading/reader_display_preferences.dart';
import 'package:fbooks/domain/reading/reading_mode.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/features/reader/presentation/comic_curl_pages.dart';
import 'package:fbooks/features/reader/presentation/page_curl/page_curl_viewport.dart';
import 'package:fbooks/features/reader/presentation/page_curl/curl_painter.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:fbooks/domain/collection/book_collection.dart';
import 'package:fbooks/features/reader/presentation/reader_chrome.dart';
import 'package:fbooks/features/reader/presentation/reader_contents_panel.dart';
import 'package:fbooks/application/reader/comic_reader_session.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/application/reader/comic_position_resolver.dart';
import 'package:fbooks/domain/reading/reading_progress_repository.dart';
import 'package:fbooks/domain/collection/book_collection_repository.dart';
import 'package:fbooks/application/reader/comic_spread_index.dart';
import 'package:fbooks/application/reader/vertical_comic_page_position.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/domain/reading/comic_reading_preferences.dart';
import 'package:fbooks/domain/reading/comic_archive_file_name_encoding.dart';
import 'package:fbooks/features/reader/presentation/reader_settings_surface.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ComicReaderPage extends ConsumerStatefulWidget {
  const ComicReaderPage({
    super.key,
    required this.publicationId,
    required this.title,
    this.curlDecoder = decodeComicCurlImage,
  });

  final PublicationId publicationId;
  final String title;
  final ComicCurlDecoder curlDecoder;

  @override
  ConsumerState<ComicReaderPage> createState() => _ComicReaderPageState();
}

class _ComicReaderPageState extends ConsumerState<ComicReaderPage> {
  var _controlsVisible = false;
  var _pageViewKey = GlobalKey<_ComicPageViewState>();
  ComicReaderSession? _keySession;

  @override
  void didUpdateWidget(covariant ComicReaderPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.publicationId != widget.publicationId) {
      _controlsVisible = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final desktop = MediaQuery.sizeOf(context).width >= 900;
    final session = ref.watch(comicReaderSessionProvider(widget.publicationId));
    final preferenceState = ref.watch(
      effectiveComicReadingPreferencesProvider(widget.publicationId),
    );
    if (preferenceState.hasError) {
      return ReaderPreferencesFailure(
        title: widget.title,
        onRetry: () {
          ref.invalidate(comicReadingOverrideProvider(widget.publicationId));
          ref.invalidate(comicReadingPreferencesProvider);
        },
      );
    }
    final preferences =
        preferenceState.value ?? ComicReadingPreferences.defaults;
    if (session.asData?.value case final value?) {
      if (!identical(value, _keySession)) {
        _keySession = value;
        _pageViewKey = GlobalKey<_ComicPageViewState>();
      }
    }
    final progressLoading =
        ref.watch(readingProgressProvider(widget.publicationId)).isLoading &&
        _pageViewKey.currentState?._hasRestoredPosition != true;
    final showControls =
        _controlsVisible ||
        progressLoading ||
        session.isLoading ||
        session.hasError ||
        session.asData?.value.document.pages.isEmpty == true;
    return ReaderAssistance(
      canNavigate: session.asData?.value.document.pages.isNotEmpty == true,
      publicationId: widget.publicationId,
      controlsVisible: showControls,
      onResetZoom: () => _pageViewKey.currentState?._resetZoom(),
      layoutIdentity: (
        preferences.mode,
        preferences.readingMode,
        preferences.usesDoublePage,
      ),
      rightToLeft: preferences.mode == ComicReadingMode.rightToLeft,
      onPrevious: () => unawaited(_pageViewKey.currentState?._goToPrevious()),
      onNext: () => unawaited(_pageViewKey.currentState?._goToNext()),
      scrollBy: preferences.readingMode == ReadingMode.verticalScroll
          ? (distance) =>
                _pageViewKey.currentState?._autoScroll(distance) ??
                ReaderScrollResult.waiting
          : null,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.digit0, control: true): () =>
              _pageViewKey.currentState?._resetZoom(),
          const SingleActivator(LogicalKeyboardKey.digit0, meta: true): () =>
              _pageViewKey.currentState?._resetZoom(),
        },
        child: ReaderSurface(
          backgroundColor: comicReaderBackgroundColor(preferences.background),
          child: Stack(
            children: [
              Positioned.fill(
                child: session.when(
                  data: (value) => _ComicPageView(
                    key: _pageViewKey,
                    curlDecoder: widget.curlDecoder,
                    publicationId: widget.publicationId,
                    session: value,
                    preferences: preferences,
                    desktop: desktop,
                    controlsVisible: _controlsVisible,
                    onToggleControls: () =>
                        setState(() => _controlsVisible = !_controlsVisible),
                  ),
                  error: (error, stackTrace) => _ReaderErrorView(
                    error: error,
                    retry: () => ref.invalidate(
                      comicReaderSessionProvider(widget.publicationId),
                    ),
                  ),
                  loading: () => const Center(
                    child: CircularProgressIndicator(color: Colors.white70),
                  ),
                ),
              ),
              const ReaderFullscreenClock(),
              Align(
                alignment: Alignment.topCenter,
                child: ReaderClockContentInset(
                  child: ReaderControlsVisibility(
                    visible: showControls,
                    visibilityKey: const Key('comic-reader-toolbar-visibility'),
                    child: ReaderToolbar(
                      publicationId: widget.publicationId,
                      key: const Key('comic-reader-toolbar'),
                      title: widget.title,
                      overlay: true,
                      height: MediaQuery.sizeOf(context).width < 600 ? 56 : 64,
                      readingActions: [
                        ReaderToolbarAction(
                          label: AppLocalizations.of(context).bookmarks,
                          icon: Icons.bookmarks_outlined,
                          onPressed: () => showReaderBookmarks(
                            context,
                            publicationId: widget.publicationId,
                            currentLocator: () =>
                                _pageViewKey.currentState?._bookmarkLocator(),
                            defaultName: () => AppLocalizations.of(context)
                                .pageProgress(
                                  (_pageViewKey.currentState?._currentPage ??
                                          0) +
                                      1,
                                  _keySession?.document.pages.length ?? 0,
                                ),
                            onSelected: (locator) => _pageViewKey.currentState
                                ?._goToBookmark(locator),
                          ),
                        ),
                        ReaderToolbarAction(
                          label: AppLocalizations.of(context).tableOfContents,
                          icon: Icons.toc,
                          onPressed: () =>
                              _pageViewKey.currentState?._showContents(),
                        ),
                      ],
                      actions: [
                        const ReaderFullscreenButton(color: Colors.white),
                        IconButton(
                          tooltip: AppLocalizations.of(context).readingSettings,
                          color: Colors.white,
                          onPressed: () => _showComicReadingSettings(
                            context,
                            ref,
                            publicationId: widget.publicationId,
                          ),
                          icon: const Icon(Icons.settings),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ComicPageView extends ConsumerStatefulWidget {
  const _ComicPageView({
    super.key,
    required this.curlDecoder,
    required this.publicationId,
    required this.session,
    required this.preferences,
    required this.desktop,
    required this.controlsVisible,
    required this.onToggleControls,
  });

  final PublicationId publicationId;
  final ComicReaderSession session;
  final ComicCurlDecoder curlDecoder;
  final ComicReadingPreferences preferences;
  final bool desktop;
  final bool controlsVisible;
  final VoidCallback onToggleControls;

  @override
  ConsumerState<_ComicPageView> createState() => _ComicPageViewState();
}

class _ComicPageViewState extends ConsumerState<_ComicPageView>
    with WidgetsBindingObserver, ReaderPairNavigationState<_ComicPageView> {
  final _curl = PageCurlController();
  final _pageBytes = <int, Future<Uint8List>>{};
  final _readyPages = <int>{};
  final _zoomedPages = <int>{};
  final _warmedLayouts = <bool>{};
  final _frameKey = GlobalKey();
  Size _stageSize = Size.zero;
  ui.Image? _landingImage;
  int? _landingPage;
  late final ScrollController _verticalScrollController;
  final _verticalPageKeys = <int, GlobalKey>{};
  bool _hasRestoredPosition = false;
  var _currentPage = 0;
  Timer? _pendingVerticalPageSync;
  int? _verticalAnchorPage;
  bool _verticalAnchorScheduled = false;
  Future<void> _progressWrites = Future.value();
  bool _changingChapter = false;
  bool _positionRecoveryFailed = false;
  ({int pageIndex, int sequence})? _unsavedPosition;
  int _saveSequence = 0;
  late final ReadingProgressRepository _progressRepository;
  late final BookCollectionRepository _collectionRepository;

  void Function(Future<bool>)? _trackExit;
  @override
  void initState() {
    super.initState();
    _trackExit = ReaderProgressGate.writer(context);
    _verticalScrollController = ScrollController();
    _progressRepository = ref.read(readingProgressRepositoryProvider);
    _collectionRepository = ref.read(bookCollectionRepositoryProvider);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(_flushVisiblePage());
    }
  }

  @override
  Future<ui.AppExitResponse> didRequestAppExit() async {
    await _flushVisiblePage();
    return ui.AppExitResponse.exit;
  }

  Future<void> _flushVisiblePage() {
    if (_pendingVerticalPageSync?.isActive ?? false) {
      _pendingVerticalPageSync?.cancel();
      _syncCurrentVerticalPage();
    }
    return _flushProgress();
  }

  Future<void> _flushProgress() {
    _progressWrites = _progressWrites.then((_) async {
      final position = _unsavedPosition;
      if (position != null) await _persistPosition(position);
    });
    return _progressWrites;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pendingVerticalPageSync?.cancel();
    final saved = _flushProgress();
    _trackExit?.call(
      saved.then((_) => _unsavedPosition == null && !_positionRecoveryFailed),
    );
    _landingImage?.dispose();
    _verticalScrollController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _ComicPageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.preferences.mode == widget.preferences.mode &&
        oldWidget.preferences.readingMode == widget.preferences.readingMode &&
        oldWidget.preferences.usesDoublePage ==
            widget.preferences.usesDoublePage) {
      return;
    }
    _landingImage?.dispose();
    _landingImage = null;
    _zoomedPages.clear();
    _readyPages.clear();
    final page = _currentPage;
    _pendingVerticalPageSync?.cancel();
    _verticalAnchorPage =
        widget.preferences.readingMode == ReadingMode.verticalScroll
        ? page
        : null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _resetZoom();
      if (widget.preferences.readingMode == ReadingMode.verticalScroll) {
        unawaited(
          _goToVerticalPage(
            page,
            animate: false,
            persist: !_positionRecoveryFailed,
            retainAnchor: true,
          ),
        );
      } else if (!_positionRecoveryFailed) {
        _savePosition(_firstPageForViewer(_viewerIndexForPage(_currentPage)));
      }
    });
  }

  ReaderScrollResult _autoScroll(double distance) {
    if (!_hasRestoredPosition ||
        !_verticalScrollController.hasClients ||
        _changingChapter) {
      return ReaderScrollResult.waiting;
    }
    if (_zoomedPages.isNotEmpty || _positionRecoveryFailed) {
      return ReaderScrollResult.end;
    }
    final position = _verticalScrollController.position;
    if (position.extentAfter <= .5) return ReaderScrollResult.end;
    _verticalAnchorPage = null;
    _verticalScrollController.jumpTo(
      (position.pixels + distance).clamp(0, position.maxScrollExtent),
    );
    return ReaderScrollResult.moved;
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(readingProgressProvider(widget.publicationId));
    final pageCount = widget.session.document.pages.length;
    if (pageCount == 0) {
      return const _ReaderEmptyContentView(
        message: 'This comic does not contain any readable image pages.',
      );
    }
    // 重开时刷新进度可能暂时保留旧值，尚未完成本轮读取时不初始化页面。
    if (!_hasRestoredPosition && progress.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!progress.isLoading) {
      progress.whenData(_restorePosition);
    }
    final reader = widget.preferences.readingMode == ReadingMode.verticalScroll
        ? _buildVerticalReader(pageCount)
        : _buildHorizontalReader();
    final vertical =
        widget.preferences.readingMode == ReadingMode.verticalScroll;
    final rightToLeft = widget.preferences.mode == ComicReadingMode.rightToLeft;
    final lastVisiblePage =
        widget.preferences.usesDoublePage && _currentPage > 0
        ? (_currentPage + 1).clamp(0, pageCount - 1)
        : _currentPage;
    final canGoBack = _currentPage > 0 || _chapterIndex > 0;
    final canGoForward =
        lastVisiblePage < pageCount - 1 ||
        (_chapterIndex >= 0 &&
            _chapterIndex < widget.session.document.chapters.length - 1);
    return Stack(
      children: [
        Positioned.fill(
          child: ReaderTapRegion(
            key: const Key('comic-reader-stage-gesture'),
            onTap: widget.onToggleControls,
            onDoubleTap: _resetZoom,
            rightToLeft: rightToLeft,
            onPrevious: canGoBack ? _goToPrevious : null,
            onNext: canGoForward ? _goToNext : null,
            child: Focus(
              autofocus: true,
              child: _ComicReaderStage(
                desktop: widget.desktop,
                child: ReaderClockContentInset(child: reader),
              ),
            ),
          ),
        ),
        ReaderEndNotice(visible: !canGoForward),
        if (vertical)
          Positioned(
            right: 12,
            top: 0,
            bottom: 0,
            child: Center(
              child: ReaderControlsVisibility(
                visible: widget.controlsVisible,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ComicTurnButton(
                      icon: Icons.keyboard_arrow_up,
                      tooltip: AppLocalizations.of(context).previousPage,
                      onPressed: canGoBack ? _goToPrevious : null,
                      size: 40,
                    ),
                    const SizedBox(height: 8),
                    _ComicTurnButton(
                      icon: Icons.keyboard_arrow_down,
                      tooltip: AppLocalizations.of(context).nextPage,
                      onPressed: canGoForward ? _goToNext : null,
                      size: 40,
                    ),
                  ],
                ),
              ),
            ),
          )
        else ...[
          Positioned(
            left: 10,
            top: 0,
            bottom: 0,
            child: Center(
              child: ReaderControlsVisibility(
                visible: widget.controlsVisible,
                child: _ComicTurnButton(
                  key: const Key('comic-turn-left'),
                  icon: rightToLeft ? Icons.chevron_right : Icons.chevron_left,
                  tooltip: rightToLeft
                      ? AppLocalizations.of(context).nextPage
                      : AppLocalizations.of(context).previousPage,
                  onPressed: rightToLeft
                      ? (canGoForward ? _goToNext : null)
                      : (canGoBack ? _goToPrevious : null),
                ),
              ),
            ),
          ),
          Positioned(
            right: 10,
            top: 0,
            bottom: 0,
            child: Center(
              child: ReaderControlsVisibility(
                visible: widget.controlsVisible,
                child: _ComicTurnButton(
                  key: const Key('comic-turn-right'),
                  icon: rightToLeft ? Icons.chevron_left : Icons.chevron_right,
                  tooltip: rightToLeft
                      ? AppLocalizations.of(context).previousPage
                      : AppLocalizations.of(context).nextPage,
                  onPressed: rightToLeft
                      ? (canGoBack ? _goToPrevious : null)
                      : (canGoForward ? _goToNext : null),
                ),
              ),
            ),
          ),
        ],
        if (_zoomedPages.isNotEmpty)
          Positioned(
            right: 16,
            bottom: widget.controlsVisible ? 110 : 24,
            child: FilledButton.tonalIcon(
              key: const Key('comic-reset-zoom'),
              onPressed: _resetZoom,
              icon: const Icon(Icons.center_focus_strong),
              label: Text(AppLocalizations.of(context).resetZoom),
            ),
          ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: ReaderControlsVisibility(
            visible: widget.controlsVisible,
            visibilityKey: const Key('comic-reader-progress-visibility'),
            child: _ComicPageControls(
              currentPage: _currentPage,
              pageCount: pageCount,
              onPageSelected: _goToPage,
              doublePage: widget.preferences.usesDoublePage,
              rightToLeft: rightToLeft,
            ),
          ),
        ),
      ],
    );
  }

  void _resetZoom() {
    for (final key in _imageKeys.values) {
      key.currentState?._resetZoom();
    }
  }

  final _imageKeys = <int, GlobalKey<_ComicImageState>>{};

  ComicPageLocator _locatorForPage(int index) {
    final document = widget.session.document;
    final page = document.pages[index];
    return ComicPageLocator(
      page.chapterPageIndex ?? index,
      chapterId: document.chapterId ?? page.chapterId,
      documentRevision: document.revision,
      pageFingerprint: page.fingerprint,
    );
  }

  ComicPageLocator? _bookmarkLocator() {
    if (!_hasRestoredPosition ||
        _positionRecoveryFailed ||
        _changingChapter ||
        widget.session.document.pages.isEmpty) {
      return null;
    }
    if (widget.preferences.readingMode == ReadingMode.verticalScroll) {
      _syncCurrentVerticalPage();
    }
    return _locatorForPage(_currentPage);
  }

  Future<void> _goToBookmark(ReadingLocator locator) async {
    if (locator is! ComicPageLocator) return;
    final document = widget.session.document;
    if (document.chapterId != null &&
        locator.chapterId != null &&
        locator.chapterId != document.chapterId) {
      return _goToChapter(locator.chapterId!, position: locator);
    }
    final page = resolveComicPosition(document, locator);
    if (page == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).comicReadingPositionUnavailable,
          ),
        ),
      );
      return;
    }
    await _goToPage(page);
  }

  void _showContents() {
    final chapters = widget.session.document.chapters;
    if (chapters.isNotEmpty) {
      showReaderPanel(
        context,
        desktopKey: const Key('comic-reader-desktop-contents'),
        panel: ReaderPanel.contents,
        child: ReaderContentsPanel(
          itemCount: chapters.length,
          selectedIndex: chapters.indexWhere(
            (chapter) => chapter.id == widget.session.document.chapterId,
          ),
          itemBuilder: (context, index) => ListTile(
            title: Text(chapters[index].title),
            selected: chapters[index].id == widget.session.document.chapterId,
            onTap: () {
              Navigator.pop(context);
              unawaited(_goToChapter(chapters[index].id));
            },
          ),
        ),
      );
      return;
    }
    final pageCount = widget.session.document.pages.length;
    showReaderPanel(
      context,
      desktopKey: const Key('comic-reader-desktop-contents'),
      panel: ReaderPanel.contents,
      child: ReaderContentsPanel(
        itemCount: pageCount,
        selectedIndex: pageCount == 0 ? null : _currentPage,
        currentPosition: pageCount == 0
            ? null
            : AppLocalizations.of(context)
                  .pageProgress(_currentPage + 1, pageCount),
        itemBuilder: (context, index) => ListTile(
          key: Key('comic-toc-$index'),
          selected: index == _currentPage,
          leading: Text('${index + 1}'),
          title: Text(widget.session.document.pages[index].name),
          onTap: () {
            Navigator.of(context).pop();
            unawaited(_goToPage(index));
          },
        ),
      ),
    );
  }

  int get _chapterIndex => widget.session.document.chapters.indexWhere(
    (chapter) => chapter.id == widget.session.document.chapterId,
  );

  Future<void> _goToChapter(
    String id, {
    bool fromEnd = false,
    ComicPageLocator? position,
    bool Function()? isCurrent,
  }) async {
    if (_changingChapter) return;
    _changingChapter = true;
    ref
        .read(readingStatisticsCoordinatorProvider)
        .unavailable(widget.publicationId);
    try {
      await _flushProgress();
      if (!mounted || isCurrent?.call() == false) return;
      await _progressRepository.save(
        ReadingProgress(
          publicationId: widget.publicationId,
          locator:
              position ??
              ComicPageLocator(fromEnd ? 0x7fffffff : 0, chapterId: id),
          updatedAt: DateTime.now(),
        ),
      );
      if (!mounted) return;
      _unsavedPosition = null;
      ref.invalidate(readingProgressProvider(widget.publicationId));
      ref.invalidate(comicReaderSessionProvider(widget.publicationId));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).readingPositionSaveFailed,
            ),
          ),
        );
      }
    } finally {
      _changingChapter = false;
    }
  }

  void _restorePosition(ReadingProgress? progress) {
    if (_hasRestoredPosition) {
      return;
    }
    _hasRestoredPosition = true;
    final locator = progress?.locator;
    final document = widget.session.document;
    if (document.pages.isEmpty) return;
    if (locator is! ComicPageLocator && document.initialPageIndex == 0) return;
    final resolved = locator is ComicPageLocator
        ? resolveComicPosition(document, locator)
        : document.initialPageIndex.clamp(0, document.pages.length - 1);
    _positionRecoveryFailed = resolved == null;
    final pageIndex = resolved ?? 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (_positionRecoveryFailed) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).comicReadingPositionUnavailable,
            ),
          ),
        );
      }
      final target =
          widget.preferences.readingMode == ReadingMode.verticalScroll
          ? pageIndex
          : _firstPageForViewer(_viewerIndexForPage(pageIndex));
      setState(() => _currentPage = target);
      if (widget.preferences.readingMode == ReadingMode.verticalScroll) {
        unawaited(
          _goToVerticalPage(
            target,
            animate: false,
            persist: false,
            retainAnchor: true,
          ),
        );
      }
    });
  }

  void _reportStatisticsPage() {
    final document = widget.session.document;
    if (!mounted || !_hasRestoredPosition || document.pages.isEmpty) return;
    if (_imageKeys[_currentPage]?.currentState?._readySent != true) {
      ref
          .read(readingStatisticsCoordinatorProvider)
          .unavailable(widget.publicationId);
      return;
    }
    _reportPairedComicPosition();
    refreshPairedNavigation();
    final visiblePages = widget.preferences.usesDoublePage && _currentPage > 0
        ? (document.pages.length - _currentPage).clamp(1, 2)
        : 1;
    ref
        .read(readingStatisticsCoordinatorProvider)
        .position(
          widget.publicationId,
          ReadingStatisticsPosition(
            key:
                'comic:${document.chapterId}:${document.revision}:$_currentPage',
            pageIndex: _currentPage + visiblePages - 1,
            pageCount: document.pages.length,
            visiblePages: visiblePages,
          ),
        );
  }

  @override
  bool get pairedNavigationReady =>
      _hasRestoredPosition &&
      !_changingChapter &&
      widget.session.document.pages.isNotEmpty;

  void _reportPairedComicPosition() {
    final count = widget.session.document.pages.length;
    if (count == 0) return;
    var fraction = count < 2 ? 0.0 : _currentPage / (count - 1);
    if (widget.preferences.readingMode == ReadingMode.verticalScroll) {
      final center = MediaQuery.sizeOf(context).height / 2;
      for (final entry in _verticalPageKeys.entries) {
        final box = entry.value.currentContext?.findRenderObject();
        if (box is! RenderBox || !box.attached || box.size.height <= 0) {
          continue;
        }
        final top = box
            .localToGlobal(Offset.zero, ancestor: context.findRenderObject())
            .dy;
        final within = (center - top) / box.size.height;
        if (within >= 0 && within <= 1) {
          fraction = (entry.key + within) / count;
          break;
        }
      }
    }
    final chapters = widget.session.document.chapters;
    reportPairedPosition(
      _chapterIndex < 0 || chapters.isEmpty
          ? fraction
          : (_chapterIndex + fraction) / chapters.length,
    );
  }

  @override
  Future<void> goToPairedPosition(
    double progression,
    bool Function() isCurrent,
  ) async {
    if (!pairedNavigationReady || !isCurrent()) return;
    final chapters = widget.session.document.chapters;
    var fraction = progression;
    if (chapters.isNotEmpty) {
      final offset = progression * chapters.length;
      final chapter = offset.floor().clamp(0, chapters.length - 1);
      fraction = (offset - chapter).clamp(0.0, 1.0);
      if (chapter != _chapterIndex) {
        await _goToChapter(chapters[chapter].id, isCurrent: isCurrent);
        return;
      }
    }
    final count = widget.session.document.pages.length;
    if (widget.preferences.readingMode != ReadingMode.verticalScroll) {
      if (isCurrent()) await _goToPage((fraction * (count - 1)).round());
      return;
    }
    final offset = fraction * count;
    final target = offset.floor().clamp(0, count - 1);
    await _goToVerticalPage(target, animate: false);
    if (!mounted || !isCurrent()) return;
    final box = _verticalPageKeys[target]?.currentContext?.findRenderObject();
    if (box is! RenderBox ||
        !box.attached ||
        !_verticalScrollController.hasClients) {
      return;
    }
    final top = box
        .localToGlobal(Offset.zero, ancestor: context.findRenderObject())
        .dy;
    final delta =
        top +
        (offset - target).clamp(0.0, 1.0) * box.size.height -
        MediaQuery.sizeOf(context).height / 2;
    final scroll = _verticalScrollController.position;
    _verticalScrollController.jumpTo(
      (scroll.pixels + delta).clamp(
        scroll.minScrollExtent,
        scroll.maxScrollExtent,
      ),
    );
  }

  void _savePosition(int pageIndex) {
    if (_changingChapter) return;
    _positionRecoveryFailed = false;
    final position = (pageIndex: pageIndex, sequence: ++_saveSequence);
    _unsavedPosition = position;
    setState(() {
      _currentPage = pageIndex;
      _readyPages.clear();
      _zoomedPages.clear();
      if (_landingPage != pageIndex) {
        _landingImage?.dispose();
        _landingImage = null;
        _landingPage = null;
      }
    });
    _reportStatisticsPage();
    final keep = <int>{};
    final viewer = _viewerIndexForPage(pageIndex);
    for (var i = viewer - 1; i <= viewer + 1; i++) {
      if (i >= 0 && i < _viewerCount) {
        keep.addAll(
          comicVisiblePages(
            _firstPageForViewer(i),
            widget.session.document.pages.length,
            widget.preferences,
          ),
        );
      }
    }
    _pageBytes.removeWhere((index, _) => !keep.contains(index));
    _progressWrites = _progressWrites.then((_) => _persistPosition(position));
    unawaited(_progressWrites);
  }

  Future<void> _goToPage(int pageIndex) async {
    if (widget.preferences.readingMode == ReadingMode.verticalScroll) {
      await _goToVerticalPage(pageIndex);
      return;
    }
    await _goToViewer(_viewerIndexForPage(pageIndex), animate: false);
  }

  Future<void> _goToPrevious() {
    if (_currentPage == 0 && _chapterIndex > 0) {
      return _goToChapter(
        widget.session.document.chapters[_chapterIndex - 1].id,
        fromEnd: true,
      );
    }
    if (widget.preferences.readingMode == ReadingMode.verticalScroll) {
      return _goToVerticalPage(_currentPage - 1);
    }
    return _goToViewer(
      (_viewerIndexForPage(_currentPage) - 1).clamp(0, _viewerCount - 1),
    );
  }

  Future<void> _goToNext() {
    if (_chapterIndex >= 0 &&
        _chapterIndex < widget.session.document.chapters.length - 1 &&
        _viewerIndexForPage(_currentPage) == _viewerCount - 1) {
      return _goToChapter(
        widget.session.document.chapters[_chapterIndex + 1].id,
      );
    }
    if (widget.preferences.readingMode == ReadingMode.verticalScroll) {
      return _goToVerticalPage(_currentPage + 1);
    }
    return _goToViewer(
      (_viewerIndexForPage(_currentPage) + 1).clamp(0, _viewerCount - 1),
    );
  }

  Future<void> _goToViewer(int viewerIndex, {bool animate = true}) async {
    final current = _viewerIndexForPage(_currentPage);
    if (viewerIndex == current) return;
    if (animate && _zoomedPages.isEmpty && (viewerIndex - current).abs() == 1) {
      await _curl.turn((viewerIndex - current).sign);
    } else {
      _savePosition(_firstPageForViewer(viewerIndex));
    }
  }

  Future<Uint8List> _readPage(int index) {
    final cached = _pageBytes[index];
    if (cached != null) return cached;
    late Future<Uint8List> request;
    request = Future<Uint8List>.sync(() => widget.session.readPage(index)).then(
      (bytes) => bytes,
      onError: (Object error, StackTrace stack) {
        if (identical(_pageBytes[index], request)) _pageBytes.remove(index);
        Error.throwWithStackTrace(error, stack);
      },
    );
    _pageBytes[index] = request;
    return request;
  }

  Widget _buildHorizontalReader() => LayoutBuilder(
    builder: (context, constraints) {
      _stageSize = constraints.biggest;
      final first = _firstPageForViewer(_viewerIndexForPage(_currentPage));
      final pages = comicVisiblePages(
        first,
        widget.session.document.pages.length,
        widget.preferences,
      );
      return PageCurlViewport(
        renderer:
            ref
                .watch(readerDisplayPreferencesProvider)
                .value
                ?.pageCurlRenderer ??
            PageCurlRenderer.mesh,
        controller: _curl,
        slide: widget.preferences.readingMode == ReadingMode.horizontalScroll,
        revision: (
          widget.session,
          first,
          widget.preferences.mode,
          widget.preferences.readingMode,
          widget.preferences.doublePage,
          widget.preferences.background,
          widget.curlDecoder,
        ),
        rtl: widget.preferences.mode == ComicReadingMode.rightToLeft,
        rawDrag: true,
        allowDiagonalStart: true,
        enabled: !pages.any(_zoomedPages.contains),
        paperColor: Colors.white,
        prepareTurn: (direction) async {
          final next = _viewerIndexForPage(_currentPage) + direction;
          if (next < 0 || next >= _viewerCount) return null;
          final target = _firstPageForViewer(next);
          return prepareComicCurlPages(
            currentPage: first,
            targetPage: target,
            pageCount: widget.session.document.pages.length,
            size: _stageSize,
            pixelRatio: MediaQuery.devicePixelRatioOf(context),
            preferences: widget.preferences,
            readPage: _readPage,
            decode: widget.curlDecoder,
            onCommitImage: (image) {
              _landingImage?.dispose();
              _landingImage = image;
              _landingPage = target;
            },
          );
        },
        onTurn: (direction) => _savePosition(
          _firstPageForViewer(_viewerIndexForPage(_currentPage) + direction),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _ComicFrameBoundary(
              key: _frameKey,
              child: _ComicPageSpread(
                imageKeys: _imageKeys,
                session: widget.session,
                firstPage: first,
                doublePage: widget.preferences.usesDoublePage,
                rightToLeft:
                    widget.preferences.mode == ComicReadingMode.rightToLeft,
                readPage: _readPage,
                onPageReady: _onPageReady,
                onZoomChanged: (page, zoomed) {
                  setState(() {
                    if (zoomed) {
                      _zoomedPages.add(page);
                    } else {
                      _zoomedPages.remove(page);
                    }
                  });
                },
              ),
            ),
            if (_landingImage case final image?)
              IgnorePointer(
                child: ExcludeSemantics(
                  child: RawImage(image: image, fit: BoxFit.fill),
                ),
              ),
          ],
        ),
      );
    },
  );

  void _onPageReady(int page) {
    if (!mounted) return;
    _scheduleVerticalAnchor();
    final first = _firstPageForViewer(_viewerIndexForPage(_currentPage));
    final visible = comicVisiblePages(
      first,
      widget.session.document.pages.length,
      widget.preferences,
    );
    if (!visible.contains(page)) return;
    _readyPages.add(page);
    if (!visible.every(_readyPages.contains)) return;
    if (widget.session case final PrefetchingComicSession remote) {
      // 首屏实际解码后才预取下一页，不让后台读取抢占当前页。
      unawaited(remote.prefetch(visible.last + 1));
    }
    _reportStatisticsPage();
    if (_landingImage != null) {
      setState(() {
        _landingImage?.dispose();
        _landingImage = null;
        _landingPage = null;
      });
    }
    _warmPipeline();
  }

  void _warmPipeline() {
    final layouts = [
      false,
      if (widget.preferences.usesDoublePage) true,
    ].where((spread) => !_warmedLayouts.contains(spread)).toList();
    if (layouts.isEmpty) return;
    final boundary = _frameKey.currentContext?.findRenderObject();
    if (boundary is! _RenderComicFrame || !boundary.canCapture) return;
    _warmedLayouts.addAll(layouts);
    final size = boundary.size;
    final ratio = comicCurlPixelRatio(
      size,
      MediaQuery.devicePixelRatioOf(context),
    );
    final image = boundary.toImageSync(pixelRatio: ratio);
    unawaited(() async {
      try {
        for (final spread in layouts) {
          await warmCurlMesh(
            List.filled(spread ? 4 : 2, image),
            size: size,
            pixelRatio: ratio,
            spread: spread,
            opaquePages: true,
            batchOpaqueSpread: defaultTargetPlatform == TargetPlatform.android,
            paperColor: Colors.white,
          );
        }
      } catch (_) {
        _warmedLayouts.removeAll(layouts);
      } finally {
        image.dispose();
      }
    }());
  }

  Widget _buildVerticalReader(int pageCount) {
    return NotificationListener<ScrollNotification>(
      onNotification: _handleVerticalScroll,
      child: ListView.builder(
        controller: _verticalScrollController,
        padding: const EdgeInsets.only(bottom: 8),
        itemCount: pageCount,
        itemBuilder: (context, index) => _VerticalComicPage(
          key: _verticalPageKeys.putIfAbsent(index, GlobalKey.new),
          session: widget.session,
          pageIndex: index,
          imageKey: _imageKeys.putIfAbsent(
            index,
            () => GlobalKey<_ComicImageState>(),
          ),
          gap: widget.preferences.pageGap,
          onReady: () => _onPageReady(index),
          onZoomChanged: (zoomed) => setState(() {
            if (zoomed) {
              _zoomedPages.add(index);
            } else {
              _zoomedPages.remove(index);
            }
          }),
        ),
      ),
    );
  }

  bool _handleVerticalScroll(ScrollNotification notification) {
    if (notification is UserScrollNotification &&
        notification.direction != ScrollDirection.idle) {
      _positionRecoveryFailed = false;
      _verticalAnchorPage = null;
    }
    if (_positionRecoveryFailed) return false;
    if (notification is! ScrollUpdateNotification &&
        notification is! ScrollEndNotification) {
      return false;
    }
    _pendingVerticalPageSync?.cancel();
    _pendingVerticalPageSync = Timer(
      const Duration(milliseconds: 120),
      _syncCurrentVerticalPage,
    );
    return false;
  }

  void _syncCurrentVerticalPage() {
    if (!mounted ||
        _positionRecoveryFailed ||
        _verticalAnchorPage != null ||
        widget.preferences.readingMode != ReadingMode.verticalScroll) {
      return;
    }
    final targetY = MediaQuery.sizeOf(context).height / 2;
    var nearestPage = _currentPage;
    var nearestDistance = double.infinity;
    for (final entry in _verticalPageKeys.entries) {
      final renderObject = entry.value.currentContext?.findRenderObject();
      if (renderObject is! RenderBox || !renderObject.attached) {
        continue;
      }
      final pageTop = renderObject.localToGlobal(Offset.zero).dy;
      if (pageTop <= targetY && targetY < pageTop + renderObject.size.height) {
        nearestPage = entry.key;
        break;
      }
      final distance = (pageTop - targetY).abs();
      if (distance < nearestDistance) {
        nearestDistance = distance;
        nearestPage = entry.key;
      }
    }
    if (nearestPage != _currentPage) {
      _savePosition(nearestPage);
    }
    _reportPairedComicPosition();
  }

  void _scheduleVerticalAnchor() {
    if (_verticalAnchorPage == null || _verticalAnchorScheduled) return;
    _verticalAnchorScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _verticalAnchorScheduled = false;
      final target = _verticalAnchorPage;
      if (!mounted ||
          target == null ||
          widget.preferences.readingMode != ReadingMode.verticalScroll) {
        return;
      }
      // 前序图片晚到会撑开列表，沿用目标页重新对齐，不能把占位首帧写成新进度。
      unawaited(
        _goToVerticalPage(
          target,
          animate: false,
          persist: false,
          retainAnchor: true,
        ),
      );
    });
  }

  Future<void> _goToVerticalPage(
    int pageIndex, {
    bool animate = true,
    bool persist = true,
    bool retainAnchor = false,
  }) async {
    final targetPage = pageIndex
        .clamp(0, widget.session.document.pages.length - 1)
        .toInt();
    _verticalAnchorPage = retainAnchor ? targetPage : null;
    _pendingVerticalPageSync?.cancel();
    if (!_verticalScrollController.hasClients) return;
    if (persist) _savePosition(targetPage);
    final targetContext = _verticalPageKeys[targetPage]?.currentContext;
    if (targetContext != null) {
      await Scrollable.ensureVisible(
        targetContext,
        alignment: .05,
        duration: animate ? const Duration(milliseconds: 220) : Duration.zero,
        curve: Curves.easeOut,
      );
      return;
    }

    final targetOffset = VerticalComicPagePosition.estimateOffset(
      pageIndex: targetPage,
      pageCount: widget.session.document.pages.length,
      maxScrollExtent: _verticalScrollController.position.maxScrollExtent,
    );
    if (animate) {
      await _verticalScrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    } else {
      _verticalScrollController.jumpTo(targetOffset);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          (retainAnchor && _verticalAnchorPage != targetPage) ||
          widget.preferences.readingMode != ReadingMode.verticalScroll) {
        return;
      }
      final context = _verticalPageKeys[targetPage]?.currentContext;
      if (context != null) {
        unawaited(
          Scrollable.ensureVisible(
            context,
            alignment: .05,
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOut,
          ),
        );
      }
    });
  }

  int get _viewerCount {
    return ComicSpreadIndex.viewerCount(
      pageCount: widget.session.document.pages.length,
      doublePage: widget.preferences.usesDoublePage,
    );
  }

  int _viewerIndexForPage(int pageIndex) {
    return ComicSpreadIndex.viewerIndexForPage(
      pageIndex: pageIndex,
      doublePage: widget.preferences.usesDoublePage,
    );
  }

  int _firstPageForViewer(int viewerIndex) {
    return ComicSpreadIndex.firstPageForViewer(
      viewerIndex: viewerIndex,
      doublePage: widget.preferences.usesDoublePage,
    );
  }

  Future<void> _persistPosition(
    ({int pageIndex, int sequence}) position,
  ) async {
    final pageIndex = position.pageIndex;
    final document = widget.session.document;
    final chapterProgression = ((pageIndex + 1) / document.pages.length).clamp(
      0.0,
      1.0,
    );
    final chapterIndex = document.chapters.indexWhere(
      (chapter) => chapter.id == document.chapterId,
    );
    final progression = chapterIndex < 0
        ? chapterProgression
        : (chapterIndex + chapterProgression) / document.chapters.length;
    try {
      await _progressRepository.save(
        ReadingProgress(
          publicationId: widget.publicationId,
          locator: _locatorForPage(pageIndex),
          progression: progression,
          updatedAt: DateTime.now(),
        ),
      );
      if (pageIndex == widget.session.document.pages.length - 1 &&
          (widget.session.document.chapters.isEmpty ||
              widget.session.document.chapterId ==
                  widget.session.document.chapters.last.id)) {
        await _collectionRepository.addPublication(
          SystemBookCollections.finished,
          widget.publicationId,
        );
      }
      if (_unsavedPosition == position) _unsavedPosition = null;
    } catch (_) {
      // 保留最新待写位置，后续翻页、切后台或关闭时可重试。
    }
  }
}

class _ComicTurnButton extends StatelessWidget {
  const _ComicTurnButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 48,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;

  @override
  Widget build(BuildContext context) => ClipOval(
    child: BackdropFilter(
      filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          fixedSize: Size.square(size),
          padding: EdgeInsets.zero,
          backgroundColor: Colors.white.withValues(alpha: .13),
          foregroundColor: Colors.white,
          disabledBackgroundColor: Colors.white.withValues(alpha: .04),
          disabledForegroundColor: Colors.white.withValues(alpha: .18),
          shape: const CircleBorder(),
        ),
        icon: Icon(icon),
      ),
    ),
  );
}

class _ComicPageControls extends StatelessWidget {
  const _ComicPageControls({
    required this.currentPage,
    required this.pageCount,
    required this.onPageSelected,
    required this.doublePage,
    required this.rightToLeft,
  });

  final int currentPage;
  final int pageCount;
  final ValueChanged<int> onPageSelected;
  final bool doublePage;
  final bool rightToLeft;

  @override
  Widget build(BuildContext context) {
    final lastVisiblePage = doublePage && currentPage > 0
        ? (currentPage + 1).clamp(0, pageCount - 1)
        : currentPage;
    final pageLabel = lastVisiblePage == currentPage
        ? '${currentPage + 1} / $pageCount'
        : '${currentPage + 1}–${lastVisiblePage + 1} / $pageCount';
    return GestureDetector(
      onTap: () {},
      behavior: HitTestBehavior.opaque,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [Colors.black.withValues(alpha: .8), Colors.transparent],
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Row(
                  children: [
                    SizedBox(
                      width: 56,
                      child: ReaderPageInput(
                        currentPage: currentPage + 1,
                        pageCount: pageCount,
                        onPageSelected: (page) => onPageSelected(page - 1),
                        foregroundColor: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      lastVisiblePage == currentPage
                          ? '/ $pageCount'
                          : '–${lastVisiblePage + 1} / $pageCount',
                      key: const Key('comic-page-label'),
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: .65),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Directionality(
                        textDirection: rightToLeft
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            activeTrackColor: Colors.white,
                            inactiveTrackColor: Colors.white24,
                            thumbColor: Colors.white,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 7,
                            ),
                            trackHeight: 4,
                          ),
                          child: Slider(
                            key: const Key('comic-page-slider'),
                            value: currentPage.toDouble(),
                            min: 0,
                            max: (pageCount - 1).toDouble(),
                            divisions: pageCount > 1 ? pageCount - 1 : null,
                            label: pageLabel,
                            onChanged: pageCount > 1
                                ? (value) => onPageSelected(value.round())
                                : null,
                          ),
                        ),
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
  }
}

class _ComicReaderStage extends StatelessWidget {
  const _ComicReaderStage({required this.desktop, required this.child});

  final bool desktop;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox.expand(
    key: desktop
        ? const Key('comic-reader-desktop-stage')
        : const Key('comic-reader-compact-stage'),
    child: child,
  );
}

class _ComicFrameBoundary extends RepaintBoundary {
  const _ComicFrameBoundary({super.key, required super.child});

  @override
  _RenderComicFrame createRenderObject(BuildContext context) =>
      _RenderComicFrame();
}

class _RenderComicFrame extends RenderRepaintBoundary {
  // 图片可能在首帧绘制前解码完成，Release 下 debugNeedsPaint 始终为 false。
  bool get canCapture =>
      hasSize && !size.isEmpty && layer?.attached == true && !debugNeedsPaint;
}

class _ComicPageSpread extends StatelessWidget {
  const _ComicPageSpread({
    required this.session,
    required this.firstPage,
    required this.doublePage,
    required this.rightToLeft,
    this.readPage,
    this.onPageReady,
    this.onZoomChanged,
    required this.imageKeys,
  });

  final Map<int, GlobalKey<_ComicImageState>> imageKeys;
  final ComicReaderSession session;
  final int firstPage;
  final bool doublePage;
  final bool rightToLeft;
  final Future<Uint8List> Function(int page)? readPage;
  final ValueChanged<int>? onPageReady;
  final void Function(int page, bool zoomed)? onZoomChanged;

  @override
  Widget build(BuildContext context) {
    final pageCount = session.document.pages.length;
    if (!doublePage || firstPage == 0 || firstPage + 1 >= pageCount) {
      return _image(firstPage);
    }
    final pageIndexes = rightToLeft
        ? [firstPage + 1, firstPage]
        : [firstPage, firstPage + 1];
    return Row(
      children: [
        for (final pageIndex in pageIndexes) ...[
          if (pageIndex != pageIndexes.first) const SizedBox(width: 4),
          Expanded(child: _image(pageIndex)),
        ],
      ],
    );
  }

  Widget _image(int page) => _ComicImage(
    key: imageKeys.putIfAbsent(page, () => GlobalKey<_ComicImageState>()),
    session: session,
    pageIndex: page,
    readPage: readPage,
    onReady: () => onPageReady?.call(page),
    onZoomChanged: (zoomed) => onZoomChanged?.call(page, zoomed),
  );
}

class _VerticalComicPage extends StatelessWidget {
  const _VerticalComicPage({
    super.key,
    required this.session,
    required this.pageIndex,
    required this.imageKey,
    required this.gap,
    required this.onZoomChanged,
    required this.onReady,
  });

  final ComicReaderSession session;
  final int pageIndex;
  final GlobalKey<_ComicImageState> imageKey;
  final double gap;
  final ValueChanged<bool> onZoomChanged;
  final VoidCallback onReady;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: gap),
    child: _ComicImage(
      key: imageKey,
      session: session,
      pageIndex: pageIndex,
      fitWidth: true,
      onReady: onReady,
      onZoomChanged: onZoomChanged,
    ),
  );
}

class _ComicImage extends StatefulWidget {
  const _ComicImage({
    super.key,
    required this.session,
    required this.pageIndex,
    this.fitWidth = false,
    this.readPage,
    this.onReady,
    this.onZoomChanged,
  });

  final ComicReaderSession session;
  final int pageIndex;
  final bool fitWidth;
  final Future<Uint8List> Function(int page)? readPage;
  final VoidCallback? onReady;
  final ValueChanged<bool>? onZoomChanged;

  @override
  State<_ComicImage> createState() => _ComicImageState();
}

class _ComicImageState extends State<_ComicImage> {
  // 工具栏显隐只重建界面，沿用同一图片请求以避免重新读取和闪烁。
  late Future<Uint8List> _pageBytes;
  final _transform = TransformationController();
  bool _zoomed = false, _readySent = false;
  int _imageGeneration = 0;

  void _resetZoom() => _transform.value = Matrix4.identity();

  void _transformChanged() {
    final zoomed = _transform.value.getMaxScaleOnAxis() > 1.001;
    if (zoomed == _zoomed) return;
    setState(() => _zoomed = zoomed);
    widget.onZoomChanged?.call(zoomed);
  }

  Widget _frame(
    BuildContext context,
    Widget child,
    int? frame,
    bool synchronous,
  ) {
    if (widget.fitWidth && frame == null && !synchronous) {
      return _reservePageHeight(child);
    }
    if (!_readySent && (frame != null || synchronous)) {
      _readySent = true;
      final generation = _imageGeneration;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && generation == _imageGeneration) widget.onReady?.call();
      });
    }
    return child;
  }

  Widget _loading() {
    if (widget.fitWidth) {
      return _reservePageHeight(
        const Center(child: CircularProgressIndicator()),
      );
    }
    return const Center(child: CircularProgressIndicator());
  }

  // 文件读取及首帧解码前均保留页高，避免懒列表塌缩后反复重建图片。
  Widget _reservePageHeight(Widget child) => LayoutBuilder(
    builder: (context, constraints) =>
        SizedBox(height: constraints.maxWidth, child: child),
  );

  Widget _imageError(BuildContext context, Object error, StackTrace? stack) =>
      _frame(
        context,
        const _ReaderErrorView(
          error: FormatException('Comic image cannot be decoded.'),
        ),
        0,
        true,
      );

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _pageBytes = (widget.readPage ?? widget.session.readPage)(widget.pageIndex);
    _transform.addListener(_transformChanged);
  }

  @override
  void didUpdateWidget(covariant _ComicImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session ||
        oldWidget.pageIndex != widget.pageIndex) {
      _pageBytes = (widget.readPage ?? widget.session.readPage)(
        widget.pageIndex,
      );
      _readySent = false;
      _imageGeneration++;
      _transform.removeListener(_transformChanged);
      _transform.value = Matrix4.identity();
      _zoomed = false;
      _transform.addListener(_transformChanged);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _pageBytes,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _ReaderErrorView(
            error: snapshot.error!,
            retry: () => setState(() {
              _pageBytes = (widget.readPage ?? widget.session.readPage)(
                widget.pageIndex,
              );
            }),
          );
        }
        if (!snapshot.hasData ||
            snapshot.connectionState != ConnectionState.done) {
          return _loading();
        }
        return LayoutBuilder(
          builder: (context, constraints) => InteractiveViewer(
            transformationController: _transform,
            panEnabled: _zoomed,
            maxScale: 4,
            child: widget.fitWidth
                ? Image.memory(
                    snapshot.data!,
                    frameBuilder: _frame,
                    errorBuilder: _imageError,
                    width: constraints.maxWidth,
                    fit: BoxFit.fitWidth,
                  )
                : SizedBox.expand(
                    child: Image.memory(
                      snapshot.data!,
                      fit: BoxFit.contain,
                      frameBuilder: _frame,
                      errorBuilder: _imageError,
                    ),
                  ),
          ),
        );
      },
    );
  }
}

Future<void> _showComicReadingSettings(
  BuildContext context,
  WidgetRef ref, {
  required PublicationId publicationId,
}) {
  return showReaderPanel(
    context,
    desktopKey: const Key('comic-reader-desktop-settings'),
    child: _ComicReadingSettingsPanel(
      ref: ref,
      publicationId: publicationId,
      forceBookOnly: ReaderPaneScope.maybeOf(context)?.paired == true,
    ),
  );
}

class _ComicReadingSettingsPanel extends StatefulWidget {
  const _ComicReadingSettingsPanel({
    required this.ref,
    required this.publicationId,
    required this.forceBookOnly,
  });

  final WidgetRef ref;
  final PublicationId publicationId;
  final bool forceBookOnly;

  @override
  State<_ComicReadingSettingsPanel> createState() =>
      _ComicReadingSettingsPanelState();
}

class _ComicReadingSettingsPanelState
    extends State<_ComicReadingSettingsPanel> {
  late ComicReadingPreferences preferences;
  bool get _bookOnly =>
      widget.forceBookOnly ||
      widget.ref
              .read(comicReadingOverrideProvider(widget.publicationId))
              .asData
              ?.value !=
          null;
  String? _saveError;
  bool _saving = false;
  var fileNameEncoding = ComicArchiveFileNameEncoding.auto;

  @override
  void initState() {
    super.initState();
    preferences =
        widget.ref
            .read(
              effectiveComicReadingPreferencesProvider(widget.publicationId),
            )
            .asData
            ?.value ??
        ComicReadingPreferences.defaults;
    _loadFileNameEncoding();
  }

  Future<void> _loadFileNameEncoding() async {
    final value = await widget.ref
        .read(comicArchiveFileNameEncodingRepositoryProvider)
        .load(widget.publicationId);
    if (!mounted) {
      return;
    }
    setState(() {
      fileNameEncoding = ComicArchiveFileNameEncodingX.fromStorageName(value);
    });
  }

  Future<void> _update(ComicReadingPreferences next) async {
    if (_saving) return;
    final previous = preferences;
    setState(() {
      preferences = next;
      _saving = true;
      _saveError = null;
    });
    try {
      if (_bookOnly) {
        await widget.ref
            .read(comicReadingOverrideRepositoryProvider)
            .save(widget.publicationId, next);
        widget.ref.invalidate(
          comicReadingOverrideProvider(widget.publicationId),
        );
      } else {
        await widget.ref
            .read(comicReadingPreferencesRepositoryProvider)
            .save(next);
        widget.ref.invalidate(comicReadingPreferencesProvider);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          preferences = previous;
          _saveError = '$error';
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _updateFileNameEncoding(
    ComicArchiveFileNameEncoding next,
  ) async {
    setState(() => fileNameEncoding = next);
    await widget.ref
        .read(comicArchiveFileNameEncodingRepositoryProvider)
        .save(widget.publicationId, next.storageName);
    widget.ref.invalidate(comicReaderSessionProvider(widget.publicationId));
  }

  @override
  Widget build(BuildContext context) {
    final vertical = preferences.readingMode == ReadingMode.verticalScroll;
    return ReaderSettingsPanel(
      scopeSetting: Column(
        children: [
          if (_bookOnly)
            Text(AppLocalizations.of(context).readerBookOverrideHint),
          if (_saveError != null)
            Text(
              _saveError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
      surfaceKey: const Key('comic-reading-settings-surface'),
      readingMode: ReaderSettingsReadingMode(
        value: preferences.readingMode,
        onChanged: (mode) => _update(preferences.copyWith(readingMode: mode)),
      ),
      pageLayout: ReaderSettingsPageLayout(
        controlKey: const Key('comic-reading-page-layout'),
        value: preferences.doublePage,
        onChanged: vertical
            ? null
            : (value) => _update(preferences.copyWith(doublePage: value)),
        disabledHint: vertical
            ? AppLocalizations.of(context).comicDoublePageHorizontalOnly
            : null,
      ),
      background: ReaderSettingsBackground<ComicReaderBackground>(
        value: preferences.background,
        light: ComicReaderBackground.light,
        gray: ComicReaderBackground.gray,
        sepia: ComicReaderBackground.sepia,
        dark: ComicReaderBackground.black,
        onChanged: (value) => _update(preferences.copyWith(background: value)),
      ),
      curlRenderer: preferences.readingMode == ReadingMode.paperCurl
          ? const ReaderCurlRendererSetting()
          : null,
      timeSetting: const ReaderTimeSetting(),
      children: [
        ReaderSettingsMode<ComicReadingMode>(
          key: const Key('comic-reading-direction'),
          label: AppLocalizations.of(context).readerReadingDirection,
          value: preferences.mode == ComicReadingMode.rightToLeft
              ? ComicReadingMode.rightToLeft
              : ComicReadingMode.leftToRight,
          options: [
            for (final mode in [
              ComicReadingMode.leftToRight,
              ComicReadingMode.rightToLeft,
            ])
              (mode, _modeLabel(context, mode)),
          ],
          onChanged: (mode) => _update(
            preferences.copyWith(
              mode: mode,
              readingMode: preferences.readingMode,
            ),
          ),
        ),
        ReaderSettingsField(
          label: AppLocalizations.of(context).readerPageGap,
          valueLabel: '${preferences.pageGap.round()}',
          child: Slider(
            key: const Key('comic-page-gap'),
            value: preferences.pageGap,
            min: 0,
            max: 32,
            divisions: 16,
            label: '${preferences.pageGap.round()}',
            onChanged: vertical
                ? (value) => setState(
                    () => preferences = preferences.copyWith(pageGap: value),
                  )
                : null,
            onChangeEnd: vertical
                ? (value) => _update(preferences.copyWith(pageGap: value))
                : null,
          ),
        ),
        ReaderSettingsField(
          label: AppLocalizations.of(context).comicArchiveFileNameEncoding,
          child: DropdownButtonFormField<ComicArchiveFileNameEncoding>(
            key: ValueKey(fileNameEncoding),
            initialValue: fileNameEncoding,
            isExpanded: true,
            decoration: const InputDecoration(),
            items: [
              for (final encoding in ComicArchiveFileNameEncoding.values)
                DropdownMenuItem(
                  value: encoding,
                  enabled: encoding.available,
                  child: Text(switch (encoding) {
                    ComicArchiveFileNameEncoding.auto => AppLocalizations.of(
                      context,
                    ).comicEncodingAutomatic,
                    ComicArchiveFileNameEncoding.eucKr => AppLocalizations.of(
                      context,
                    ).comicEncodingEucKrUnavailable,
                    ComicArchiveFileNameEncoding.cp737 => AppLocalizations.of(
                      context,
                    ).comicEncodingCp737Greek,
                    _ => encoding.displayName,
                  }),
                ),
            ],
            onChanged: (value) {
              if (value != null) _updateFileNameEncoding(value);
            },
          ),
        ),
      ],
    );
  }
}

String _modeLabel(BuildContext context, ComicReadingMode mode) {
  final l10n = AppLocalizations.of(context);
  return switch (mode) {
    ComicReadingMode.leftToRight => l10n.comicLeftToRight,
    ComicReadingMode.rightToLeft => l10n.comicRightToLeft,
    ComicReadingMode.vertical => l10n.comicVerticalScroll,
  };
}

class _ReaderErrorView extends StatelessWidget {
  const _ReaderErrorView({required this.error, this.retry});
  final VoidCallback? retry;

  final Object error;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final (title, message) = switch (error) {
      RemoteFileFailure.changed => (l.onlineRead, l.smbChanged),
      RemoteFileFailure.credentials => (l.onlineRead, l.smbCredentials),
      RemoteFileFailure() => (l.onlineRead, l.remoteComicUnavailable),
      FileSystemException() => (
        'File unavailable',
        'The original comic file can no longer be found. Re-import it to continue reading.',
      ),
      FormatException() => (
        'Comic cannot be read',
        'This file is incomplete or uses an unsupported comic format.',
      ),
      _ => ('Unable to open this comic', error.toString()),
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 52, color: Colors.white70),
            const SizedBox(height: 16),
            Text(
              title,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: Colors.white),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70),
            ),
            if (error == RemoteFileFailure.unavailable && retry != null)
              TextButton(onPressed: retry, child: Text(l.retry)),
          ],
        ),
      ),
    );
  }
}

class _ReaderEmptyContentView extends StatelessWidget {
  const _ReaderEmptyContentView({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.hide_image_outlined,
            size: 52,
            color: Colors.white70,
          ),
          const SizedBox(height: 16),
          Text(
            AppLocalizations.of(context).readerEmptyTitle,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70),
          ),
        ],
      ),
    ),
  );
}
