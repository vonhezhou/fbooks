import 'package:fbooks/features/reader/presentation/reader_pair_navigation.dart';
import 'package:fbooks/data/reader/pdf_annotation_ranges.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_highlight.dart';
import 'package:fbooks/application/reader/annotation_resolver.dart';
import 'package:fbooks/data/reader/pdf_annotation_evidence_reader.dart';
import 'package:fbooks/data/reader/pdf_reading_source.dart';
import 'package:fbooks/features/reader/presentation/pdf_annotations_layer.dart';
import 'package:fbooks/features/reader/presentation/pdf_selection_edge_scroll.dart';
import 'package:fbooks/features/reader/presentation/reader_annotations_panel.dart';
import 'package:fbooks/features/reader/presentation/annotation_migration_dialog.dart';
import 'package:uuid/uuid.dart';
import 'package:fbooks/features/reader/presentation/reader_pane_scope.dart';
import 'package:fbooks/features/reader/presentation/reader_progress_gate.dart';

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fbooks/application/statistics/reading_timer.dart';
import 'package:fbooks/features/reader/presentation/reader_assistance.dart';
import 'package:fbooks/features/reader/presentation/reader_bookmarks_panel.dart';
import 'package:fbooks/application/reader/book_text_search.dart';
import 'package:fbooks/features/reader/presentation/reader_search_panel.dart';
import 'package:fbooks/domain/reading/reader_display_preferences.dart';
import 'package:fbooks/domain/reading/reading_mode.dart';
import 'package:fbooks/features/reader/presentation/page_curl/page_curl_viewport.dart';
import 'package:fbooks/features/reader/presentation/pdf_curl_pages.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/domain/reading/reading_progress_repository.dart';
import 'package:fbooks/domain/reading/pdf_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/reader_contents_panel.dart';
import 'package:fbooks/features/reader/presentation/reader_settings_surface.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/gestures.dart';
import 'package:fbooks/features/reader/presentation/comic_curl_pages.dart';
import 'package:logging/logging.dart';
import 'package:fbooks/features/reader/presentation/reader_chrome.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';

class PdfReaderPage extends ConsumerStatefulWidget {
  const PdfReaderPage({
    super.key,
    required this.publicationId,
    required this.title,
  });

  final PublicationId publicationId;
  final String title;

  @override
  ConsumerState<PdfReaderPage> createState() => _PdfReaderPageState();
}

class _PdfReaderPageState extends ConsumerState<PdfReaderPage>
    with WidgetsBindingObserver, ReaderPairNavigationState<PdfReaderPage> {
  ReaderSearchController? _search;
  final _viewer = PdfViewerController();
  late final _selectionScroll = PdfSelectionEdgeScroll(_viewer);
  final _curl = PageCurlController();
  final _pdfFrame = GlobalKey();
  var _zoomed = false;
  var _selectingText = false;
  bool _hasSelectedText = false;
  double? _fittedZoom;

  late Future<Publication?> _publication;
  Timer? _pendingSave;
  var _page = 1;
  var _pageCount = 0;
  var _pageNavigationRequest = 0;
  ({int request, int page})? _pendingPageFit;
  var _controlsVisible = false;
  Future<List<PdfOutlineNode>>? _outline;
  late ReadingProgressRepository _progressRepository;
  void Function()? _releaseVersionReader;
  bool _versionSuspended = false;
  ReadingProgress? _unsavedProgress;
  ReadingProgress? _latestProgress;
  Future<void> _progressWrites = Future.value();
  AnnotationResolver? _annotationResolver;
  AnnotationResolver? _resolvedBy;
  List<ReadingAnnotation>? _resolvedSource;
  Future<List<ResolvedReadingHighlight>>? _resolvedHighlights;
  Future<PdfReadingSource>? _input;
  PdfReadingSource? _loadedInput;
  Object? _inputError;
  int _inputGeneration = 0;

  void _openInput(File file) {
    _pendingSave?.cancel();
    unawaited(_flushProgress());
    _latestProgress = null;
    final generation = ++_inputGeneration;
    _input = ref.read(pdfReadingSourceFactoryProvider)(file);
    final input = _input!;
    _progressRepository = scopeReadingProgress(
      ref.read(readingProgressRepositoryProvider),
      widget.publicationId,
      () async => (await input).identity,
    );
    unawaited(
      _input!
          .then<void>(
            (source) async {
              if (!mounted || generation != _inputGeneration) {
                await source.releaseIfUnused();
                return;
              }
              setState(() => _loadedInput = source);
            },
            onError: (Object error, StackTrace stack) {
              if (mounted && generation == _inputGeneration) {
                setState(() => _inputError = error);
              }
            },
          )
          .catchError((Object error, StackTrace stack) {
            Logger('reader.pdf').warning(
              'Unable to release unused PDF source',
              error.runtimeType,
              stack,
            );
          }),
    );
  }

  void _releaseInput() {
    _inputGeneration++;
    final input = _loadedInput;
    _input = null;
    _loadedInput = null;
    _inputError = null;
    if (input != null) {
      unawaited(
        input.releaseIfUnused().catchError((Object error, StackTrace stack) {
          Logger('reader.pdf').warning(
            'Unable to release unused PDF source',
            error.runtimeType,
            stack,
          );
        }),
      );
    }
  }

  Future<List<ResolvedReadingHighlight>> _resolveHighlights(
    List<ReadingAnnotation> annotations,
  ) {
    final resolver = _annotationResolver;
    if (annotations.isEmpty || resolver == null) return Future.value(const []);
    if (!identical(_resolvedSource, annotations) ||
        !identical(_resolvedBy, resolver)) {
      _resolvedSource = annotations;
      _resolvedBy = resolver;
      _resolvedHighlights = () async {
        final result = <ResolvedReadingHighlight>[];
        for (final annotation in annotations) {
          final resolution = await resolver.resolve(
            annotation,
            isCancelled: () =>
                !mounted || !identical(_annotationResolver, resolver),
          );
          if (resolution.isValid) {
            result.add(ResolvedReadingHighlight(annotation, resolution));
          }
        }
        return result;
      }();
    }
    return _resolvedHighlights!;
  }

  void Function(Future<bool>)? _trackExit;
  @override
  void initState() {
    super.initState();
    _trackExit = ReaderProgressGate.writer(context);
    WidgetsBinding.instance.addObserver(this);
    _viewer.addListener(_onTransformChanged);
    _progressRepository = ref.read(readingProgressRepositoryProvider);
    _releaseVersionReader = ref
        .read(publicationVersionSessionsProvider)
        .register(widget.publicationId, () async {
          if (!mounted || _versionSuspended) return;
          _pendingSave?.cancel();
          await _flushProgress();
          if (_unsavedProgress != null) {
            throw StateError('Unable to save PDF position');
          }
          if (mounted) setState(() => _versionSuspended = true);
        });
    _publication = ref
        .read(publicationRepositoryProvider)
        .findById(widget.publicationId);
  }

  @override
  void didUpdateWidget(covariant PdfReaderPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.publicationId != widget.publicationId) {
      _selectionScroll.end();
      _pendingSave?.cancel();
      unawaited(_flushProgress());
      _search?.dispose();
      _search = null;
      _pageNavigationRequest++;
      _releaseInput();
      _annotationResolver = null;
      _resolvedHighlights = null;
      _resolvedSource = null;
      _pendingPageFit = null;
      _latestProgress = null;
      _outline = null;
      _controlsVisible = false;
      _selectingText = false;
      _page = 1;
      _pageCount = 0;
      _publication = ref
          .read(publicationRepositoryProvider)
          .findById(widget.publicationId);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _selectionScroll.end();
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _pendingSave?.cancel();
      unawaited(_flushProgress());
    }
  }

  @override
  void dispose() {
    _releaseVersionReader?.call();
    _releaseInput();
    _selectionScroll.end();
    WidgetsBinding.instance.removeObserver(this);
    _search?.dispose();
    _pendingSave?.cancel();
    _viewer.removeListener(_onTransformChanged);
    final saved = _flushProgress();
    _trackExit?.call(
      saved.then((_) => _unsavedProgress == null && !_versionSuspended),
    );
    super.dispose();
  }

  void _onTransformChanged() {
    if (!mounted || !_viewer.isReady || _fittedZoom == null) return;
    _reportPairedPdfPosition();
    final zoomed = _viewer.currentZoom > _fittedZoom! * 1.01;
    if (zoomed == _zoomed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_viewer.isReady || _fittedZoom == null) return;
      final currentZoomed = _viewer.currentZoom > _fittedZoom! * 1.01;
      if (currentZoomed != _zoomed) {
        setState(() => _zoomed = currentZoomed);
        _reportStatisticsPage(_page);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_versionSuspended) {
      return Center(
        child: Text(AppLocalizations.of(context).versionReaderSuspended),
      );
    }
    final progress = ref.watch(readingProgressProvider(widget.publicationId));
    final annotations =
        ref
            .watch(readingAnnotationsProvider(widget.publicationId))
            .asData
            ?.value ??
        const <ReadingAnnotation>[];
    final colors = Theme.of(context).colorScheme;
    final preferenceState = ref.watch(
      effectivePdfReadingPreferencesProvider(widget.publicationId),
    );
    if (preferenceState.hasError) {
      return ReaderPreferencesFailure(
        title: widget.title,
        onRetry: () {
          ref.invalidate(pdfReadingOverrideProvider(widget.publicationId));
          ref.invalidate(pdfReadingPreferencesProvider);
        },
      );
    }
    final preferences =
        preferenceState.asData?.value ?? const PdfReadingPreferences();
    final background = switch (preferences.background) {
      PdfReaderBackground.light => Colors.white,
      PdfReaderBackground.gray => colors.surfaceContainerLow,
      PdfReaderBackground.black => const Color(0xFF111111),
      PdfReaderBackground.sepia => const Color(0xFFE9DFC9),
    };
    final l10n = AppLocalizations.of(context);
    final pageStep = preferences.doublePage ? 2 : 1;
    final firstPage = (_page - 1) ~/ pageStep * pageStep + 1;
    final lastPage = math.min(firstPage + pageStep - 1, _pageCount);
    return ReaderAssistance(
      canNavigate: _pageCount > 0 && _viewer.isReady,
      publicationId: widget.publicationId,
      controlsVisible: _controlsVisible || _pageCount == 0,
      selectionActive: _selectingText || _hasSelectedText,
      playbackBackground: background,
      onResetZoom: _resetZoom,
      layoutIdentity: (
        preferences.readingMode,
        preferences.doublePage,
        preferences.pageGap,
        preferences.fit,
      ),
      onPrevious: () => _turnPage(-1),
      onNext: () => _turnPage(1),
      scrollBy: preferences.readingMode == ReadingMode.verticalScroll
          ? _autoScroll
          : null,
      child: ReaderSurface(
        backgroundColor: background,
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.digit0, control: true):
                _resetZoom,
            const SingleActivator(LogicalKeyboardKey.digit0, meta: true):
                _resetZoom,
          },
          child: Focus(
            autofocus: true,
            child: Stack(
              children: [
                Positioned.fill(
                  child: ReaderClockContentInset(
                    child: _buildDocument(
                      progress,
                      annotations,
                      preferences,
                      background,
                      !preferenceState.hasValue && preferenceState.isLoading,
                    ),
                  ),
                ),
                const ReaderFullscreenClock(),
                Align(
                  alignment: Alignment.topCenter,
                  child: ReaderClockContentInset(
                    child: ReaderControlsVisibility(
                      visible: _controlsVisible || _pageCount == 0,
                      visibilityKey: const Key('pdf-reader-toolbar-visibility'),
                      child: ReaderToolbar(
                        publicationId: widget.publicationId,
                        title: widget.title,
                        height: MediaQuery.sizeOf(context).width < 600
                            ? 56
                            : 64,
                        readingActions: [
                          ReaderToolbarAction(
                            label: l10n.bookmarks,
                            icon: Icons.bookmarks_outlined,
                            onPressed: () => showReaderBookmarks(
                              context,
                              publicationId: widget.publicationId,
                              currentLocator: () =>
                                  _pageCount > 0 && _viewer.isReady
                                  ? PdfPageLocator(_page)
                                  : null,
                              defaultName: () =>
                                  l10n.pageProgress(_page, _pageCount),
                              onSelected: (locator) {
                                if (locator is PdfPageLocator) {
                                  _goToPage(locator.pageNumber);
                                }
                              },
                            ),
                          ),
                          ReaderToolbarAction(
                            label: l10n.annotations,
                            icon: Icons.edit_note,
                            onPressed: () => showReaderAnnotations(
                              context,
                              publicationId: widget.publicationId,
                              onSelected: _goToAnnotation,
                              resolver: _annotationResolver,
                            ),
                          ),
                          ReaderToolbarAction(
                            label: l10n.searchInBook,
                            icon: Icons.search,
                            onPressed: _pageCount > 0 ? _showSearch : null,
                          ),
                          ReaderToolbarAction(
                            label: l10n.tableOfContents,
                            icon: Icons.toc,
                            onPressed: _pageCount > 0 ? _showContents : null,
                          ),
                        ],
                        progress: _pageCount > 0
                            ? Text('$_page / $_pageCount')
                            : null,
                        actions: [
                          if (preferences.readingMode == ReadingMode.paperCurl)
                            IconButton(
                              tooltip: _selectingText
                                  ? l10n.pdfFinishSelection
                                  : l10n.pdfSelectText,
                              isSelected: _selectingText,
                              onPressed: _pageCount == 0
                                  ? null
                                  : () {
                                      setState(
                                        () => _selectingText = !_selectingText,
                                      );
                                      if (!_selectingText && _viewer.isReady) {
                                        unawaited(
                                          _viewer.textSelectionDelegate
                                              .clearTextSelection(),
                                        );
                                      }
                                    },
                              icon: const Icon(Icons.text_fields),
                            ),
                          IconButton(
                            tooltip: l10n.resetZoom,
                            onPressed: _pageCount > 0 ? _resetZoom : null,
                            icon: const Icon(Icons.center_focus_strong),
                          ),
                          const ReaderFullscreenButton(),
                          IconButton(
                            tooltip: l10n.readingSettings,
                            onPressed: _showSettings,
                            icon: const Icon(Icons.settings_outlined),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                ReaderEndNotice(
                  visible: _pageCount > 0 && lastPage == _pageCount,
                ),
                if (_pageCount > 0)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: ReaderControlsVisibility(
                      visible: _controlsVisible,
                      visibilityKey: const Key(
                        'pdf-reader-progress-visibility',
                      ),
                      child: ReaderPageNavigation(
                        currentPage: firstPage,
                        pageCount: _pageCount,
                        onPageSelected: _goToPage,
                        onPrevious: firstPage > 1
                            ? () => _goToPage(firstPage - pageStep)
                            : null,
                        onNext: lastPage < _pageCount
                            ? () => _goToPage(firstPage + pageStep)
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDocument(
    AsyncValue<ReadingProgress?> progress,
    List<ReadingAnnotation> annotations,
    PdfReadingPreferences preferences,
    Color background,
    bool preferencesLoading,
  ) => FutureBuilder(
    future: _publication,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done ||
          progress.isLoading ||
          preferencesLoading) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return _PdfReaderError(
          AppLocalizations.of(context)
              .unableToOpenPublication(snapshot.error.toString()),
        );
      }
      final asset = snapshot.data?.assets
          .where((asset) => asset.kind.isReadableLocalFile)
          .firstOrNull;
      if (asset == null || asset.location.scheme != 'file') {
        return _PdfReaderError(AppLocalizations.of(context).localPdfRequired);
      }
      final filePath = asset.location.toFilePath();
      if (!File(filePath).existsSync()) {
        return _PdfReaderError(AppLocalizations.of(context).pdfFileMissing);
      }
      if (_input == null) _openInput(File(filePath));
      if (_inputError != null) {
        return _PdfReaderError(
          AppLocalizations.of(context)
              .unableToOpenPublication(_inputError.toString()),
        );
      }
      final input = _loadedInput;
      if (input == null) {
        return const Center(child: CircularProgressIndicator());
      }
      final inputPublicationId = widget.publicationId;
      final page = progress.asData?.value?.locator;
      final initialPage = page is PdfPageLocator ? page.pageNumber : 1;
      final curling =
          preferences.readingMode == ReadingMode.paperCurl &&
          !_zoomed &&
          !_selectingText;
      final viewer = PdfViewer(
        input.documentRef,
        key: ValueKey(widget.publicationId),
        controller: _viewer,
        initialPageNumber: initialPage,
        params: PdfViewerParams(
          backgroundColor: background,
          textSelectionParams: PdfTextSelectionParams(
            showContextMenuAutomatically: true,
            onSelectionHandlePanStart: (anchor) => _selectionScroll.start(
              anchor,
              horizontal: preferences.usesHorizontalLayout,
            ),
            onSelectionHandlePanUpdate: (_, _) => _selectionScroll.update(),
            onSelectionHandlePanEnd: (_) => _selectionScroll.end(),
            onTextSelectionChange: (selection) {
              final selected = selection.hasSelectedText;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && _hasSelectedText != selected) {
                  setState(() => _hasSelectedText = selected);
                }
              });
              WidgetsBinding.instance.ensureVisualUpdate();
            },
          ),
          buildContextMenu: _buildPdfContextMenu,
          pageOverlaysBuilder: (context, rect, page) {
            if (annotations.isEmpty) return [];
            return [
              Positioned.fill(
                child: FutureBuilder<List<ResolvedReadingHighlight>>(
                  future: _resolveHighlights(annotations),
                  builder: (context, snapshot) => PdfAnnotationsLayer(
                    page: page,
                    annotations:
                        snapshot.connectionState == ConnectionState.done
                        ? snapshot.data ?? const []
                        : const [],
                  ),
                ),
              ),
            ];
          },
          panAxis: curling ? PanAxis.vertical : PanAxis.free,
          scrollByMouseWheel: curling ? null : .2,
          keyHandlerParams: PdfViewerKeyHandlerParams(enabled: !curling),
          onKey: (_, key, _) =>
              ReaderAssistance.of(context)?.propagatePdfKey(key) == true
              ? false
              : null,
          pageAnchor: PdfPageAnchor.all,
          // 渐进加载会更新不同纸张的尺寸，独立缩放下限可避免把整页适配误判为文档总览。
          sizeDelegateProvider: const PdfViewerSizeDelegateProviderLegacy(
            minScale: .001,
            useAlternativeFitScaleAsMinScale: false,
          ),
          margin: preferences.pageGap,
          pageDropShadow: preferences.pageShadow
              ? const BoxShadow(
                  color: Colors.black26,
                  blurRadius: 4,
                  offset: Offset(0, 2),
                )
              : null,
          layoutPages:
              preferences.doublePage || preferences.usesHorizontalLayout
              ? (pages, params) => layoutPdfPages([
                  for (final page in pages) Size(page.width, page.height),
                ], preferences: preferences)
              : null,
          scrollHorizontallyByMouseWheel: preferences.usesHorizontalLayout,
          // 全页预览限制纹理尺寸，放大后的可视区域继续由 pdfrx 分块高清渲染。
          getPageRenderingScale: (context, page, controller, estimatedScale) {
            final dimensionLimit = 4096 / math.max(page.width, page.height);
            final pixelLimit = math.sqrt(
              4 * 1024 * 1024 / (page.width * page.height),
            );
            return math.min(
              estimatedScale,
              math.min(dimensionLimit, pixelLimit),
            );
          },
          onViewSizeChanged: (size, oldSize, controller) {
            if (oldSize == null) return;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _viewer.isReady && _pageCount > 0) {
                final pending = _pendingPageFit;
                // 键盘收起时仍沿用显式跳页目标，不能用动画途中的可见页覆盖它。
                final page =
                    pending != null && pending.request == _pageNavigationRequest
                    ? pending.page
                    : _page;
                _fitPage(page, duration: Duration.zero);
              }
            });
          },
          calculateCurrentPageNumber: (viewport, pages, controller) =>
              mostVisiblePdfPage(viewport, pages, currentPage: _page),
          onPageChanged: _savePage,
          onViewerReady: (document, controller) {
            if (!mounted ||
                widget.publicationId != inputPublicationId ||
                !identical(_loadedInput, input)) {
              return;
            }
            final publicationId = inputPublicationId;
            setState(() {
              _annotationResolver = AnnotationResolver(
                bindingLookup: ref.read(annotationVersionBindingLookupProvider),
                reader: PdfAnnotationEvidenceReader(
                  publicationId: publicationId,
                  document: document,
                  identity: () => input.identity,
                  isCurrent: () =>
                      mounted &&
                      widget.publicationId == publicationId &&
                      _viewer.isReady &&
                      identical(_viewer.document, document),
                ),
                codec: ref.read(annotationAnchorProofCodecProvider),
              );
              _pageCount = document.pages.length;
              _page = document.pages.isEmpty
                  ? 1
                  : initialPage.clamp(1, document.pages.length);
              _outline = document.loadOutline().catchError((
                Object error,
                StackTrace stack,
              ) {
                Logger('PdfReaderPage')
                    .warning('Unable to load PDF outline', error, stack);
                return <PdfOutlineNode>[];
              });
            });
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _viewer.isReady && _pageCount > 0) {
                _fitPage(
                  initialPage.clamp(1, _pageCount),
                  duration: Duration.zero,
                );
                _reportPairedPdfPosition();
                refreshPairedNavigation();
              }
            });
          },
        ),
      );
      final reader = LayoutBuilder(
        builder: (context, constraints) => PageCurlViewport(
          renderer:
              ref
                  .watch(readerDisplayPreferencesProvider)
                  .value
                  ?.pageCurlRenderer ??
              PageCurlRenderer.mesh,
          controller: _curl,
          rawDrag: true,
          enabled: curling,
          revision: (
            widget.publicationId,
            preferences.readingMode,
            _page,
            preferences.doublePage,
            preferences.fit,
            preferences.pageGap,
            preferences.background,
            preferences.pageShadow,
            _selectingText,
          ),
          paperColor: Colors.white,
          prepareTurn: (direction) async {
            if (!_viewer.isReady) return null;
            final step = preferences.doublePage ? 2 : 1;
            final first = (_page - 1) ~/ step * step + 1;
            final target = first + direction * step;
            if (target < 1 || target > _pageCount) return null;
            return preparePdfCurlPages(
              document: _viewer.document,
              currentPage: first,
              targetPage: target,
              size: constraints.biggest,
              pixelRatio: MediaQuery.devicePixelRatioOf(context),
              preferences: preferences,
              background: background,
              currentImage:
                  (_pdfFrame.currentContext!.findRenderObject()
                          as RenderRepaintBoundary)
                      .toImageSync(
                        pixelRatio: comicCurlPixelRatio(
                          constraints.biggest,
                          MediaQuery.devicePixelRatioOf(context),
                        ),
                      ),
            );
          },
          onTurn: (direction) {
            final step = preferences.doublePage ? 2 : 1;
            final first = (_page - 1) ~/ step * step + 1;
            _fitPage(first + direction * step, duration: Duration.zero);
          },
          child: RepaintBoundary(key: _pdfFrame, child: viewer),
        ),
      );
      final content = !preferences.invertColors
          ? reader
          : ColorFiltered(
              colorFilter: const ColorFilter.matrix([
                -1,
                0,
                0,
                0,
                255,
                0,
                -1,
                0,
                0,
                255,
                0,
                0,
                -1,
                0,
                255,
                0,
                0,
                0,
                1,
                0,
              ]),
              child: reader,
            );
      return ReaderTapRegion(
        key: const Key('pdf-reader-stage-gesture'),
        onTap: () => setState(() => _controlsVisible = !_controlsVisible),
        onPrevious: () => _turnPage(-1),
        onNext: () => _turnPage(1),
        child: Listener(
          onPointerDown: (event) {
            _selectionScroll.pointer(event);
            // 菜单保存会清除选区，必须按按下时的真实状态阻止延迟区域翻页。
            final selectionContext = _pdfFrame.currentContext;
            if (selectionContext != null &&
                _viewer.isReady &&
                _viewer.textSelectionDelegate.hasSelectedText) {
              ReaderTapRegion.consumePointerDown(selectionContext);
            }
          },
          onPointerMove: _selectionScroll.pointer,
          onPointerUp: _selectionScroll.pointer,
          onPointerCancel: _selectionScroll.pointer,
          onPointerSignal: (event) {
            if (preferences.readingMode != ReadingMode.paperCurl ||
                _zoomed ||
                event is! PointerScrollEvent ||
                HardwareKeyboard.instance.isControlPressed) {
              return;
            }
            final delta =
                event.scrollDelta.dx.abs() > event.scrollDelta.dy.abs()
                ? event.scrollDelta.dx
                : event.scrollDelta.dy;
            if (delta == 0) return;
            GestureBinding.instance.pointerSignalResolver.register(
              event,
              (_) => _turnPage(delta.sign.toInt()),
            );
          },
          child: content,
        ),
      );
    },
  );

  void _resetZoom() => _goToPage(_page);

  void _fitPage(
    int page, {
    Duration duration = const Duration(milliseconds: 200),
  }) {
    if (!_viewer.isReady) return;
    final preferences =
        ref
            .read(effectivePdfReadingPreferencesProvider(widget.publicationId))
            .asData
            ?.value ??
        const PdfReadingPreferences();
    final layouts = _viewer.layout.pageLayouts;
    final first = preferences.doublePage ? (page - 1) ~/ 2 * 2 : page - 1;
    var rect = layouts[first];
    if (preferences.doublePage && first + 1 < layouts.length) {
      rect = rect.expandToInclude(layouts[first + 1]);
    }
    rect = rect.inflate(preferences.pageGap);
    _fittedZoom = preferences.fit == PdfPageFit.width
        ? _viewer.viewSize.width / rect.width
        : math.min(
            _viewer.viewSize.width / rect.width,
            _viewer.viewSize.height / rect.height,
          );
    if (_zoomed) setState(() => _zoomed = false);
    final request = ++_pageNavigationRequest;
    _pendingPageFit = (request: request, page: page);
    final Future<void> navigation;
    if (preferences.fit == PdfPageFit.width) {
      final zoom = _viewer.viewSize.width / rect.width;
      final center = Offset(
        rect.center.dx,
        rect.top + _viewer.viewSize.height / zoom / 2,
      );
      navigation = _viewer.goTo(
        _viewer.calcMatrixFor(center, zoom: zoom),
        duration: duration,
      );
    } else {
      navigation = _viewer.goToArea(
        rect: rect,
        anchor: PdfPageAnchor.all,
        duration: duration,
      );
    }
    unawaited(
      navigation
          .then((_) {
            if (!mounted ||
                !_viewer.isReady ||
                request != _pageNavigationRequest) {
              return;
            }
            // 宽窗口可能同时完整显示两页，跳页完成后以目标页打破可见面积平局。
            final visiblePage = mostVisiblePdfPage(
              _viewer.visibleRect,
              _viewer.layout.pageLayouts,
              currentPage: page,
            );
            _pendingPageFit = null;
            _savePage(visiblePage);
          })
          .catchError((Object error, StackTrace stack) {
            if (request == _pageNavigationRequest) _pendingPageFit = null;
            Logger('PdfReaderPage').warning(
              'Unable to complete PDF navigation: errorType=${error.runtimeType}.',
              null,
              stack,
            );
          }),
    );
  }

  Widget? _buildPdfContextMenu(
    BuildContext context,
    PdfViewerContextMenuBuilderParams params,
  ) {
    if (!_viewer.isReady) return null;
    final delegate = params.textSelectionDelegate;
    final items = <ContextMenuButtonItem>[
      if (params.isTextSelectionEnabled &&
          delegate.isCopyAllowed &&
          delegate.hasSelectedText)
        ContextMenuButtonItem(
          type: ContextMenuButtonType.copy,
          onPressed: () => delegate.copyTextSelection(),
        ),
      if (params.isTextSelectionEnabled && !delegate.isSelectingAllText)
        ContextMenuButtonItem(
          type: ContextMenuButtonType.selectAll,
          onPressed: () => delegate.selectAllText(),
        ),
    ];
    if (delegate.isCopyAllowed && delegate.hasSelectedText) {
      final l10n = AppLocalizations.of(context);
      items.addAll([
        ContextMenuButtonItem(
          label: l10n.highlightSelection,
          onPressed: () => _createPdfAnnotation(params, false),
        ),
        ContextMenuButtonItem(
          label: l10n.addNote,
          onPressed: () => _createPdfAnnotation(params, true),
        ),
      ]);
    }
    if (items.isEmpty) return null;
    return Align(
      alignment: Alignment.topLeft,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        child: _PdfSelectionToolbar(
          anchors: pdfContextMenuAnchors(
            viewport: _viewer.viewSize,
            primary: params.anchorA,
            secondary: params.anchorB,
            start: _viewer.doc2local.rectToLocal(context, params.a?.rect),
            end: _viewer.doc2local.rectToLocal(context, params.b?.rect),
          ),
          items: items,
        ),
      ),
    );
  }

  Future<void> _createPdfAnnotation(
    PdfViewerContextMenuBuilderParams params,
    bool withNote,
  ) async {
    final publicationId = widget.publicationId;
    final delegate = params.textSelectionDelegate;
    if (!delegate.isCopyAllowed) return;
    final List<PdfPageTextRange> selections;
    try {
      selections = await delegate.getSelectedTextRanges();
    } catch (error, stack) {
      Logger('PdfReaderPage')
          .warning('Unable to read PDF selection', error.runtimeType, stack);
      if (!mounted || publicationId != widget.publicationId) return;
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.selectionPositionUnavailable),
          action: SnackBarAction(
            label: l10n.retry,
            onPressed: () => _createPdfAnnotation(params, withNote),
          ),
        ),
      );
      return;
    }
    if (!mounted ||
        publicationId != widget.publicationId ||
        selections.isEmpty) {
      return;
    }
    final quote = selections.map((selection) => selection.text).join('\n');
    if (quote.trim().isEmpty) return;
    final now = DateTime.now();
    final resolver = _annotationResolver;
    final locator = pdfSelectionLocator(selections);
    if (_versionSuspended) return;
    ({String quote, String anchorProof})? captured;
    if (resolver != null) {
      try {
        captured = await resolver.capture(
          publicationId: publicationId,
          locator: locator,
          isCancelled: () =>
              !mounted ||
              widget.publicationId != publicationId ||
              !identical(_annotationResolver, resolver),
        );
      } on AnnotationResolutionCancelled {
        return;
      } on Exception {
        // 无法读取可信证据时保存为待确认。
      } on StateError {
        // 原生句柄关闭后不再发布新证据。
      }
    }
    if (!mounted ||
        publicationId != widget.publicationId ||
        !identical(_annotationResolver, resolver)) {
      return;
    }
    if (captured != null && captured.quote != quote) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).selectionPositionUnavailable,
          ),
        ),
      );
      return;
    }
    if (resolver != null) {
      params.dismissContextMenu();
      if (await offerAnnotationMigration(
        context,
        ref,
        publicationId: publicationId,
        target: locator,
        resolver: resolver,
        isCurrent: () =>
            mounted &&
            !_versionSuspended &&
            identical(_annotationResolver, resolver),
      )) {
        return;
      }
    }
    if (!mounted || _versionSuspended) return;
    final annotation = ReadingAnnotation(
      id: const Uuid().v4(),
      publicationId: publicationId,
      locator: locator,
      quote: captured?.quote ?? quote,
      anchorProof: captured?.anchorProof,
      color: AnnotationColor.yellow,
      note: '',
      createdAt: now,
      updatedAt: now,
    );
    params.dismissContextMenu();
    final repository = ref.read(readingAnnotationRepositoryProvider);
    if (withNote) {
      final saved = await editReadingAnnotation(
        context,
        annotation,
        repository,
      );
      if (mounted && saved == true) {
        ref.invalidate(readingAnnotationsProvider(publicationId));
        if (publicationId == widget.publicationId && _viewer.isReady) {
          await delegate.clearTextSelection();
        }
      }
      return;
    }
    Future<void> save() async {
      try {
        await repository.save(annotation);
        if (mounted) {
          ref.invalidate(readingAnnotationsProvider(publicationId));
          if (publicationId == widget.publicationId && _viewer.isReady) {
            await delegate.clearTextSelection();
          }
        }
      } catch (_) {
        if (!mounted) return;
        final l10n = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.annotationWriteFailed),
            action: SnackBarAction(label: l10n.retry, onPressed: save),
          ),
        );
      }
    }

    await save();
  }

  Future<void> _goToAnnotation(ReadingLocator locator) async {
    if (locator is! PdfPageLocator || !_viewer.isReady) return;
    final request = ++_pageNavigationRequest;
    final pageNumber = locator.pageNumber;
    try {
      if (pageNumber > _viewer.document.pages.length ||
          locator.textRanges.isEmpty) {
        throw StateError('PDF annotation page unavailable');
      }
      // 跳转前校验跨页选区，失效时保留当前阅读位置。
      PdfPageTextRange? first;
      for (final range in locator.textRanges) {
        if (range.pageNumber > _viewer.document.pages.length) {
          throw StateError('PDF page unavailable');
        }
        final text = await _viewer.document.pages[range.pageNumber - 1]
            .loadStructuredText();
        if (!mounted || !_viewer.isReady || request != _pageNavigationRequest) {
          return;
        }
        final resolved = resolvePdfTextRange(range, text);
        if (resolved == null) throw StateError('PDF annotation text changed');
        first ??= resolved;
      }
      final page = _viewer.document.pages[pageNumber - 1];
      final layout = _viewer.layout.pageLayouts[pageNumber - 1];
      final rect = first!.bounds
          .toRect(page: page, scaledPageSize: layout.size)
          .translate(layout.left, layout.top);
      await _viewer.goToArea(rect: rect.inflate(24), duration: Duration.zero);
      if (mounted && request == _pageNavigationRequest) _savePage(pageNumber);
    } catch (error, stack) {
      Logger(
        'PdfReaderPage',
      ).warning('Unable to resolve PDF annotation', error.runtimeType, stack);
      if (!mounted || request != _pageNavigationRequest) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).selectionPositionUnavailable,
          ),
        ),
      );
    }
  }

  void _showSearch() {
    if (!_viewer.isReady) return;
    final controller = _search ??= ReaderSearchController(
      source: ref.read(pdfBookSearchSourceProvider(_viewer.document)),
      search: ref.read(bookTextSearchProvider),
    );
    showReaderSearch(
      context,
      controller: controller,
      onSelected: _goToSearchHit,
    );
  }

  Future<void> _goToSearchHit(BookSearchHit hit) async {
    if (!_viewer.isReady) return;
    final request = ++_pageNavigationRequest;
    final page = _viewer.document.pages[hit.sectionIndex];
    try {
      final text = await page.loadText();
      if (!mounted || !_viewer.isReady || request != _pageNavigationRequest) {
        return;
      }
      if (text == null || hit.end > text.charRects.length) {
        _fitPage(page.pageNumber);
        return;
      }
      final bounds = text.charRects.boundingRect(
        start: hit.start,
        end: hit.end,
      );
      final pageRect = _viewer.layout.pageLayouts[hit.sectionIndex];
      final rect = bounds
          .toRect(page: page, scaledPageSize: pageRect.size)
          .translate(pageRect.left, pageRect.top);
      await _viewer.goToArea(rect: rect.inflate(24), duration: Duration.zero);
      if (!mounted || !_viewer.isReady || request != _pageNavigationRequest) {
        return;
      }
      _savePage(page.pageNumber);
    } catch (error, stack) {
      Logger('PdfReaderPage').warning(
        'Unable to navigate to PDF search result: errorType=${error.runtimeType}.',
        null,
        stack,
      );
    }
  }

  void _showContents() {
    showReaderPanel(
      context,
      desktopKey: const Key('pdf-reader-desktop-contents'),
      panel: ReaderPanel.contents,
      child: FutureBuilder<List<PdfOutlineNode>>(
        future: _outline,
        builder: (context, snapshot) {
          final entries = <(PdfOutlineNode, int)>[];
          void flatten(List<PdfOutlineNode> nodes, int depth) {
            for (final node in nodes) {
              entries.add((node, depth));
              flatten(node.children, depth + 1);
            }
          }

          flatten(snapshot.data ?? [], 0);
          final positions = entries.isEmpty
              ? List<int?>.generate(_pageCount, (index) => index + 1)
              : [for (final entry in entries) entry.$1.dest?.pageNumber];
          final selectedIndex = readerContentsIndexForPosition(
            positions,
            _page,
          );
          return ReaderContentsPanel(
            loading: snapshot.connectionState != ConnectionState.done,
            itemCount: positions.length,
            selectedIndex: selectedIndex,
            currentPosition: AppLocalizations.of(context)
                .pageProgress(_page, _pageCount),
            itemBuilder: (context, index) {
              final entry = entries.isEmpty ? null : entries[index];
              final page = positions[index];
              return ListTile(
                key: Key('pdf-toc-$index'),
                contentPadding: EdgeInsets.only(
                  left: 24 + math.min(entry?.$2 ?? 0, 8) * 16.0,
                  right: 24,
                ),
                selected: index == selectedIndex,
                title: Text(
                  entry?.$1.title ??
                      AppLocalizations.of(context)
                          .pageProgress(index + 1, _pageCount),
                ),
                trailing: page == null ? null : Text('$page'),
                onTap: page == null
                    ? null
                    : () {
                        Navigator.of(context).pop();
                        if (entry != null) {
                          unawaited(_viewer.goToDest(entry.$1.dest));
                        } else {
                          _goToPage(page);
                        }
                      },
              );
            },
          );
        },
      ),
    );
  }

  void _showSettings() {
    final page = _page;
    showReaderPanel(
      context,
      desktopKey: const Key('pdf-reader-desktop-settings'),
      child: _PdfReadingSettingsPanel(
        publicationId: widget.publicationId,
        forceBookOnly: ReaderPaneScope.maybeOf(context)?.paired == true,
        onChanged: (previous, next) {
          _selectionScroll.end();
          if (previous.fit != next.fit ||
              previous.direction != next.direction ||
              previous.readingMode != next.readingMode ||
              previous.doublePage != next.doublePage ||
              previous.pageGap != next.pageGap) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted || !_viewer.isReady) return;
              _viewer.invalidate();
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _goToPage(page);
              });
            });
          }
        },
      ),
    );
  }

  bool _autoScrollFailed = false;
  ReaderScrollResult _autoScroll(double distance) {
    if (_autoScrollFailed) {
      _autoScrollFailed = false;
      throw StateError('PDF scrolling failed');
    }
    if (!_viewer.isReady) return ReaderScrollResult.waiting;
    if (_zoomed) return ReaderScrollResult.end;
    final visible = _viewer.visibleRect;
    if (visible.bottom >= _viewer.documentSize.height - .5) {
      return ReaderScrollResult.end;
    }
    unawaited(
      _viewer
          .goToPosition(
            documentOffset: Offset(
              visible.left,
              visible.top + distance / _viewer.currentZoom,
            ),
          )
          .catchError((Object _) {
            _autoScrollFailed = true;
          }),
    );
    return ReaderScrollResult.moved;
  }

  void _turnPage(int direction) {
    final preferences =
        ref
            .read(effectivePdfReadingPreferencesProvider(widget.publicationId))
            .asData
            ?.value ??
        const PdfReadingPreferences();
    final step = preferences.doublePage ? 2 : 1;
    final first = (_page - 1) ~/ step * step + 1;
    if (preferences.readingMode == ReadingMode.paperCurl && !_zoomed) {
      unawaited(_curl.turn(direction));
    } else {
      _goToPage(first + direction * step);
    }
  }

  void _goToPage(int page) {
    if (_viewer.isReady && page >= 1 && page <= _pageCount) {
      _fitPage(page);
    }
  }

  void _reportStatisticsPage(int page) {
    if (!mounted || _pageCount == 0) return;
    final preferences =
        ref
            .read(effectivePdfReadingPreferencesProvider(widget.publicationId))
            .asData
            ?.value ??
        const PdfReadingPreferences();
    final spread = preferences.doublePage && !_zoomed;
    final first = spread ? (page - 1) ~/ 2 * 2 : page - 1;
    final visiblePages = spread ? math.min(2, _pageCount - first) : 1;
    ref
        .read(readingStatisticsCoordinatorProvider)
        .position(
          widget.publicationId,
          ReadingStatisticsPosition(
            key: 'pdf:$first:$visiblePages',
            pageIndex: first + visiblePages - 1,
            pageCount: _pageCount,
            visiblePages: visiblePages,
          ),
        );
  }

  @override
  bool get pairedNavigationReady => _pageCount > 0 && _viewer.isReady;

  void _reportPairedPdfPosition() {
    if (!pairedNavigationReady) return;
    final pages = _viewer.layout.pageLayouts;
    final top = _viewer.visibleRect.top;
    var index = (_page - 1).clamp(0, _pageCount - 1);
    if (top < pages[index].top || top >= pages[index].bottom) {
      final first = pages.indexWhere((page) => page.bottom > top);
      index = first < 0 ? _pageCount - 1 : first;
    }
    final page = pages[index];
    final fraction = ((top - page.top) / page.height).clamp(0.0, 1.0);
    reportPairedPosition((index + fraction) / _pageCount);
  }

  @override
  Future<void> goToPairedPosition(
    double progression,
    bool Function() isCurrent,
  ) async {
    if (!pairedNavigationReady || !isCurrent()) return;
    _pageNavigationRequest++;
    final offset = progression * _pageCount;
    final pageIndex = offset.floor().clamp(0, _pageCount - 1);
    final page = _viewer.layout.pageLayouts[pageIndex];
    final fraction = (offset - pageIndex).clamp(0.0, 1.0);
    final top = page.top + page.height * fraction;
    await _viewer.goToPosition(
      documentOffset: Offset(_viewer.visibleRect.left, top),
      zoom: _viewer.currentZoom,
      duration: Duration.zero,
    );
  }

  void _savePage(int? pageNumber) {
    if (_versionSuspended) return;
    if (pageNumber == null) return;
    _reportStatisticsPage(pageNumber);
    if (mounted) setState(() => _page = pageNumber);
    _reportPairedPdfPosition();
    refreshPairedNavigation();
    _pendingSave?.cancel();
    _unsavedProgress = ReadingProgress(
      publicationId: widget.publicationId,
      locator: PdfPageLocator(pageNumber),
      progression: _pageCount > 0
          ? (pageNumber / _pageCount).clamp(0.0, 1.0)
          : null,
      updatedAt: DateTime.now(),
    );
    _latestProgress = _unsavedProgress;
    _pendingSave = Timer(const Duration(milliseconds: 400), _flushProgress);
  }

  @override
  Future<ui.AppExitResponse> didRequestAppExit() async {
    _pendingSave?.cancel();
    await _flushProgress();
    return ui.AppExitResponse.exit;
  }

  Future<void> _flushProgress() {
    final progress = _unsavedProgress;
    _unsavedProgress = null;
    if (progress == null) return _progressWrites;
    final repository = _progressRepository;
    _progressWrites = _progressWrites
        .then((_) => repository.save(progress))
        .catchError((Object error, StackTrace stack) {
          if (identical(_latestProgress, progress)) {
            _unsavedProgress ??= progress;
          }
          Logger('PdfReaderPage')
              .warning('Unable to save PDF progress', error, stack);
        });
    return _progressWrites;
  }
}

class _PdfReaderError extends StatelessWidget {
  const _PdfReaderError(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(padding: const EdgeInsets.all(24), child: Text(message)),
  );
}

class _PdfReadingSettingsPanel extends ConsumerStatefulWidget {
  const _PdfReadingSettingsPanel({
    required this.onChanged,
    required this.publicationId,
    required this.forceBookOnly,
  });
  final PublicationId publicationId;
  final bool forceBookOnly;

  final void Function(PdfReadingPreferences, PdfReadingPreferences) onChanged;

  @override
  ConsumerState<_PdfReadingSettingsPanel> createState() =>
      _PdfReadingSettingsPanelState();
}

class _PdfReadingSettingsPanelState
    extends ConsumerState<_PdfReadingSettingsPanel> {
  late PdfReadingPreferences _preferences;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _preferences =
        ref
            .read(effectivePdfReadingPreferencesProvider(widget.publicationId))
            .asData
            ?.value ??
        const PdfReadingPreferences();
  }

  Future<void> _update(PdfReadingPreferences next) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final previous =
        container
            .read(effectivePdfReadingPreferencesProvider(widget.publicationId))
            .asData
            ?.value ??
        _preferences;
    setState(() {
      _saving = true;
      _preferences = next;
    });
    try {
      final bookOnly =
          widget.forceBookOnly ||
          container
                  .read(pdfReadingOverrideProvider(widget.publicationId))
                  .asData
                  ?.value !=
              null;
      if (bookOnly) {
        await container
            .read(pdfReadingOverrideRepositoryProvider)
            .save(widget.publicationId, next);
        container.invalidate(pdfReadingOverrideProvider(widget.publicationId));
      } else {
        await container
            .read(pdfReadingPreferencesRepositoryProvider)
            .save(next);
        container.invalidate(pdfReadingPreferencesProvider);
      }
      await container.read(
        effectivePdfReadingPreferencesProvider(widget.publicationId).future,
      );
      widget.onChanged(previous, next);
    } catch (error) {
      if (mounted) {
        setState(() => _preferences = previous);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ReaderSettingsPanel(
      scopeSetting:
          widget.forceBookOnly ||
              ref
                      .watch(pdfReadingOverrideProvider(widget.publicationId))
                      .asData
                      ?.value !=
                  null
          ? Text(l10n.readerBookOverrideHint)
          : null,
      surfaceKey: const Key('pdf-reading-settings-surface'),
      readingMode: ReaderSettingsReadingMode(
        value: _preferences.readingMode,
        onChanged: _saving
            ? null
            : (value) => _update(_preferences.copyWith(readingMode: value)),
      ),
      pageLayout: ReaderSettingsPageLayout(
        controlKey: const Key('pdf-reading-page-layout'),
        value: _preferences.doublePage,
        onChanged: _saving
            ? null
            : (value) => _update(_preferences.copyWith(doublePage: value)),
      ),
      background: ReaderSettingsBackground<PdfReaderBackground>(
        value: _preferences.background,
        light: PdfReaderBackground.light,
        gray: PdfReaderBackground.gray,
        sepia: PdfReaderBackground.sepia,
        dark: PdfReaderBackground.black,
        onChanged: _saving
            ? null
            : (value) => _update(_preferences.copyWith(background: value)),
      ),
      curlRenderer: _preferences.readingMode == ReadingMode.paperCurl
          ? const ReaderCurlRendererSetting()
          : null,
      timeSetting: const ReaderTimeSetting(),
      children: [
        ReaderSettingsField(
          label: l10n.pdfFit,
          child: DropdownButtonFormField<PdfPageFit>(
            isExpanded: true,
            key: ValueKey(_preferences.fit),
            initialValue: _preferences.fit,
            decoration: const InputDecoration(),
            items: [
              DropdownMenuItem(
                value: PdfPageFit.page,
                child: Text(l10n.pdfFitPage),
              ),
              DropdownMenuItem(
                value: PdfPageFit.width,
                child: Text(l10n.pdfFitWidth),
              ),
            ],
            onChanged: _saving
                ? null
                : (value) {
                    if (value != null) {
                      _update(_preferences.copyWith(fit: value));
                    }
                  },
          ),
        ),
        ReaderSettingsField(
          label: l10n.readerPageGap,
          valueLabel: '${_preferences.pageGap.round()}',
          child: Slider(
            key: const Key('pdf-page-gap'),
            value: _preferences.pageGap,
            min: 0,
            max: 32,
            divisions: 16,
            label: '${_preferences.pageGap.round()}',
            onChanged: _saving
                ? null
                : (value) => setState(
                    () => _preferences = _preferences.copyWith(pageGap: value),
                  ),
            onChangeEnd: _saving
                ? null
                : (value) => _update(_preferences.copyWith(pageGap: value)),
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.pdfPageShadow),
          value: _preferences.pageShadow,
          onChanged: _saving
              ? null
              : (value) => _update(_preferences.copyWith(pageShadow: value)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.pdfInvertColors),
          value: _preferences.invertColors,
          onChanged: _saving
              ? null
              : (value) => _update(_preferences.copyWith(invertColors: value)),
        ),
      ],
    );
  }
}

// 按实际可见面积确定页码，兼容横向排版及同一文档内不同纸张尺寸。
TextSelectionToolbarAnchors pdfContextMenuAnchors({
  required Size viewport,
  required Offset primary,
  Offset? secondary,
  Rect? start,
  Rect? end,
}) {
  final bounds = Offset.zero & viewport;
  Rect? visible(Rect? rect) =>
      rect != null && rect.overlaps(bounds) ? rect.intersect(bounds) : null;
  if (!bounds.contains(primary) ||
      (secondary != null && !bounds.contains(secondary))) {
    // 跨页时固定端可已离屏；使用可见字符，而非离屏手柄定位菜单。
    final focus = !bounds.contains(primary)
        ? visible(end) ?? visible(start)
        : visible(start) ?? visible(end);
    primary = focus?.topCenter ?? bounds.center;
    secondary = focus?.bottomCenter ?? bounds.center;
  }
  Offset clamp(Offset point) => Offset(
    point.dx.clamp(0, viewport.width),
    point.dy.clamp(0, viewport.height),
  );
  return TextSelectionToolbarAnchors(
    primaryAnchor: clamp(primary),
    secondaryAnchor: secondary == null ? null : clamp(secondary),
  );
}

int mostVisiblePdfPage(
  Rect viewport,
  List<Rect> pages, {
  required int currentPage,
}) {
  var selected = currentPage;
  var largestArea = 0.0;
  for (final (index, page) in pages.indexed) {
    final visible = viewport.intersect(page);
    if (visible.isEmpty) continue;
    final area = visible.width * visible.height;
    if (area > largestArea || area == largestArea && index + 1 == currentPage) {
      selected = index + 1;
      largestArea = area;
    }
  }
  return selected;
}

// 每组保留原始纸张比例，单双页共用横向／纵向排列和整组适配规则。
PdfPageLayout layoutPdfPages(
  List<Size> pages, {
  required PdfReadingPreferences preferences,
}) {
  final gap = preferences.pageGap;
  final step = preferences.doublePage ? 2 : 1;
  final horizontal = preferences.usesHorizontalLayout;
  final groups = <Size>[];
  for (var index = 0; index < pages.length; index += step) {
    final first = pages[index];
    final second = step == 2 && index + 1 < pages.length
        ? pages[index + 1]
        : null;
    groups.add(
      Size(
        first.width + (second == null ? 0 : gap + second.width),
        math.max(first.height, second?.height ?? 0),
      ),
    );
  }
  final crossExtent =
      groups.fold<double>(
        0,
        (extent, size) =>
            math.max(extent, horizontal ? size.height : size.width),
      ) +
      2 * gap;
  final layouts = <Rect>[];
  var offset = gap;
  for (final (groupIndex, size) in groups.indexed) {
    var x = horizontal ? offset : (crossExtent - size.width) / 2;
    final y = horizontal ? (crossExtent - size.height) / 2 : offset;
    for (
      var index = groupIndex * step;
      index < math.min((groupIndex + 1) * step, pages.length);
      index++
    ) {
      final page = pages[index];
      layouts.add(
        Rect.fromLTWH(
          x,
          y + (size.height - page.height) / 2,
          page.width,
          page.height,
        ),
      );
      x += page.width + gap;
    }
    offset += (horizontal ? size.width : size.height) + gap;
  }
  return PdfPageLayout(
    pageLayouts: layouts,
    documentSize: horizontal
        ? Size(offset, crossExtent)
        : Size(crossExtent, offset),
  );
}

// pdfrx 测量选区手柄时会重建菜单。按钮不变时保留实例，避免工具栏
// didUpdateWidget 重置溢出布局并取消尚未抬起的点击。
class _PdfSelectionToolbar extends StatefulWidget {
  const _PdfSelectionToolbar({required this.anchors, required this.items});
  final TextSelectionToolbarAnchors anchors;
  final List<ContextMenuButtonItem> items;

  @override
  State<_PdfSelectionToolbar> createState() => _PdfSelectionToolbarState();
}

class _PdfSelectionToolbarState extends State<_PdfSelectionToolbar> {
  List<Widget>? _buttons;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _buttons = null;
  }

  @override
  void didUpdateWidget(_PdfSelectionToolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.items.length != oldWidget.items.length ||
        widget.items.indexed.any(
          (entry) =>
              entry.$2.type != oldWidget.items[entry.$1].type ||
              entry.$2.label != oldWidget.items[entry.$1].label ||
              (entry.$2.onPressed == null) !=
                  (oldWidget.items[entry.$1].onPressed == null),
        )) {
      _buttons = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    _buttons ??= AdaptiveTextSelectionToolbar.getAdaptiveButtons(context, [
      for (final (index, item) in widget.items.indexed)
        ContextMenuButtonItem(
          type: item.type,
          label: item.label,
          // 使用最新菜单参数，不能缓存旧选区的操作闭包。
          onPressed: item.onPressed == null
              ? null
              : () => widget.items[index].onPressed?.call(),
        ),
    ]).toList();
    return AdaptiveTextSelectionToolbar(
      anchors: widget.anchors,
      children: _buttons!,
    );
  }
}
