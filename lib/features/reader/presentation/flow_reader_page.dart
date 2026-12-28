import 'package:fbooks/application/reader/kf8_preview.dart';
import 'package:fbooks/features/reader/presentation/page_fit.dart';
import 'package:fbooks/features/reader/presentation/epub_media_player.dart';
import 'package:fbooks/features/reader/presentation/epub_original_page.dart';
import 'package:fbooks/features/reader/presentation/epub_cfi_dialog.dart';
import 'package:fbooks/features/audio/presentation/playback_chrome.dart';
import 'package:fbooks/application/reader/flow_book_selection_band.dart';
import 'package:fbooks/features/reader/presentation/flow_selection_boundary.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/audio/media_overlay.dart';
import 'package:fbooks/features/audio/presentation/media_overlay_player.dart';
import 'package:fbooks/features/reader/presentation/reader_pair_navigation.dart';
import 'package:fbooks/features/speech/presentation/speech_player.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';
import 'package:fbooks/features/reader/presentation/epub_fixed_page.dart';
import 'package:fbooks/features/reader/presentation/flow_layout_notice.dart';
import 'package:fbooks/features/reader/presentation/flow_block_margin_view.dart';
import 'package:fbooks/features/reader/presentation/flow_pattern_border.dart';
import 'package:fbooks/features/reader/presentation/flow_text_decoration.dart';
import 'package:fbooks/features/reader/presentation/flow_paragraph_selection.dart';
import 'package:fbooks/features/reader/presentation/flow_table_layout.dart';
import 'package:fbooks/application/reader/flow_table_grid.dart';
import 'package:fbooks/application/reader/flow_table_caption_group.dart';
import 'package:fbooks/features/reader/presentation/flow_table_caption_layout.dart';
import 'package:fbooks/application/reader/flow_collapsed_table_layout.dart';
import 'package:fbooks/application/reader/flow_collapsed_border_metrics.dart';
import 'package:fbooks/features/reader/presentation/flow_collapsed_table_box.dart';
import 'package:fbooks/features/reader/presentation/flow_table_selection.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/domain/reading/flow_text_decoration_line.dart';
import 'package:fbooks/application/reader/flow_reading_direction.dart';
import 'package:fbooks/application/reader/flow_formula_codec.dart';
import 'package:fbooks/features/reader/presentation/reader_formula.dart';
import 'package:fbooks/features/reader/presentation/reader_pane_scope.dart';
import 'package:fbooks/features/reader/presentation/reader_progress_gate.dart';

import 'dart:async';

import 'package:flutter/services.dart' show Clipboard, ClipboardData, HapticFeedback;
import 'package:fbooks/features/reader/presentation/flow_text_selection.dart';
import 'package:fbooks/features/reader/presentation/annotation_colors.dart';

import 'package:fbooks/features/reader/presentation/reader_image.dart';
import 'package:fbooks/features/reader/presentation/annotation_migration_dialog.dart';

import 'package:fbooks/application/statistics/reading_timer.dart';
import 'package:fbooks/features/reader/presentation/reader_assistance.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:html/dom.dart' as html_dom;

import 'package:fbooks/features/reader/presentation/reader_font_settings.dart';
import 'package:fbooks/domain/reading/reader_font.dart';

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_highlight.dart';
import 'package:fbooks/application/reader/annotation_resolver.dart';
import 'package:fbooks/features/reader/presentation/reader_annotations_panel.dart';
import 'package:uuid/uuid.dart';
import 'package:fbooks/application/reader/flow_link_resolver.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/features/reader/presentation/flow_footnote_dialog.dart';
import 'package:fbooks/features/reader/presentation/reader_bookmarks_panel.dart';
import 'package:fbooks/application/reader/book_text_search.dart';
import 'package:fbooks/features/reader/presentation/reader_search_panel.dart';
import 'package:fbooks/domain/reading/reading_mode.dart';
import 'package:fbooks/domain/reading/reader_display_preferences.dart';
import 'package:fbooks/application/reader/flow_page_index.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:flutter/gestures.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/theme.dart';
import 'package:fbooks/features/reader/presentation/reader_chrome.dart';
import 'package:fbooks/features/reader/presentation/reader_contents_panel.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/domain/publication/publication_id.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/domain/reading/reading_progress_repository.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/reader_settings_surface.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:flutter_html_table/flutter_html_table.dart';
import 'package:fbooks/features/reader/presentation/reader_html_list_image.dart';
import 'package:fbooks/features/reader/presentation/reader_list_image_marker.dart';
import 'package:fbooks/features/reader/presentation/reader_counter_marker.dart';
import 'package:fbooks/features/reader/presentation/reader_html_list_numbering.dart';
import 'package:fbooks/features/reader/presentation/reader_html_background.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fbooks/features/reader/presentation/reader_background_image.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:fbooks/domain/reading/flow_box_decoration.dart';

part 'flow_fixed_reader.dart';
part 'flow_float_layout.dart';
part 'flow_vertical_reader.dart';
part 'flow_window_chapter_view.dart';
part 'flow_book_selection_view.dart';

class FlowReaderPage extends ConsumerWidget {
  const FlowReaderPage({
    super.key,
    required this.publicationId,
    required this.title,
  });

  final PublicationId publicationId;
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) => LayoutBuilder(
    builder: (context, constraints) {
      final desktop = constraints.maxWidth >= 1200;
      final session = ref.watch(flowReadingSessionProvider(publicationId));
      final effective = ref.watch(
        effectiveTextReadingPreferencesProvider(publicationId),
      );
      if (!effective.hasValue) {
        return _FlowReaderFrame(
          title: title,
          onShowSettings: () {},
          appearance: TextReadingAppearance.light,
          child: Center(
            child: effective.hasError
                ? TextButton(
                    onPressed: () {
                      ref.invalidate(textReadingPreferencesProvider);
                      ref.invalidate(
                        textReadingOverrideProvider(publicationId),
                      );
                    },
                    child: Text(
                      AppLocalizations.of(context).readerPreferencesRetry,
                    ),
                  )
                : const CircularProgressIndicator(),
          ),
        );
      }
      final preferences = effective.value!;
      final fonts =
          ref.watch(readerFontsProvider).asData?.value ?? const <ReaderFont>[];
      return Theme(
        data: _textReaderTheme(
          preferences.appearance,
          preferences: preferences,
          fonts: fonts,
        ),
        child: Builder(
          builder: (context) {
            void showSettings() =>
                _showTextReadingSettings(context, ref, publicationId);
            final bookDirection =
                ref
                    .watch(textReadingOverrideProvider(publicationId))
                    .value
                    ?.direction ??
                FlowReadingDirection.automatic;
            return session.when(
              data: (value) => _FlowChapterPager(
                key: ObjectKey(value),
                publicationId: publicationId,
                title: title,
                session: value,
                verticalDirection: bookDirection,
                preferences: preferences.copyWith(
                  direction: resolveFlowReadingDirection(
                    global:
                        ref
                            .watch(textReadingPreferencesProvider)
                            .value
                            ?.direction ??
                        FlowReadingDirection.automatic,
                    book: bookDirection,
                    declared: value.document.pageDirection,
                  ),
                ),
                desktop: desktop,
                onShowSettings: showSettings,
              ),
              error: (error, stackTrace) => _FlowReaderFrame(
                title: title,
                onShowSettings: showSettings,
                appearance: preferences.appearance,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      AppLocalizations.of(context)
                          .unableToOpenPublication(error.toString()),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
              loading: () => _FlowReaderFrame(
                title: title,
                onShowSettings: showSettings,
                appearance: preferences.appearance,
                child: const Center(child: CircularProgressIndicator()),
              ),
            );
          },
        ),
      );
    },
  );
}

class _FlowReaderFrame extends StatelessWidget {
  const _FlowReaderFrame({
    required this.title,
    this.publicationId,
    required this.onShowSettings,
    required this.appearance,
    required this.child,
    this.readingActions = const [],
    this.progress,
    this.controlsVisible = true,
  });

  final String title;
  final String? publicationId;
  final VoidCallback onShowSettings;
  final TextReadingAppearance appearance;
  final Widget child;
  final List<ReaderToolbarAction> readingActions;
  final Widget? progress;
  final bool controlsVisible;

  @override
  Widget build(BuildContext context) => ReaderSurface(
    backgroundColor: _backgroundColor(appearance),
    child: Stack(
      children: [
        Positioned.fill(child: ReaderClockContentInset(child: child)),
        const ReaderFullscreenClock(),
        Align(
          alignment: Alignment.topCenter,
          child: ReaderClockContentInset(
            child: ReaderControlsVisibility(
              visible: controlsVisible,
              visibilityKey: const Key('text-reader-toolbar-visibility'),
              child: ReaderToolbar(
                publicationId: publicationId,
                title: title,
                height: MediaQuery.sizeOf(context).width < 600 ? 56 : 64,
                readingActions: readingActions,
                progress: progress,
                actions: [
                  const ReaderFullscreenButton(),
                  IconButton(
                    tooltip: AppLocalizations.of(context).readingSettings,
                    onPressed: onShowSettings,
                    icon: const Icon(Icons.settings_outlined),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

bool _supportsPlainVertical(String? source) =>
    source == 'text:body' ||
    source?.startsWith('mobi:') == true ||
    source?.startsWith('fb2:') == true;

Object _textLayoutKey(TextReadingPreferences preferences) => (
  preferences.fontId,
  preferences.fallbackFontId,
  preferences.fontSize,
  preferences.usesDoublePage,
  preferences.lineHeight,
  preferences.horizontalPadding,
  preferences.topPadding,
  preferences.bottomPadding,
  preferences.paragraphSpacing,
  preferences.firstLineIndent,
  preferences.letterSpacing,
  preferences.alignment,
  preferences.appearance,
  preferences.direction,
  preferences.epubPageLayout,
  preferences.epubWritingMode,
  preferences.plainTextVertical,
  preferences.mode,
);

class _FlowChapterPager extends ConsumerStatefulWidget {
  const _FlowChapterPager({
    super.key,
    required this.publicationId,
    required this.title,
    required this.session,
    required this.verticalDirection,
    required this.preferences,
    required this.desktop,
    required this.onShowSettings,
  });

  final PublicationId publicationId;
  final String title;
  final FlowReadingSession session;
  final FlowReadingDirection verticalDirection;
  final TextReadingPreferences preferences;
  final bool desktop;
  final VoidCallback onShowSettings;

  @override
  ConsumerState<_FlowChapterPager> createState() => _FlowChapterPagerState();
}

class _FlowChapterPagerState extends ConsumerState<_FlowChapterPager>
    with WidgetsBindingObserver, ReaderPairNavigationState<_FlowChapterPager> {
  late final ReadingProgressRepository _progressRepository;
  void Function()? _releaseVersionReader;
  bool _versionSuspended = false;
  late final ReaderSearchController _search;
  bool _hasRestoredPosition = false;
  final _media = ValueNotifier<Object?>(null);
  var _activeChapter = 0;
  int get _currentChapter => _activeChapter;
  set _currentChapter(int value) {
    if (value == _activeChapter) return;
    _media.value = null;
    if (widget.preferences.epubEngine == EpubEngine.automatic) {
      // 自动模式按章判断。从原版跨章返回时，目标章也应先留在标准阅读。
      _originalDismissed = _originalVisible;
      _checkedOriginal = null;
    }
    _activeChapter = value;
  }

  int? _selectionAnchorChapter;
  final _chapterPositions = <int, TextOffsetLocator>{};
  Timer? _pendingProgressWrite;
  TextOffsetLocator? _pendingPosition;
  Future<void> _progressWrites = Future.value();
  final _bookProgressions = <int, double>{};
  final _syncChapterLengths = <int, int>{};
  int _linkRequest = 0;
  final _linkHistory = <TextOffsetLocator>[];
  int _positionRequest = 0;
  TextOffsetLocator? _bookmarkPosition;
  var _controlsVisible = false;
  bool _fixedFitWidth = false;
  int _fixedReset = 0;
  final _pagination = ValueNotifier<FlowPagination?>(null);
  bool get _rightToLeft =>
      _pagination.value?.verticalRightToLeft ?? widget.preferences.rightToLeft;
  final _loadedChapters = <int, FlowChapter>{};
  final _chapterSnapshots = <int, FlowPageSnapshotController>{};
  List<ReadingHighlight>? _overlayBaseAnnotations;
  TextOffsetLocator? _overlayLocator;
  List<ReadingHighlight> _overlayAnnotations = const [];
  List<ReadingHighlight>? _speechBaseAnnotations;
  TextOffsetLocator? _speechLocator;
  List<ReadingHighlight> _speechAnnotations = const [];
  static final _sessionPageIndexes = Expando<Map<Object, FlowPageIndex>>();
  late final Map<Object, FlowPageIndex> _pageIndexes;
  late FlowPageIndex _pageIndex;
  Object? _layoutKey;
  ({int chapter, int page})? _pendingPage;

  void _configurePageIndex(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final scale = MediaQuery.textScalerOf(context);
    final preferences = widget.preferences;
    final showTime =
        ref
            .watch(readerDisplayPreferencesProvider)
            .asData
            ?.value
            .showTimeInFullscreen ??
        false;
    final clockInset = showTime ? readerClockTopInset(context) : 0.0;
    final key = (
      clockInset,
      size,
      scale,
      _textLayoutKey(preferences),
      widget.verticalDirection,
      Localizations.localeOf(context),
      Theme.of(context).textTheme,
    );
    if (key == _layoutKey) return;
    _layoutKey = key;
    _pagination.value = null;
    _pendingPage = null;
    final fontSize = scale.scale(preferences.fontSize);
    final pageWidth = size.width / (preferences.usesDoublePage ? 2 : 1);
    final width = math.max(1.0, pageWidth - 2 * preferences.horizontalPadding);
    final height = math.max(
      1.0,
      size.height -
          preferences.topPadding -
          preferences.bottomPadding -
          clockInset,
    );
    _pageIndex =
        _pageIndexes.remove(key) ??
        FlowPageIndex(
          characterCounts: [
            for (final chapter in widget.session.document.chapters)
              chapter.estimatedCharacterCount ?? chapter.text.length,
          ],
          charactersPerPage: math.max(
            1,
            width / fontSize * height / (fontSize * preferences.lineHeight),
          ),
        );
    _pageIndexes[key] = _pageIndex;
    // 保留最近三种排版配置，切换回来可复用实测值。
    if (_pageIndexes.length > 3) _pageIndexes.remove(_pageIndexes.keys.first);
  }

  FlowPagination _bookPagination(FlowPagination chapter) => FlowPagination(
    pageIndex: _pageIndex.firstPage(_currentChapter) + chapter.pageIndex,
    pageCount: _pageIndex.totalPages,
    canGoBack: chapter.canGoBack,
    canGoForward: chapter.canGoForward,
    onPreviousPage: chapter.onPreviousPage,
    onNextPage: chapter.onNextPage,
    onPageSelected: (page) {
      final target = _pageIndex.locate(page);
      if (target.chapter == _currentChapter) {
        chapter.onPageSelected(target.page);
      } else {
        unawaited(
          _goToChapter(target.chapter, fromStart: true, page: target.page),
        );
      }
    },
  );

  void _updatePagination(int index, FlowPagination value, Object? layoutKey) {
    if (!mounted || layoutKey != _layoutKey) return;
    final changed = _pageIndex.update(
      index,
      value.pageCount,
      estimated: value.isEstimated,
    );
    final count = _pageIndex.pageCount(index);
    if (value.isEstimated && value.pageCount != count) {
      // 此排版已有整章实测时，正文带的估算页坐标需投影到同一页码域。
      final local = value;
      value = FlowPagination(
        fixedLayout: local.fixedLayout,
        fixedPartner: local.fixedPartner,
        verticalRightToLeft: local.verticalRightToLeft,
        isEstimated: true,
        pageCount: count,
        pageIndex: (local.pageIndex * count / local.pageCount).floor().clamp(
          0,
          count - 1,
        ),
        progression: local.progression,
        canGoBack: local.canGoBack,
        canGoForward: local.canGoForward,
        scrollBy: local.scrollBy,
        onPreviousPage: local.onPreviousPage,
        onNextPage: local.onNextPage,
        onPageSelected: (page) => local.onPageSelected(
          (page * local.pageCount / count).floor().clamp(
            0,
            local.pageCount - 1,
          ),
        ),
      );
    }
    if (index == _currentChapter) {
      final partner = value.fixedPartner;
      final lastVisible = math.max(index, partner ?? index);
      if (value.progression case final progression?) {
        // 双页进度覆盖已显示的后一页，恢复锚点仍指向用户打开的那一页。
        _bookProgressions[index] = _pageIndex.progression(
          lastVisible,
          progression,
        );
        if (partner != _pagination.value?.fixedPartner &&
            _bookmarkPosition?.chapterIndex == index) {
          _queuePositionPersist(_bookmarkPosition!);
        }
      }
      final pending = _pendingPage;
      if (pending?.chapter == index) {
        _pendingPage = null;
        value.onPageSelected(pending!.page);
        return;
      }
      final range = _bookmarkPosition?.textRange;
      final bookPagination = _bookPagination(value);
      final visiblePages = partner != null
          ? 2
          : value.verticalRightToLeft == null &&
                widget.preferences.doublePage &&
                widget.preferences.mode != TextReadingMode.scroll
          ? math.min(2, value.pageCount - value.pageIndex)
          : 1;
      ref
          .read(readingStatisticsCoordinatorProvider)
          .position(
            widget.publicationId,
            ReadingStatisticsPosition(
              key:
                  'flow:${range?.chapterKey ?? index}:${range?.revision}:${value.pageIndex}',
              pageIndex: partner == null
                  ? bookPagination.pageIndex + visiblePages - 1
                  : _pageIndex.firstPage(lastVisible),
              pageCount: bookPagination.pageCount,
              visiblePages: visiblePages,
            ),
          );
      final previous = _pagination.value;
      final directionChanged =
          previous?.verticalRightToLeft != value.verticalRightToLeft;
      if (directionChanged ||
          previous?.fixedLayout != value.fixedLayout ||
          previous?.fixedPartner != partner ||
          previous?.pageIndex != value.pageIndex ||
          previous?.pageCount != value.pageCount ||
          previous?.canGoBack != value.canGoBack ||
          previous?.canGoForward != value.canGoForward) {
        if (previous != null && previous.pageIndex != value.pageIndex) {
          _media.value = null;
        }
        _pagination.value = value;
        if (!changed &&
            (directionChanged || previous?.fixedLayout != value.fixedLayout)) {
          setState(() {});
        }
      }
    }
    refreshPairedNavigation();
    if (changed) setState(() {});
  }

  // 关闭原版后，本次阅读保留用户主动切回的标准视图。
  bool _originalDismissed = false;
  bool _originalVisible = false;
  final _originalKey = GlobalKey<EpubOriginalPageState>();

  void _followPlayback(TextOffsetLocator target) {
    if (_originalVisible) {
      _originalKey.currentState?.followPlayback(target);
    } else {
      _goToTextLocator(target, showControls: false);
    }
  }

  (FlowChapter, EpubEngine, EpubWritingMode)? _checkedOriginal;

  @override
  void didUpdateWidget(_FlowChapterPager oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.preferences.epubEngine != widget.preferences.epubEngine ||
        oldWidget.session != widget.session) {
      _media.value = null;
      _originalDismissed = false;
      _checkedOriginal = null;
    }
  }

  bool get _canPreviewKf8 {
    final session = widget.session;
    return session is Kf8PreviewSession && session.canPreviewKf8 &&
        supportsOriginalView(session);
  }

  Future<void> _showOriginal() async {
    if (_originalVisible || _versionSuspended) return;
    _media.value = null;
    _originalVisible = true;
    _originalDismissed = true;
    final open = ref.read(openEpubOriginalProvider);
    final chapter = _currentChapter;
    final session = widget.session;
    try {
      final initial = _chapterPositions[chapter];
      final target = await Navigator.of(context).push<TextOffsetLocator>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => Consumer(
            builder: (context, reader, _) => EpubOriginalPage(
              session: session,
              initialChapter: chapter,
              initialPosition: initial,
              open: open,
              key: _originalKey,
              highlights: _withOverlayAnnotation(
                _withSpeechAnnotation(
                  reader.watch(flowConfirmedHighlightsProvider(session)),
                  reader.watch(speechPlaybackProvider).asData?.value,
                ),
                reader.watch(mediaOverlayPlaybackProvider).asData?.value,
              ),
              onSpeech: (current) => showSpeechPlayer(
                context,
                start: current == null
                    ? null
                    : SpeechQueueItem(
                        publicationId: session.document.publicationId,
                        title: widget.title,
                        locator: current,
                      ),
              ),
              onOverlay: session is FlowMediaOverlayReadingSession &&
                      (session as FlowMediaOverlayReadingSession).hasMediaOverlay
                  ? () => showMediaOverlayPlayer(
                      context,
                      publicationId: session.document.publicationId,
                      title: widget.title,
                    )
                  : null,
              onAnnotate: (locator, quote, withNote) async {
                if (!mounted || !identical(session, widget.session)) return;
                await _createAnnotation(
                  locator,
                  quote,
                  withNote,
                  originalContext: context,
                );
              },
              search: _search,
              onContents: (current, select) => _showTableOfContents(
                context,
                _tableOfContents,
                select,
                currentChapter: current,
                chapterCount: session.document.chapters.length,
              ),
              onEdit: (highlight) async {
                if (!mounted || _versionSuspended ||
                    !identical(session, widget.session) ||
                    !reader.read(flowConfirmedHighlightsProvider(session)).contains(highlight)) {
                  return;
                }
                final saved = await editReadingAnnotation(
                  context,
                  highlight.annotation,
                  reader.read(readingAnnotationRepositoryProvider),
                );
                if (saved == true && mounted) {
                  ref.invalidate(readingAnnotationsProvider(session.document.publicationId));
                }
              },
              onAnnotations: (select) => showReaderAnnotations(
                context,
                publicationId: session.document.publicationId,
                onSelected: select,
                resolver: reader.read(flowAnnotationResolverProvider(session)),
              ),
            ),
          ),
        ),
      );
      if (mounted &&
          !_versionSuspended &&
          target != null &&
          identical(session, widget.session)) {
        // 从菜单进入原版时工具栏仍然展开，接续时收起以免遮住目标首行。
        if (_controlsVisible) setState(() => _controlsVisible = false);
        if (target.textRange != null) {
          _goToTextLocator(target, showControls: false);
          _savePosition(target);
        } else {
          await _goToChapter(target.chapterIndex, fromStart: true);
        }
      }
    } finally {
      _originalVisible = false;
    }
  }

  FlowChapter? get _originalCandidate {
    if (_versionSuspended || !_hasRestoredPosition) return null;
    final loaded = _loadedChapters[_currentChapter];
    if (loaded != null) return loaded;
    // 分窗阅读不加载整章。索引能确认空间布局依赖，不能凭混排标记推断行内图片缺失。
    final session = widget.session;
    if (_currentChapter >= session.document.chapters.length) return null;
    final header = session.document.chapters[_currentChapter];
    if ((header.requiresSpatialLayout ||
            widget.preferences.epubEngine == EpubEngine.original) &&
        session is FlowChapterWindowReader &&
        (session as FlowChapterWindowReader).chapterWindows(_currentChapter) !=
            null) {
      return header;
    }
    return null;
  }

  void _considerOriginal(FlowChapter chapter) {
    if (!mounted ||
        _originalVisible ||
        _originalDismissed ||
        !_hasRestoredPosition ||
        chapter.index != _currentChapter ||
        widget.preferences.epubEngine == EpubEngine.standard) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _originalDismissed ||
          _versionSuspended ||
          _currentChapter != chapter.index ||
          !identical(_originalCandidate, chapter) ||
          ModalRoute.of(context)?.isCurrent != true ||
          ReaderPaneScope.maybeOf(context)?.paired == true ||
          (!_canPreviewKf8 &&
              ref.read(epubCfiAvailableProvider(widget.publicationId)).value != true) ||
          !supportsOriginalView(widget.session)) {
        return;
      }
      final key = (
        chapter,
        widget.preferences.epubEngine,
        widget.preferences.epubWritingMode,
      );
      if (_checkedOriginal == key) return;
      _checkedOriginal = key;
      if (preferOriginalChapter(widget.preferences, chapter)) {
        unawaited(_showOriginal());
      }
    });
  }

  final _failedChapters = <int>{};
  Future<FlowChapter> _loadChapter(int index) async {
    try {
      final chapter = await widget.session.loadChapter(index);
      _failedChapters.remove(index);
      if (!identical(_loadedChapters[index], chapter)) {
        _syncChapterLengths.remove(index);
      }
      _loadedChapters.remove(index);
      _loadedChapters[index] = chapter;
      _considerOriginal(chapter);
      // 当前正文由展示层固定；远处访问过的章节可重新读取，不能在翻遍全书后常驻全部树。
      while (_loadedChapters.length > 3) {
        final retired = _loadedChapters.keys.firstWhere(
          (chapterIndex) => chapterIndex != _currentChapter,
        );
        _loadedChapters.remove(retired);
      }
      return chapter;
    } catch (_) {
      _failedChapters.add(index);
      rethrow;
    }
  }

  void Function(Future<bool>)? _trackExit;
  @override
  void initState() {
    super.initState();
    _trackExit = ReaderProgressGate.writer(context);
    WidgetsBinding.instance.addObserver(this);
    _progressRepository = scopeReadingProgress(
      ref.read(readingProgressRepositoryProvider),
      widget.publicationId,
      () async => widget.session is FlowAnnotationEvidenceReadingSession
          ? (widget.session as FlowAnnotationEvidenceReadingSession)
                .annotationSourceIdentity
          : null,
    );
    _releaseVersionReader = ref
        .read(publicationVersionSessionsProvider)
        .register(widget.publicationId, () async {
          if (!mounted || _versionSuspended) return;
          await _flushPosition();
          if (_pendingPosition != null) {
            throw StateError('Unable to save reading position');
          }
          if (mounted) setState(() => _versionSuspended = true);
        });
    _search = ReaderSearchController(
      source: FlowBookSearchSource(widget.session),
      search: ref.read(bookTextSearchProvider),
    );
    _pageIndexes = _sessionPageIndexes[widget.session] ??=
        <Object, FlowPageIndex>{};
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(_flushPosition());
    }
  }

  @override
  Future<ui.AppExitResponse> didRequestAppExit() async {
    await _flushPosition();
    return ui.AppExitResponse.exit;
  }

  Future<void> _flushPosition() {
    _pendingProgressWrite?.cancel();
    final position = _pendingPosition;
    _pendingPosition = null;
    return position == null ? _progressWrites : _persistPosition(position);
  }

  @override
  void dispose() {
    _media.dispose();
    _releaseVersionReader?.call();
    WidgetsBinding.instance.removeObserver(this);
    _search.dispose();
    final saved = _flushPosition();
    _trackExit?.call(
      saved.then((_) => _pendingPosition == null && !_versionSuspended),
    );
    _pagination.dispose();
    super.dispose();
  }

  List<FlowTableOfContentsEntry> get _tableOfContents =>
      widget.session.document.tableOfContents.isNotEmpty
      ? widget.session.document.tableOfContents
      : [
          for (final chapter in widget.session.document.chapters)
            FlowTableOfContentsEntry(
              title: chapter.title,
              chapterIndex: chapter.index,
            ),
        ];

  @override
  Widget build(BuildContext context) {
    if (_versionSuspended) {
      return Center(
        child: Text(AppLocalizations.of(context).versionReaderSuspended),
      );
    }
    _configurePageIndex(context);
    final progress = ref.watch(readingProgressProvider(widget.publicationId));
    // 刷新期间可能携带上一次的值，等待本轮读取完成后再锁定恢复位置。
    if (!progress.isLoading) {
      progress.whenData(_restorePosition);
    }
    final l10n = AppLocalizations.of(context);
    final confirmedHighlights = ref.watch(
      flowConfirmedHighlightsProvider(widget.session),
    );
    final speech = ref.watch(speechPlaybackProvider).asData?.value;
    ref.listen(speechPlaybackProvider, (previous, next) {
      final value = next.asData?.value;
      final old = previous?.asData?.value.current?.locator.textRange;
      final current = value?.current;
      final range = current?.locator.textRange;
      if (value?.status == SpeechPlaybackStatus.playing &&
          current?.publicationId == widget.publicationId &&
          range != null &&
          (previous?.asData?.value.status != SpeechPlaybackStatus.playing ||
              old?.chapterKey != range.chapterKey ||
              old?.start != range.start ||
              old?.revision != range.revision) &&
          ref.read(speechControllerProvider).follow &&
          ReaderPaneScope.isActive(context)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !ReaderPaneScope.isActive(context)) return;
          final controller = ref.read(speechControllerProvider);
          if (controller.follow &&
              controller.state.status == SpeechPlaybackStatus.playing &&
              identical(controller.state.current?.locator, current!.locator)) {
            _followPlayback(current.locator);
          }
        });
      }
    });
    final overlay = ref.watch(mediaOverlayPlaybackProvider).asData?.value;
    ref.listen(mediaOverlayPlaybackProvider, (previous, next) {
      final value = next.asData?.value;
      final cue = value?.cue;
      final old = previous?.asData?.value.cue?.locator.textRange;
      final range = cue?.locator.textRange;
      if (value?.status == AudioPlaybackStatus.playing &&
          value?.publicationId == widget.publicationId &&
          value?.follow == true &&
          range != null &&
          ReaderPaneScope.isActive(context) &&
          (previous?.asData?.value.status != AudioPlaybackStatus.playing ||
              previous?.asData?.value.follow != true ||
              old?.chapterKey != range.chapterKey ||
              old?.start != range.start ||
              old?.revision != range.revision)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !ReaderPaneScope.isActive(context)) return;
          final active = ref.read(mediaOverlayControllerProvider).state;
          if (active.follow &&
              active.status == AudioPlaybackStatus.playing &&
              identical(active.cue?.locator, cue!.locator)) {
            _followPlayback(cue.locator);
          }
        });
      }
    });
    final visibleAnnotations = _withOverlayAnnotation(
      _withSpeechAnnotation(confirmedHighlights, speech),
      overlay,
    );
    final chapterCount = widget.session.document.chapters.length;
    final isEpubChapter =
        chapterCount > 0 &&
        widget.session.document.chapters[_currentChapter].sourceKey?.startsWith(
              'epub:',
            ) ==
            true;
    final canOpenOriginal =
        (_controlsVisible || widget.preferences.epubEngine != EpubEngine.standard) &&
        (_canPreviewKf8 ||
            (isEpubChapter &&
                ref.watch(epubCfiAvailableProvider(widget.publicationId)).value == true &&
                supportsOriginalView(widget.session)));
    if (canOpenOriginal && ModalRoute.isCurrentOf(context) == true) {
      final current = _originalCandidate;
      if (current != null) _considerOriginal(current);
    }
    final chapterLabel = l10n.chapterProgress(
      _currentChapter + 1,
      chapterCount,
    );
    return ReaderAssistance(
      canNavigate: _loadedChapters.containsKey(_currentChapter),
      publicationId: widget.publicationId,
      controlsVisible: _controlsVisible || chapterCount == 0,
      playbackCompactAvailable: widget.preferences.horizontalPadding >= 116,
      playbackBackground: _backgroundColor(widget.preferences.appearance),
      layoutIdentity: _layoutKey,
      rightToLeft: _rightToLeft,
      onPrevious: () {
        final p = _pagination.value;
        if (p?.canGoBack == true) p!.onPreviousPage();
      },
      onNext: () {
        final p = _pagination.value;
        if (p?.canGoForward == true) p!.onNextPage();
      },
      scrollBy: widget.preferences.mode == TextReadingMode.scroll
          ? (distance) {
              if (_failedChapters.contains(_currentChapter)) {
                throw StateError('Chapter unavailable');
              }
              return _pagination.value?.scrollBy?.call(distance) ??
                  ReaderScrollResult.waiting;
            }
          : null,
      child: _FlowReaderFrame(
        publicationId: widget.publicationId,
        title: widget.title,
        controlsVisible: _controlsVisible || chapterCount == 0,
        appearance: widget.preferences.appearance,
        onShowSettings: widget.onShowSettings,
        readingActions: [
          if (_pagination.value?.fixedLayout == true) ...[
            ReaderToolbarAction(
              label: _fixedFitWidth ? l10n.pdfFitPage : l10n.pdfFitWidth,
              icon: _fixedFitWidth
                  ? Icons.fit_screen
                  : Icons.fit_screen_outlined,
              onPressed: () => setState(() => _fixedFitWidth = !_fixedFitWidth),
            ),
            ReaderToolbarAction(
              label: l10n.resetZoom,
              icon: Icons.center_focus_strong,
              onPressed: () => setState(() => _fixedReset++),
            ),
          ],
          if (canOpenOriginal)
            ReaderToolbarAction(
              label: l10n.epubOriginal,
              icon: Icons.auto_stories_outlined,
              onPressed: _showOriginal,
            ),
          if (ref.watch(epubCfiAvailableProvider(widget.publicationId)).value ==
              true)
            ReaderToolbarAction(
              label: l10n.epubCfiTitle,
              icon: Icons.link,
              onPressed: _showCfiLocation,
            ),
          if (widget.session case FlowCompatibilityReadingSession(
            compatibilityReason: final reason?,
          ))
            ReaderToolbarAction(
              label: l10n.readerCompatibilityLayout,
              icon: Icons.info_outline,
              onPressed: () => showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  constraints: const BoxConstraints(maxWidth: 560),
                  title: Text(l10n.readerCompatibilityLayout),
                  content: Text(switch (reason) {
                    FlowCompatibilityReason.conversionUnavailable =>
                      l10n.readerCompatibilityConversion,
                    FlowCompatibilityReason.changedDocument ||
                    FlowCompatibilityReason.changedAnchors =>
                      l10n.readerCompatibilityContent,
                    FlowCompatibilityReason.unsupportedRecords ||
                    FlowCompatibilityReason.recordsUnavailable =>
                      l10n.readerCompatibilityRecords,
                    FlowCompatibilityReason.mediaOverlayMismatch =>
                      l10n.readerCompatibilityAudio,
                  }),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(l10n.close),
                    ),
                  ],
                ),
              ),
            ),
          if (widget.session is FlowMediaOverlayReadingSession &&
              (widget.session as FlowMediaOverlayReadingSession)
                  .hasMediaOverlay)
            ReaderToolbarAction(
              label: l10n.mediaOverlayTitle,
              icon: Icons.spatial_audio_off,
              onPressed: () => showMediaOverlayPlayer(
                context,
                publicationId: widget.publicationId,
                title: widget.title,
              ),
            ),
          ReaderToolbarAction(
            label: l10n.speechTitle,
            icon: Icons.record_voice_over,
            onPressed: () => showSpeechPlayer(
              context,
              start: SpeechQueueItem(
                publicationId: widget.publicationId,
                title: widget.title,
                locator:
                    _bookmarkPosition ??
                    _chapterPositions[_currentChapter] ??
                    TextOffsetLocator(chapterIndex: _currentChapter, offset: 0),
              ),
            ),
          ),
          ReaderToolbarAction(
            label: l10n.annotations,
            icon: Icons.edit_note,
            onPressed: () => showReaderAnnotations(
              context,
              publicationId: widget.publicationId,
              onSelected: _goToTextLocator,
              resolver: ref.read(
                flowAnnotationResolverProvider(widget.session),
              ),
            ),
          ),
          if (_linkHistory.isNotEmpty)
            ReaderToolbarAction(
              label: l10n.returnToReference,
              icon: Icons.arrow_back,
              onPressed: () => _goToTextLocator(_linkHistory.removeLast()),
            ),
          ReaderToolbarAction(
            label: l10n.bookmarks,
            icon: Icons.bookmarks_outlined,
            onPressed: () => showReaderBookmarks(
              context,
              publicationId: widget.publicationId,
              currentLocator: () => _bookmarkPosition,
              defaultName: () => chapterLabel,
              onSelected: _goToTextLocator,
            ),
          ),
          if (chapterCount > 0) ...[
            ReaderToolbarAction(
              label: l10n.searchInBook,
              icon: Icons.search,
              onPressed: () => showReaderSearch(
                context,
                controller: _search,
                onSelected: _goToSearchHit,
              ),
            ),
            ReaderToolbarAction(
              label: l10n.tableOfContents,
              icon: Icons.toc,
              onPressed: () => _showTableOfContents(
                context,
                _tableOfContents,
                (entry) {
                  if (entry.anchor?.isNotEmpty == true) {
                    _followLink(
                      FlowLinkTarget(
                        chapterIndex: entry.chapterIndex,
                        anchor: entry.anchor,
                      ),
                    );
                  } else {
                    _goToChapter(entry.chapterIndex);
                  }
                },
                currentChapter: _currentChapter,
                chapterCount: chapterCount,
              ),
            ),
          ],
        ],
        progress: chapterCount > 0
            ? ValueListenableBuilder<FlowPagination?>(
                valueListenable: _pagination,
                builder: (context, pagination, _) {
                  final book = pagination == null
                      ? null
                      : _bookPagination(pagination);
                  final pageLabel = book == null
                      ? ''
                      : l10n.pageProgress(book.pageIndex + 1, book.pageCount);
                  return Text(
                    !widget.desktop ||
                            book == null ||
                            widget.preferences.mode == TextReadingMode.scroll
                        ? chapterLabel
                        : '$chapterLabel · $pageLabel',
                    key: const Key('text-reader-position'),
                    style: Theme.of(context).textTheme.bodySmall,
                  );
                },
              )
            : null,
        child: !_hasRestoredPosition && progress.isLoading
            ? const Center(child: CircularProgressIndicator())
            : _FixedViewSettings(
                fitWidth: _fixedFitWidth,
                reset: _fixedReset,
                child: _buildReader(context, chapterCount, visibleAnnotations),
              ),
      ),
    );
  }

  List<ReadingHighlight> _withSpeechAnnotation(
    List<ReadingHighlight> annotations,
    SpeechPlayback? speech,
  ) {
    final current = speech?.current;
    final range = current?.locator.textRange;
    if (current?.publicationId != widget.publicationId ||
        speech?.status != SpeechPlaybackStatus.playing ||
        range == null ||
        range.start == range.end) {
      return annotations;
    }
    // 相同段落复用列表，避免普通重建使已准备的翻页快照失效。
    if (!identical(_speechBaseAnnotations, annotations) ||
        !identical(_speechLocator, current!.locator)) {
      _speechBaseAnnotations = annotations;
      _speechLocator = current!.locator;
      _speechAnnotations = [
        ...annotations,
        TransientReadingHighlight(
          locator: current.locator,
          color: AnnotationColor.blue,
        ),
      ];
    }
    return _speechAnnotations;
  }

  List<ReadingHighlight> _withOverlayAnnotation(
    List<ReadingHighlight> annotations,
    MediaOverlayPlayback? playback,
  ) {
    final locator = playback?.cue?.locator;
    final range = locator?.textRange;
    if (playback?.publicationId != widget.publicationId ||
        playback?.status != AudioPlaybackStatus.playing ||
        range == null ||
        range.start == range.end) {
      return annotations;
    }
    if (!identical(_overlayBaseAnnotations, annotations) ||
        !identical(_overlayLocator, locator)) {
      _overlayBaseAnnotations = annotations;
      _overlayLocator = locator;
      _overlayAnnotations = [
        ...annotations,
        TransientReadingHighlight(
          locator: locator!,
          color: AnnotationColor.blue,
        ),
      ];
    }
    return _overlayAnnotations;
  }

  Widget _buildReader(
    BuildContext context,
    int chapterCount,
    List<ReadingHighlight> annotations,
  ) {
    if (chapterCount == 0) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.article_outlined, size: 52),
              const SizedBox(height: 16),
              Text(AppLocalizations.of(context).readerEmptyTitle),
              const SizedBox(height: 8),
              Text(
                AppLocalizations.of(context).readerEmptyDescription,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }
    final activeChapter = _selectionAnchorChapter ?? _currentChapter;
    final layoutKey = _layoutKey;
    final positionRequest = _positionRequest;
    return Stack(
      children: [
        Positioned.fill(
          key: const Key('text-reader-content'),
          child: ReaderTapRegion(
            key: const Key('text-reader-stage-gesture'),
            rightToLeft: _rightToLeft,
            onTap: () => setState(() => _controlsVisible = !_controlsVisible),
            onPrevious: () {
              final pagination = _pagination.value;
              if (pagination?.canGoBack == true) pagination!.onPreviousPage();
            },
            onNext: () {
              final pagination = _pagination.value;
              if (pagination?.canGoForward == true) pagination!.onNextPage();
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 相邻章仅保留入口，跨章翻页请求快照时才读取和排版。
                for (final index in [
                  if (_selectionAnchorChapter == null &&
                      widget.preferences.mode != TextReadingMode.scroll &&
                      activeChapter > 0)
                    activeChapter - 1,
                  if (_selectionAnchorChapter == null &&
                      widget.preferences.mode != TextReadingMode.scroll &&
                      activeChapter + 1 < chapterCount)
                    activeChapter + 1,
                  activeChapter,
                ])
                  IgnorePointer(
                    key: ValueKey(
                      widget.session.document.chapters[index].index,
                    ),
                    ignoring: index != activeChapter,
                    child: ExcludeFocus(
                      excluding: index != activeChapter,
                      child: ExcludeSemantics(
                        excluding: index != activeChapter,
                        child: chapterCount > 1
                            ? FlowBookSelectionView(
                                verticalDirection: widget.verticalDirection,
                                onPreviewLayout: _previewLayout,
                                session: widget.session,
                                loadChapter: _loadChapter,
                                annotations: annotations,
                                onAnnotate: _createAnnotation,
                                onSelectionChanged: (selected) {
                                  if (index != activeChapter) return;
                                  final anchor = selected ? index : null;
                                  if (_selectionAnchorChapter == anchor) return;
                                  _selectionAnchorChapter = anchor;
                                  WidgetsBinding.instance.addPostFrameCallback((
                                    _,
                                  ) {
                                    if (mounted) setState(() {});
                                  });
                                },
                                initialPosition:
                                    _chapterPositions[index] ??
                                    TextOffsetLocator(
                                      chapterIndex: index,
                                      offset: 0,
                                    ),
                                positionRequest: positionRequest,
                                preferences: widget.preferences,
                                renderer:
                                    ref
                                        .watch(readerDisplayPreferencesProvider)
                                        .value
                                        ?.pageCurlRenderer ??
                                    PageCurlRenderer.mesh,
                                previewOnly: index != activeChapter,
                                snapshotController: _chapterSnapshots
                                    .putIfAbsent(
                                      index,
                                      FlowPageSnapshotController.new,
                                    ),
                                captureChapterPage: (direction) =>
                                    _chapterSnapshots
                                        .putIfAbsent(
                                          index + direction,
                                          FlowPageSnapshotController.new,
                                        )
                                        .captureBoundary(
                                          fromEnd: direction < 0,
                                        ),
                                onPositionChanged: (position) {
                                  if (positionRequest != _positionRequest ||
                                      index !=
                                          (_selectionAnchorChapter ??
                                              _currentChapter)) {
                                    return;
                                  }
                                  if (position.chapterIndex !=
                                      _currentChapter) {
                                    if (_selectionAnchorChapter != index) {
                                      return;
                                    }
                                    setState(
                                      () => _currentChapter =
                                          position.chapterIndex,
                                    );
                                  }
                                  _savePosition(position);
                                },
                                onChapterSelected: _goToChapter,
                                onChapterBoundary: (chapter, fromEnd) =>
                                    _goToChapter(
                                      chapter,
                                      fromEnd: fromEnd,
                                      fromStart: !fromEnd,
                                    ),
                                onLinkSelected: _followLink,
                                onPaginationChanged: (value) {
                                  if (positionRequest == _positionRequest) {
                                    _updatePagination(
                                      index == _selectionAnchorChapter
                                          ? _currentChapter
                                          : index,
                                      value,
                                      layoutKey,
                                    );
                                  }
                                },
                              )
                            : _DeferredFlowChapterView(
                                verticalDirection: widget.verticalDirection,
                                onPreviewLayout: _previewLayout,
                                annotations: annotations,
                                onAnnotate: _createAnnotation,
                                positionRequest: positionRequest,
                                renderer:
                                    ref
                                        .watch(readerDisplayPreferencesProvider)
                                        .value
                                        ?.pageCurlRenderer ??
                                    PageCurlRenderer.mesh,
                                previewOnly: index != _currentChapter,
                                snapshotController: _chapterSnapshots
                                    .putIfAbsent(
                                      index,
                                      FlowPageSnapshotController.new,
                                    ),
                                captureChapterPage: (direction) =>
                                    _chapterSnapshots
                                        .putIfAbsent(
                                          index + direction,
                                          FlowPageSnapshotController.new,
                                        )
                                        .captureBoundary(
                                          fromEnd: direction < 0,
                                        ),
                                windowReader:
                                    widget.session is FlowChapterWindowReader
                                    ? widget.session as FlowChapterWindowReader
                                    : null,
                                loadChapter: () {
                                  final session = widget.session;
                                  final windows =
                                      session is FlowChapterWindowReader
                                      ? (session as FlowChapterWindowReader)
                                            .chapterWindows(index)
                                      : null;
                                  return windows == null
                                      ? _loadChapter(index)
                                      : session.loadChapter(index);
                                },
                                initialChapter: _loadedChapters[index],
                                loadAdjacentChapter: (direction) =>
                                    _loadChapter(index + direction),
                                initialPosition:
                                    _chapterPositions[index] ??
                                    TextOffsetLocator(
                                      chapterIndex: index,
                                      offset: 0,
                                    ),
                                onPreviousChapter: index > 0
                                    ? () =>
                                          _goToChapter(index - 1, fromEnd: true)
                                    : null,
                                onNextChapter: index < chapterCount - 1
                                    ? () => _goToChapter(
                                        index + 1,
                                        fromStart: true,
                                      )
                                    : null,
                                // 跳转后旧帧的测量回调不得覆盖新请求的正文锚点。
                                onPositionChanged: (position) {
                                  if (positionRequest == _positionRequest) {
                                    _savePosition(position);
                                  }
                                },
                                onChapterSelected: _goToChapter,
                                onLinkSelected: _followLink,
                                onPaginationChanged: (value) {
                                  if (positionRequest == _positionRequest) {
                                    _updatePagination(index, value, layoutKey);
                                  }
                                },
                                preferences: widget.preferences,
                              ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        ValueListenableBuilder<FlowPagination?>(
          valueListenable: _pagination,
          builder: (context, pagination, _) => ReaderEndNotice(
            // 固定页不能滚动避让常驻提示，收起工具栏时保留整页内容。
            visible:
                pagination != null &&
                !pagination.canGoForward &&
                (!pagination.fixedLayout || _controlsVisible),
          ),
        ),
        // 页码通知只重建控制区，不重建或重新布局整章正文。
        Align(
          alignment: Alignment.bottomCenter,
          child: ReaderControlsVisibility(
            visible: _controlsVisible,
            visibilityKey: const Key('text-reader-progress-visibility'),
            child: ValueListenableBuilder<FlowPagination?>(
              valueListenable: _pagination,
              builder: (context, pagination, _) => _FlowReaderControls(
                key: widget.desktop
                    ? const Key('text-reader-desktop-controls')
                    : const Key('text-reader-compact-controls'),
                pagination: widget.preferences.mode != TextReadingMode.scroll
                    ? (pagination == null ? null : _bookPagination(pagination))
                    : null,
                rightToLeft: _rightToLeft,
                paged: widget.preferences.mode != TextReadingMode.scroll,
                currentChapter: _currentChapter,
                chapterCount: chapterCount,
                onChapterSelected: _goToChapter,
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _restorePosition(ReadingProgress? progress) {
    if (_hasRestoredPosition) {
      return;
    }
    _hasRestoredPosition = true;
    final locator = progress?.locator;
    if (locator is! TextOffsetLocator) {
      return;
    }
    final lastChapter = widget.session.document.chapters.length - 1;
    if (lastChapter < 0) return;
    final stableIndex = widget.session.document.chapters.indexWhere(
      (chapter) =>
          chapter.sourceKey != null &&
          chapter.sourceKey ==
              (locator.textRange?.chapterKey ?? locator.chapterId),
    );
    final chapterIndex = stableIndex >= 0
        ? stableIndex
        : locator.chapterIndex.clamp(0, lastChapter).toInt();
    _chapterPositions[chapterIndex] = TextOffsetLocator(
      chapterIndex: chapterIndex,
      offset: locator.offset,
      paragraphIndex: locator.paragraphIndex,
      characterOffset: locator.characterOffset,
      chapterId: locator.chapterId,
      textRange: locator.textRange,
    );
    _currentChapter = chapterIndex;
  }

  void _savePosition(TextOffsetLocator position) {
    // 背景章准备首／末页是临时预览，取消后不得改变该章的恢复锚点。
    if (position.chapterIndex != _currentChapter) return;
    _bookmarkPosition = position;
    _chapterPositions[position.chapterIndex] = position;
    _queuePositionPersist(position);
  }

  Future<void> _goToChapter(
    int chapterIndex, {
    bool fromEnd = false,
    bool fromStart = false,
    int? page,
  }) async {
    _pendingPage = page == null ? null : (chapter: chapterIndex, page: page);
    if (chapterIndex == _currentChapter && _selectionAnchorChapter == null) {
      return;
    }
    if (fromEnd || fromStart) {
      _chapterPositions[chapterIndex] = TextOffsetLocator(
        chapterIndex: chapterIndex,
        offset: fromEnd ? 1 << 31 : 0,
      );
    }
    ref
        .read(readingStatisticsCoordinatorProvider)
        .unavailable(widget.publicationId);
    _linkRequest++;
    _bookmarkPosition = null;
    setState(() {
      if (_selectionAnchorChapter != null) _positionRequest++;
      _selectionAnchorChapter = null;
      _currentChapter = chapterIndex;
      _pagination.value = null;
    });
  }

  Future<void> _createAnnotation(
    ReadingLocator locator,
    String quote,
    bool withNote, {
    BuildContext? originalContext,
  }) async {
    if (_versionSuspended) return;
    final session = widget.session;
    bool sameSession() =>
        !_versionSuspended &&
        identical(widget.session, session) &&
        (originalContext == null || originalContext.mounted);
    ({String quote, String anchorProof})? captured;
    try {
      captured = await ref
          .read(flowAnnotationResolverProvider(session))
          .capture(
            publicationId: widget.publicationId,
            locator: locator,
            isCancelled: () => !mounted || !sameSession(),
          );
    } on AnnotationResolutionCancelled {
      return;
    } on Exception {
      // 来源暂不可用时保留新笔记为待确认，不伪造证明。
    } on StateError {
      // 已关闭的外部句柄不能提供证据。
    }
    if (!mounted || !sameSession()) return;
    if (captured == null
        ? originalContext != null
        : FlowTextIndex.normalize(captured.quote) !=
              FlowTextIndex.normalize(quote)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).selectionPositionUnavailable,
          ),
        ),
      );
      return;
    }
    if (await offerAnnotationMigration(
      context,
      ref,
      publicationId: widget.publicationId,
      target: locator,
      resolver: ref.read(flowAnnotationResolverProvider(session)),
      isCurrent: () => mounted && sameSession(),
    )) {
      return;
    }
    if (!mounted || !sameSession()) return;
    final now = DateTime.now();
    final annotation = ReadingAnnotation(
      id: const Uuid().v4(),
      publicationId: widget.publicationId,
      locator: locator,
      quote: captured?.quote ?? quote,
      anchorProof: captured?.anchorProof,
      color: AnnotationColor.yellow,
      note: '',
      createdAt: now,
      updatedAt: now,
    );
    final repository = ref.read(readingAnnotationRepositoryProvider);
    if (withNote) {
      final saved = await editReadingAnnotation(
        context,
        annotation,
        repository,
      );
      if (saved == true && mounted) {
        ref.invalidate(readingAnnotationsProvider(widget.publicationId));
      }
      return;
    }
    Future<void> save() async {
      if (!mounted || !sameSession()) return;
      try {
        await repository.save(annotation);
        if (mounted) {
          ref.invalidate(readingAnnotationsProvider(widget.publicationId));
        }
      } catch (_) {
        if (!mounted || !sameSession()) return;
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

  Future<void> _followLink(FlowLinkTarget target) async {
    final origin = _bookmarkPosition;
    final request = ++_linkRequest;
    try {
      final content = await resolveFlowLink(widget.session, target);
      if (!mounted || request != _linkRequest) return;
      if (content == null) {
        _showLinkUnavailable();
        return;
      }
      final note = content.footnote;
      if (note != null) {
        await showDialog<void>(
          context: context,
          builder: (context) => FlowFootnoteDialog(
            footnote: note,
            onLinkSelected: _followLink,
            onShowInText: () => _navigateLink(content.locator, origin),
          ),
        );
      } else {
        _navigateLink(content.locator, origin);
      }
    } catch (_) {
      if (mounted && request == _linkRequest) _showLinkUnavailable();
    }
  }

  void _showLinkUnavailable() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).readingLinkUnavailable),
      ),
    );
  }

  void _navigateLink(TextOffsetLocator target, TextOffsetLocator? origin) {
    if (!mounted) return;
    if (origin != null) _linkHistory.add(origin);
    _goToTextLocator(target);
  }

  void _goToSearchHit(BookSearchHit hit) => _goToTextLocator(hit.locator);

  Future<void> _previewLayout(EpubLayoutPreview layout) async {
    final session = widget.session;
    final chapter = layout.chapter;
    final request = _positionRequest;
    if (chapter.index != _currentChapter ||
        _versionSuspended ||
        ModalRoute.isCurrentOf(context) == false) {
      return;
    }
    final target = await layout.show(context, session);
    if (!mounted ||
        target == null ||
        _versionSuspended ||
        !identical(widget.session, session) ||
        request != _positionRequest ||
        chapter.index != _currentChapter) {
      return;
    }
    final current = _loadedChapters[_currentChapter];
    if (!layout.canNavigate(current, target)) return;
    _goToTextLocator(target);
  }

  Future<void> _showCfiLocation() async {
    final session = widget.session;
    final repository = ref.read(publicationRepositoryProvider);
    final factory = ref.read(epubCfiMappingFactoryProvider);
    final locator = await showDialog<ReadingLocator>(
      context: context,
      builder: (context) => EpubCfiDialog(
        open: () async {
          final publication = await repository.findById(widget.publicationId);
          if (publication == null) throw StateError('Publication unavailable');
          return factory(
            publication,
            session,
            isCancelled: () => !mounted || !identical(widget.session, session),
          );
        },
      ),
    );
    if (!mounted || !identical(widget.session, session) || locator == null) {
      return;
    }
    _goToTextLocator(locator);
  }

  void _goToTextLocator(ReadingLocator position, {bool showControls = true}) {
    _linkRequest++;
    final candidate = position is TextMultiChapterLocator
        ? position.ranges.first
        : position;
    if (candidate is! TextOffsetLocator) return;
    final chapters = widget.session.document.chapters;
    final matched = chapters.indexWhere(
      (chapter) =>
          chapter.sourceKey != null &&
          chapter.sourceKey ==
              (candidate.textRange?.chapterKey ?? candidate.chapterId),
    );
    final index = matched >= 0 ? matched : candidate.chapterIndex;
    if (index >= chapters.length) return;
    final locator = TextOffsetLocator(
      chapterIndex: index,
      offset: candidate.offset,
      paragraphIndex: candidate.paragraphIndex,
      characterOffset: candidate.characterOffset,
      chapterId: candidate.chapterId,
      textRange: candidate.textRange,
    );
    _pendingPage = null;
    _positionRequest++;
    _bookmarkPosition = null;
    setState(() {
      _selectionAnchorChapter = null;
      _chapterPositions[index] = locator;
      _currentChapter = index;
      _pagination.value = null;
      if (showControls) _controlsVisible = true;
    });
  }

  @override
  bool get pairedNavigationReady => _hasRestoredPosition && _layoutKey != null;

  @override
  Future<void> goToPairedPosition(
    double progression,
    bool Function() isCurrent,
  ) async {
    final target = _pageIndex.locateProgression(progression);
    final session = widget.session;
    final windows = session is FlowChapterWindowReader
        ? (session as FlowChapterWindowReader).chapterWindows(target.chapter)
        : null;
    final chapter = windows == null ? await _loadChapter(target.chapter) : null;
    if (!isCurrent()) return;
    final index = chapter == null ? null : FlowTextIndex(chapter);
    final length = windows?.characterCount ?? index!.text.length;
    final offset = (target.progression * length).round().clamp(0, length);
    _goToTextLocator(
      TextOffsetLocator(
        chapterIndex: target.chapter,
        offset: 0,
        chapterId: windows?.chapterKey ?? chapter!.sourceKey,
        textRange: windows == null
            ? index!.range(offset, offset)
            : TextRange(
                chapterKey: windows.chapterKey,
                revision: windows.revision,
                start: offset,
                end: offset,
              ),
      ),
      showControls: false,
    );
  }

  void _queuePositionPersist(TextOffsetLocator position) {
    if (_versionSuspended) return;
    _pendingProgressWrite?.cancel();
    _pendingPosition = position;
    final range = position.textRange;
    final chapter = _loadedChapters[position.chapterIndex];
    final session = widget.session;
    final windows = session is FlowChapterWindowReader
        ? (session as FlowChapterWindowReader).chapterWindows(
            position.chapterIndex,
          )
        : null;
    if (range != null && (chapter != null || windows != null)) {
      final length = _syncChapterLengths.putIfAbsent(
        position.chapterIndex,
        () => windows?.characterCount ?? FlowTextIndex(chapter!).text.length,
      );
      reportPairedPosition(
        _pageIndex.progression(
          position.chapterIndex,
          range.start / math.max(1, length),
        ),
      );
    }
    _pendingProgressWrite = Timer(const Duration(milliseconds: 400), () {
      _pendingPosition = null;
      unawaited(_persistPosition(position));
    });
  }

  Future<void> _persistPosition(TextOffsetLocator position) {
    final bookProgression = _bookProgressions[position.chapterIndex];
    // 未成功排版的章节不覆盖先前已经保存的可恢复位置。
    if (bookProgression == null) {
      _pendingPosition ??= position;
      return _progressWrites;
    }
    final progress = ReadingProgress(
      publicationId: widget.publicationId,
      locator: TextOffsetLocator(
        chapterIndex: position.chapterIndex,
        offset: position.offset,
        paragraphIndex: position.paragraphIndex,
        characterOffset: position.characterOffset,
        textRange: position.textRange,
        chapterId:
            widget.session.document.chapters[position.chapterIndex].sourceKey,
      ),
      updatedAt: DateTime.now(),
      progression: bookProgression,
    );
    _progressWrites = _progressWrites
        .then((_) => _progressRepository.save(progress))
        .catchError((Object error) {
          // 只重试当前最新位置，避免失败的旧写入覆盖后续阅读。
          if (identical(_chapterPositions[position.chapterIndex], position) &&
              position.chapterIndex == _currentChapter) {
            _pendingPosition ??= position;
          }
        });
    return _progressWrites;
  }
}

class _FlowReaderControls extends StatelessWidget {
  const _FlowReaderControls({
    super.key,
    required this.pagination,
    required this.paged,
    required this.rightToLeft,
    required this.currentChapter,
    required this.chapterCount,
    required this.onChapterSelected,
  });

  final FlowPagination? pagination;
  final bool paged;
  final bool rightToLeft;
  final int currentChapter;
  final int chapterCount;
  final ValueChanged<int> onChapterSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pagination = this.pagination;
    if (paged) {
      // 占位与真实控件共用同一布局，避免章节交接时改变正文高度并重排长章。
      return Visibility(
        visible: pagination != null,
        maintainState: true,
        maintainAnimation: true,
        maintainSize: true,
        child: ReaderPageNavigation(
          rightToLeft: rightToLeft,
          currentPage: pagination == null ? 1 : pagination.pageIndex + 1,
          pageCount: pagination?.pageCount ?? 1,
          onPrevious: pagination?.canGoBack == true
              ? pagination!.onPreviousPage
              : null,
          onNext: pagination?.canGoForward == true
              ? pagination!.onNextPage
              : null,
          onPageSelected: (page) => pagination?.onPageSelected(page - 1),
        ),
      );
    }
    return Material(
      color: Theme.of(context).colorScheme.surface,
      elevation: 3,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Row(
                children: [
                  IconButton(
                    tooltip: l10n.previousChapter,
                    onPressed: currentChapter > 0
                        ? () => onChapterSelected(currentChapter - 1)
                        : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Text(
                      l10n.chapterProgress(currentChapter + 1, chapterCount),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.nextChapter,
                    onPressed: currentChapter < chapterCount - 1
                        ? () => onChapterSelected(currentChapter + 1)
                        : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _showTableOfContents(
  BuildContext context,
  List<FlowTableOfContentsEntry> entries,
  ValueChanged<FlowTableOfContentsEntry> onSelected, {
  required int currentChapter,
  required int chapterCount,
}) {
  final selectedIndex = readerContentsIndexForPosition([
    for (final entry in entries) entry.chapterIndex,
  ], currentChapter);
  return showReaderPanel(
    context,
    panel: ReaderPanel.contents,
    desktopKey: const Key('text-reader-desktop-table-of-contents'),
    child: ReaderContentsPanel(
      key: const Key('text-reader-table-of-contents-surface'),
      itemCount: entries.length,
      selectedIndex: selectedIndex,
      currentPosition: AppLocalizations.of(context)
          .chapterProgress(currentChapter + 1, chapterCount),
      itemBuilder: (context, index) {
        final entry = entries[index];
        return ListTile(
          key: Key('text-reader-toc-$index'),
          selected: index == selectedIndex,
          title: Text(entry.title),
          trailing: Tooltip(
            message: AppLocalizations.of(context)
                .chapterProgress(entry.chapterIndex + 1, chapterCount),
            child: Text('${entry.chapterIndex + 1}'),
          ),
          onTap: () {
            Navigator.of(context).pop();
            onSelected(entry);
          },
        );
      },
    ),
  );
}

class _DeferredFlowChapterView extends StatefulWidget {
  const _DeferredFlowChapterView({
    required this.loadChapter,
    this.windowReader,
    this.initialChapter,
    this.previewOnly = false,
    this.snapshotController,
    this.captureChapterPage,
    required this.initialPosition,
    this.positionRequest = 0,
    this.annotations = const [],
    this.onAnnotate,
    this.verticalDirection = FlowReadingDirection.automatic,
    this.onPreviewLayout,
    this.loadAdjacentChapter,
    this.onPreviousChapter,
    this.onNextChapter,
    required this.onPositionChanged,
    required this.onChapterSelected,
    this.onLinkSelected,
    required this.preferences,
    this.renderer = PageCurlRenderer.mesh,
    required this.onPaginationChanged,
  });

  final FlowChapterWindowReader? windowReader;
  final Future<FlowChapter> Function() loadChapter;
  final FlowChapter? initialChapter;
  final bool previewOnly;
  final FlowReadingDirection verticalDirection;
  final ValueChanged<EpubLayoutPreview>? onPreviewLayout;
  final FlowPageSnapshotController? snapshotController;
  final Future<ui.Image?> Function(int direction)? captureChapterPage;
  final TextOffsetLocator initialPosition;
  final int positionRequest;
  final List<ReadingHighlight> annotations;
  final Future<void> Function(
    TextOffsetLocator locator,
    String quote,
    bool withNote,
  )?
  onAnnotate;
  final Future<FlowChapter> Function(int direction)? loadAdjacentChapter;
  final VoidCallback? onPreviousChapter;
  final VoidCallback? onNextChapter;
  final ValueChanged<TextOffsetLocator> onPositionChanged;
  final ValueChanged<int> onChapterSelected;
  final ValueChanged<FlowLinkTarget>? onLinkSelected;
  final TextReadingPreferences preferences;
  final PageCurlRenderer renderer;
  final ValueChanged<FlowPagination> onPaginationChanged;

  @override
  State<_DeferredFlowChapterView> createState() =>
      _DeferredFlowChapterViewState();
}

class _DeferredFlowChapterViewState extends State<_DeferredFlowChapterView> {
  Future<FlowChapter>? _chapter;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (!widget.previewOnly && _windows == null) {
      _chapter = widget.loadChapter();
    }
    widget.snapshotController?.prepare = _prepare;
  }

  @override
  void didUpdateWidget(covariant _DeferredFlowChapterView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.previewOnly && _chapter == null && _windows == null) {
      _chapter = widget.loadChapter();
    }
  }

  FlowChapterWindowIndex? get _windows =>
      widget.windowReader?.chapterWindows(widget.initialPosition.chapterIndex);

  Future<void> _prepare() async {
    if (_windows != null) return;
    if (_chapter == null || _failed) {
      _failed = false;
      final chapter = widget.loadChapter();
      setState(() {
        _chapter = chapter;
      });
    }
    try {
      await _chapter;
    } catch (_) {
      _failed = true;
      rethrow;
    }
  }

  @override
  void dispose() {
    widget.snapshotController?.prepare = null;
    widget.snapshotController?.cancelPending();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _windows != null
      ? FlowWindowChapterView(
          reader: widget.windowReader!,
          windows: _windows!,
          loadChapter: widget.loadChapter,
          loadAdjacentChapter: widget.loadAdjacentChapter,
          initialPosition: widget.initialPosition,
          positionRequest: widget.positionRequest,
          annotations: widget.annotations,
          onAnnotate: widget.onAnnotate,
          onPreviousChapter: widget.onPreviousChapter,
          onNextChapter: widget.onNextChapter,
          onPositionChanged: widget.onPositionChanged,
          onChapterSelected: widget.onChapterSelected,
          onLinkSelected: widget.onLinkSelected,
          preferences: widget.preferences,
          renderer: widget.renderer,
          previewOnly: widget.previewOnly,
          snapshotController: widget.snapshotController,
          onPaginationChanged: widget.onPaginationChanged,
        )
      : _chapter == null
      ? const SizedBox.expand()
      : FutureBuilder<FlowChapter>(
          future: _chapter,
          initialData: widget.initialChapter,
          builder: (context, snapshot) {
            _failed = snapshot.hasError;
            return switch (snapshot) {
              AsyncSnapshot(:final data?) => FlowChapterRenderer(
                verticalDirection: widget.verticalDirection,
                onPreviewLayout: widget.onPreviewLayout,
                renderer: widget.renderer,
                chapter: data,
                previewOnly: widget.previewOnly,
                snapshotController: widget.snapshotController,
                captureChapterPage: widget.captureChapterPage,
                loadAdjacentChapter: widget.loadAdjacentChapter,
                initialPosition: widget.initialPosition,
                positionRequest: widget.positionRequest,
                annotations: widget.annotations,
                onAnnotate: widget.onAnnotate,
                onPreviousChapter: widget.onPreviousChapter,
                onNextChapter: widget.onNextChapter,
                onPositionChanged: widget.onPositionChanged,
                onChapterSelected: widget.onChapterSelected,
                onLinkSelected: widget.onLinkSelected,
                preferences: widget.preferences,
                onPaginationChanged: widget.onPaginationChanged,
              ),
              AsyncSnapshot(:final error?) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    AppLocalizations.of(context)
                        .unableToLoadChapter(error.toString()),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              _ => const Center(child: CircularProgressIndicator()),
            };
          },
        );
}

typedef _FlowLinkRecognizer = TapGestureRecognizer Function(
  FlowLinkTarget target, {
  bool legacy,
});

class FlowChapterRenderer extends StatefulWidget {
  const FlowChapterRenderer({
    super.key,
    required this.chapter,
    this.fixedSession,
    this.windowTextIndex,
    this.contentParts,
    this.selectionCoordinateShift,
    this.prepareWindowBoundary,
    this.onSelectionBoundary,
    this.showChapterTitle = true,
    this.onSelectionChanged,
    this.onSelectAll,
    required this.initialPosition,
    this.positionRequest = 0,
    this.annotations = const [],
    this.onAnnotate,
    this.verticalDirection = FlowReadingDirection.automatic,
    this.onPreviewLayout,
    this.loadAdjacentChapter,
    this.onPreviousChapter,
    this.onNextChapter,
    required this.onPositionChanged,
    required this.onChapterSelected,
    this.onLinkSelected,
    required this.preferences,
    this.onPaginationChanged,
    this.renderer = PageCurlRenderer.mesh,
    this.previewOnly = false,
    this.snapshotController,
    this.captureChapterPage,
  });

  final FlowReadingSession? fixedSession;
  final FlowTextIndex? windowTextIndex;
  final List<FlowChapter>? contentParts;
  final ({int epoch, int delta})? selectionCoordinateShift;
  final Future<FlowPagePreview?> Function(int)? prepareWindowBoundary;
  final Future<bool> Function(FlowSelectionBoundaryRequest)?
  onSelectionBoundary;
  final bool showChapterTitle;
  final ValueChanged<bool>? onSelectionChanged;
  final Future<void> Function()? onSelectAll;
  final FlowChapter chapter;
  final bool previewOnly;
  final FlowReadingDirection verticalDirection;
  final ValueChanged<EpubLayoutPreview>? onPreviewLayout;
  final FlowPageSnapshotController? snapshotController;
  final Future<ui.Image?> Function(int direction)? captureChapterPage;
  final TextOffsetLocator initialPosition;
  final int positionRequest;
  final List<ReadingHighlight> annotations;
  final Future<void> Function(
    TextOffsetLocator locator,
    String quote,
    bool withNote,
  )?
  onAnnotate;
  final Future<FlowChapter> Function(int direction)? loadAdjacentChapter;
  final VoidCallback? onPreviousChapter;
  final VoidCallback? onNextChapter;
  final ValueChanged<TextOffsetLocator> onPositionChanged;
  final ValueChanged<int> onChapterSelected;
  final ValueChanged<FlowLinkTarget>? onLinkSelected;
  final TextReadingPreferences preferences;
  final PageCurlRenderer renderer;
  final ValueChanged<FlowPagination>? onPaginationChanged;

  @override
  State<FlowChapterRenderer> createState() => _FlowChapterRendererState();
}

class _FlowChapterRendererState extends State<FlowChapterRenderer> {
  final _linkRecognizers = <(int, String?, bool, bool), TapGestureRecognizer>{};
  FlowChapter? _indexedChapter;
  EpubLayoutPreview? _layoutPreview;
  bool _previewEnabled = false;
  bool _forceVertical = false;
  VerticalTextPreview? _vertical;
  bool get _verticalFallback =>
      _forceVertical &&
      _vertical == null &&
      widget.chapter.layoutFeatures.isEmpty;
  Future<EpubLayoutPreview?>? _pendingLayout;

  Future<void> _finishLayout(Future<EpubLayoutPreview?> request) async {
    final layout = await request;
    if (!mounted || !identical(request, _pendingLayout)) return;
    setState(() {
      _pendingLayout = null;
      _layoutPreview = layout;
    });
  }

  FlowTextIndex? _textIndex;
  Object? _bodyRevision;
  final _bodies = <bool, Widget>{};

  @override
  void dispose() {
    for (final recognizer in _linkRecognizers.values) {
      recognizer.dispose();
    }
    super.dispose();
  }

  Future<FlowPagePreview?> _prepareAdjacentPreview(int direction) async {
    final chapter = await widget.loadAdjacentChapter!(direction);
    if (!mounted) return null;
    return (onReady) => FlowChapterRenderer(
      chapter: chapter,
      initialPosition: TextOffsetLocator(
        chapterIndex: chapter.index,
        offset: direction > 0 ? 0 : 1 << 31,
      ),
      preferences: widget.preferences,
      previewOnly: true,
      annotations: widget.annotations,
      onPositionChanged: (_) {},
      onChapterSelected: (_) {},
      onPaginationChanged: (_) => onReady(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final pageWidth =
            constraints.maxWidth / (widget.preferences.usesDoublePage ? 2 : 1);
        final horizontalPadding = widget.preferences.horizontalPadding.clamp(
          0.0,
          pageWidth / 4,
        );
        final pageConstraints = BoxConstraints.tightFor(
          width: pageWidth,
          height: constraints.maxHeight,
        );
        final source = widget.chapter.sourceKey ?? '';
        final forceVertical = source.startsWith('epub:')
            ? widget.preferences.epubWritingMode == EpubWritingMode.vertical
            : widget.preferences.plainTextVertical &&
                  _supportsPlainVertical(source);
        if (_forceVertical != forceVertical ||
            _previewEnabled != (widget.onPreviewLayout != null) ||
            !identical(_indexedChapter, widget.chapter) ||
            (widget.windowTextIndex != null &&
                !identical(_textIndex, widget.windowTextIndex))) {
          _previewEnabled = widget.onPreviewLayout != null;
          final layout = _previewEnabled
              ? EpubLayoutPreview.prepare(widget.chapter)
              : VerticalTextPreview.parse(widget.chapter);
          _pendingLayout = null;
          if (layout is Future<EpubLayoutPreview?>) {
            _layoutPreview = null;
            _pendingLayout = layout;
            unawaited(_finishLayout(layout));
          } else {
            _layoutPreview = _previewEnabled ? layout : null;
          }
          _forceVertical = forceVertical;
          _indexedChapter = widget.chapter;
          final index = widget.windowTextIndex ?? FlowTextIndex(widget.chapter);
          _textIndex = index;
          _vertical = null;
          // 仅完整单章才能直接把分列坐标投影到正文带，局部窗口仍走原有视口。
          if (index.start == 0 &&
              index.end == index.chapterLength &&
              index.sourceText == widget.chapter.text) {
            if (layout is VerticalTextPreview) {
              _vertical = layout;
            } else if (forceVertical) {
              _vertical = VerticalTextPreview.fromText(widget.chapter);
            }
          }
        }
        final index = _textIndex!;
        final position = widget.initialPosition;
        final range = position.textRange;
        // 旧像素位置和失效范围交由原视口处理，避免用猜测的首列覆盖历史进度。
        final restorable = range == null
            ? position.paragraphIndex == null &&
                  (position.offset == 0 || position.offset >= 1 << 31)
            : index.validate(range) == TextRangeStatus.resolved;
        if (!widget.previewOnly &&
            restorable &&
            index.start == 0 &&
            index.end == index.chapterLength &&
            index.sourceText == widget.chapter.text &&
            _allowsFixed(widget.chapter, widget.preferences.epubPageLayout)) {
          // 等待异步校验期间不能由可重排视口提前覆盖原文锚点。
          if (_pendingLayout != null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_layoutPreview case final FixedPageLayout layout) {
            return _FlowFixedReader(
              key: ValueKey((
                layout,
                widget.positionRequest,
                _textLayoutKey(widget.preferences),
                constraints.biggest,
                MediaQuery.textScalerOf(context),
              )),
              layout: layout,
              index: index,
              reader: widget,
              onFailure: () {
                if (mounted && identical(_layoutPreview, layout)) {
                  setState(() => _layoutPreview = null);
                }
              },
            );
          }
        }
        if (!widget.previewOnly &&
            _vertical != null &&
            (forceVertical ||
                widget.preferences.epubWritingMode !=
                    EpubWritingMode.horizontal) &&
            restorable) {
          return ColoredBox(
            color: _backgroundColor(widget.preferences.appearance),
            child: _FlowVerticalReader(
              key: ValueKey((_vertical, widget.positionRequest)),
              layout: _vertical!,
              index: index,
              reader: widget,
            ),
          );
        }
        final selectionLayout = (
          widget.preferences.fontSize,
          widget.preferences.lineHeight,
          widget.preferences.horizontalPadding,
          widget.preferences.topPadding,
          widget.preferences.bottomPadding,
          widget.preferences.paragraphSpacing,
          widget.preferences.firstLineIndent,
          widget.preferences.letterSpacing,
          widget.preferences.alignment,
          widget.preferences.direction,
          Theme.of(context).textTheme,
          widget.preferences.appearance,
          MediaQuery.textScalerOf(context),
          MediaQuery.devicePixelRatioOf(context),
        );
        return FlowContentViewport(
          positionRequest: widget.positionRequest,
          annotations: widget.annotations,
          onAnnotate: widget.onAnnotate == null
              ? null
              : (range, withNote) {
                  final quote = _textIndex?.textFor(range);
                  if (quote == null || quote.isEmpty) return;
                  unawaited(
                    widget.onAnnotate!(
                      TextOffsetLocator(
                        chapterIndex: widget.chapter.index,
                        offset: 0,
                        chapterId: _textIndex!.chapterKey,
                        textRange: range,
                      ),
                      quote,
                      withNote,
                    ),
                  );
                },
          renderer: widget.renderer,
          textIndex: _textIndex,
          onSelectionChanged: (selected) {
            widget.onSelectionChanged?.call(selected);
            PlaybackSelectionNotification(selected).dispatch(context);
          },
          onSelectAll: widget.onSelectAll,
          onSelectionBoundary: widget.onSelectionBoundary,
          preserveSelectionWhitespace:
              widget.chapter.blocks.isNotEmpty ||
              !widget.chapter.hasTransitionalHtml,
          leadingNonContentParagraphs:
              (widget.showChapterTitle ? 1 : 0) +
              (widget.chapter.layoutFeatures.isEmpty && !_verticalFallback
                  ? 0
                  : 1) +
              (_layoutPreview == null ? 0 : 1),
          doublePage: widget.preferences.usesDoublePage,
          rightToLeft: widget.preferences.rightToLeft,
          pagePadding: EdgeInsets.fromLTRB(
            horizontalPadding,
            widget.preferences.topPadding,
            horizontalPadding,
            widget.preferences.bottomPadding,
          ),
          paperColor: _backgroundColor(widget.preferences.appearance),
          contentRevision: (widget.chapter, selectionLayout),
          selectionLayoutContext: selectionLayout,
          selectionCoordinateShift: widget.selectionCoordinateShift,
          previewOnly: widget.previewOnly,
          snapshotController: widget.snapshotController,
          captureChapterPage: widget.captureChapterPage,
          prepareChapter:
              widget.prepareWindowBoundary ??
              (widget.loadAdjacentChapter == null
                  ? null
                  : _prepareAdjacentPreview),
          position: widget.initialPosition,
          mode: widget.preferences.mode,
          onPositionChanged: widget.onPositionChanged,
          onPreviousChapter: widget.onPreviousChapter,
          onNextChapter: widget.onNextChapter,
          onPaginationChanged: widget.onPaginationChanged,
          controlsBuilder: widget.onPaginationChanged == null
              ? null
              : (context, pagination) => const SizedBox.shrink(),
          rightPageChild: widget.preferences.usesDoublePage
              ? _chapterBody(
                  context,
                  pageConstraints,
                  horizontalPadding,
                  right: true,
                )
              : null,
          child: _chapterBody(context, pageConstraints, horizontalPadding),
        );
      },
    );
  }

  Widget _chapterBody(
    BuildContext context,
    BoxConstraints constraints,
    double horizontalPadding, {
    bool right = false,
  }) {
    final revision = (
      widget.chapter,
      _layoutPreview,
      _verticalFallback,
      widget.contentParts,
      constraints,
      horizontalPadding,
      widget.preferences.fontId,
      widget.preferences.fontSize,
      widget.preferences.lineHeight,
      widget.preferences.topPadding,
      widget.preferences.bottomPadding,
      widget.preferences.paragraphSpacing,
      widget.preferences.firstLineIndent,
      widget.preferences.letterSpacing,
      widget.preferences.alignment,
      widget.preferences.appearance,
      widget.preferences.direction,
      Theme.of(context).textTheme,
      MediaQuery.textScalerOf(context),
    );
    if (_bodyRevision != revision) {
      _bodyRevision = revision;
      _bodies.clear();
    }
    // Html 自带 GlobalKey，左右正文各持有自己的 Widget 实例。
    final body = _bodies.putIfAbsent(
      right,
      () => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.showChapterTitle)
            SelectionContainer.disabled(
              child: Text(
                widget.chapter.title,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: _foregroundColor(widget.preferences.appearance),
                ),
              ),
            ),
          if (widget.showChapterTitle) const SizedBox(height: 28),
          if (_verticalFallback)
            SelectionContainer.disabled(
              child: Text(AppLocalizations.of(context).epubVerticalUnavailable),
            ),
          if (widget.chapter.layoutFeatures.isNotEmpty)
            FlowLayoutNotice(
              features: widget.chapter.layoutFeatures,
              onPreview: _layoutPreview == null
                  ? null
                  : () => widget.onPreviewLayout?.call(_layoutPreview!),
            ),
          for (final chapter in widget.contentParts ?? [widget.chapter])
            ..._chapterContentWidgets(
              context,
              constraints,
              horizontalPadding,
              chapter,
            ),
        ],
      ),
    );
    return Directionality(
      textDirection: widget.preferences.rightToLeft
          ? TextDirection.rtl
          : TextDirection.ltr,
      child: body,
    );
  }

  List<Widget> _chapterContentWidgets(
    BuildContext context,
    BoxConstraints constraints,
    double horizontalPadding,
    FlowChapter chapter,
  ) => [
    // EPUB currently supplies this transitional adapter. The
    // semantic FlowBlock renderer will replace it in a follow-up.
    if (chapter.blocks.isNotEmpty)
      ..._flowBlockWidgets(
        context,
        chapter.blocks,
        widget.preferences,
        _linkRecognizerFor,
        blockScope: (chapter.index, chapter.sourceKey),
        maxImageWidth: constraints.maxWidth - horizontalPadding * 2,
        maxImageHeight: (constraints.maxHeight - 96).clamp(48, double.infinity),
      )
    else if (chapter.hasTransitionalHtml)
      Html(
        data: _typesetHtml(chapter.transitionalHtml!, widget.preferences),
        extensions: [
          ReaderHtmlBackgroundExtension(),
          const ReaderHtmlListImageExtension(),
          const ReaderHtmlListNumberingExtension(),
          if (chapter.sourceKey?.startsWith('epub:') == true)
            TagExtension.inline(
              tagsToExtend: const {'audio', 'video'},
              builder: (node) {
                final attrs = node.attributes;
                final index = int.tryParse(attrs['data-fbooks-media'] ?? '');
                if (index == null) return const TextSpan();
                return _mediaSpan((
                  chapter: chapter.index,
                  index: index,
                  video: node.elementName == 'video',
                  label: (attrs['title'] ?? attrs['aria-label'] ?? '').trim(),
                ));
              },
            ),
          TagExtension.inline(
            tagsToExtend: const {flowFormulaTag},
            builder: (formula) => WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: ReaderFormula(
                tableCell: _isFormulaTableCell(formula.element),
                formula: decodeFlowFormula(formula.attributes),
                style: formula.style?.generateTextStyle().copyWith(
                  color: _foregroundColor(widget.preferences.appearance),
                ),
                maxWidth: constraints.maxWidth - horizontalPadding * 2,
              ),
            ),
          ),
          MatcherExtension(
            matcher: (image) =>
                image.elementName == 'img' &&
                image.attributes['src']?.startsWith('data:image/svg+xml') ==
                    true,
            builder: (image) {
              try {
                final data = Uri.tryParse(image.attributes['src'] ?? '')?.data;
                if (data == null) {
                  return const Icon(Icons.broken_image_outlined);
                }
                return Semantics(
                  image: true,
                  label: image.attributes['alt'],
                  child: ReaderImage(
                    bytes: data.contentAsBytes(),
                    mediaType: 'image/svg+xml',
                    intrinsicWidth: double.tryParse(
                      image.attributes['data-fbooks-width'] ?? '',
                    ),
                    intrinsicHeight: double.tryParse(
                      image.attributes['data-fbooks-height'] ?? '',
                    ),
                    maxWidth: constraints.maxWidth - horizontalPadding * 2,
                    maxHeight: (constraints.maxHeight - 96).clamp(
                      48,
                      double.infinity,
                    ),
                  ),
                );
              } on FormatException {
                return const Icon(Icons.broken_image_outlined);
              }
            },
          ),
          TagExtension.inline(
            tagsToExtend: const {'fbooks-reading-indent'},
            builder: (_) => _indentSpan(context, widget.preferences),
          ),
          TagWrapExtension(
            tagsToWrap: const {'img'},
            builder: (child) => ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: constraints.maxWidth - horizontalPadding * 2,
                maxHeight: (constraints.maxHeight - 96).clamp(
                  48,
                  double.infinity,
                ),
              ),
              child: child,
            ),
          ),
          TagWrapExtension(
            tagsToWrap: const {'table'},
            builder: (child) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: child,
            ),
          ),
          const TableHtmlExtension(),
        ],
        onLinkTap: (url, attributes, element) {
          ReaderTapRegion.consumeTap(context);
          final target = decodeFlowLink(url);
          if (target == null) return;
          if (widget.onLinkSelected case final select?) {
            select(target);
          } else if (target.chapterIndex >= 0) {
            widget.onChapterSelected(target.chapterIndex);
          }
        },
        style: {
          // 出版物对子节点的 CSS 会覆盖 body 的继承值，阅读偏好
          // 必须直接应用到每个元素，才能按当前字号和行高重新分页。
          '*': Style(
            fontFamily: widget.preferences.fontId.isEmpty
                ? null
                : Theme.of(context).textTheme.bodyLarge?.fontFamily,
            fontFamilyFallback: Theme.of(context)
                .textTheme
                .bodyLarge
                ?.fontFamilyFallback,
            color: _foregroundColor(widget.preferences.appearance),
            fontSize: FontSize(widget.preferences.fontSize),
            lineHeight: LineHeight(widget.preferences.lineHeight),
            letterSpacing: widget.preferences.letterSpacing,
            textAlign: _textAlignment(widget.preferences.alignment),
          ),
          'body': Style(margin: Margins.zero, padding: HtmlPaddings.zero),
          if (widget.preferences.paragraphSpacing > 0)
            'p': Style(
              margin: Margins.only(bottom: widget.preferences.paragraphSpacing),
            ),
          for (final (tag, scale) in [
            ('h1', 2.0),
            ('h2', 1.5),
            ('h3', 1.17),
            ('h4', 1.0),
            ('h5', 0.83),
            ('h6', 0.67),
          ])
            tag: Style(fontSize: FontSize(widget.preferences.fontSize * scale)),
        },
      )
    else if (widget.preferences.paragraphSpacing > 0 ||
        widget.preferences.firstLineIndent > 0)
      ..._typesetText(context, chapter, widget.preferences, _linkRecognizerFor)
    else
      Text.rich(
        TextSpan(
          children: _chapterTextSpans(
            context,
            chapter,
            widget.preferences,
            _linkRecognizerFor,
          ),
        ),
        textAlign: _textAlignment(widget.preferences.alignment),
      ),
  ];

  TapGestureRecognizer _linkRecognizerFor(
    FlowLinkTarget target, {
    bool legacy = false,
  }) {
    final recognizer = _linkRecognizers.putIfAbsent((
      target.chapterIndex,
      target.anchor,
      target.isFootnote,
      legacy,
    ), TapGestureRecognizer.new);
    recognizer.onTap = () {
      ReaderTapRegion.consumeTap(context);
      if (!legacy && widget.onLinkSelected != null) {
        widget.onLinkSelected!(target);
      } else {
        widget.onChapterSelected(target.chapterIndex);
      }
    };
    return recognizer;
  }
}

TextAlign? _textAlignment(TextReadingAlignment alignment) =>
    switch (alignment) {
      TextReadingAlignment.inherit => null,
      TextReadingAlignment.start => TextAlign.start,
      TextReadingAlignment.justify => TextAlign.justify,
      TextReadingAlignment.center => TextAlign.center,
    };

bool _isFormulaTableCell(html_dom.Element? element) {
  for (var parent = element?.parent; parent != null; parent = parent.parent) {
    if (parent.localName == 'td' || parent.localName == 'th') return true;
  }
  return false;
}

String _typesetHtml(String source, TextReadingPreferences preferences) {
  if (preferences.firstLineIndent == 0 && !source.contains('dir=')) {
    return source;
  }
  final document = html_parser.parse(source);
  for (final element in document.querySelectorAll('[dir]')) {
    final direction = element.attributes['dir']?.toLowerCase();
    if (direction == 'rtl' || direction == 'ltr') {
      element.attributes['style'] =
          'direction: $direction;${element.attributes['style'] ?? ''}';
    }
  }
  if (preferences.firstLineIndent == 0) return document.outerHtml;
  for (final paragraph in document.querySelectorAll('p')) {
    if (paragraph.text.trim().isNotEmpty) {
      final prefix = html_dom.Element.tag('fbooks-reading-indent');
      paragraph.nodes.insert(0, prefix);
    }
  }
  return document.outerHtml;
}

WidgetSpan _indentSpan(
  BuildContext context,
  TextReadingPreferences preferences,
) => WidgetSpan(
  alignment: PlaceholderAlignment.baseline,
  baseline: TextBaseline.alphabetic,
  child: SelectionContainer.disabled(
    child: SizedBox(
      width:
          MediaQuery.textScalerOf(context).scale(preferences.fontSize) *
          preferences.firstLineIndent,
      height: 0,
    ),
  ),
);

List<Widget> _typesetText(
  BuildContext context,
  FlowChapter chapter,
  TextReadingPreferences preferences,
  _FlowLinkRecognizer linkRecognizerFor,
) {
  final paragraphs = <List<InlineSpan>>[[]];
  for (final span in _chapterTextSpans(
    context,
    chapter,
    preferences,
    linkRecognizerFor,
  )) {
    if (span is! TextSpan) {
      paragraphs.last.add(span);
      continue;
    }
    final lines = (span.text ?? '').split('\n');
    for (final (index, line) in lines.indexed) {
      final newline = index < lines.length - 1;
      paragraphs.last.add(
        TextSpan(text: line, style: span.style, recognizer: span.recognizer),
      );
      if (newline) paragraphs.add([]);
    }
  }
  if (paragraphs.last.isEmpty) paragraphs.removeLast();
  // 行内占位不参与可选择文字，宽度也能在两端对齐时保留。
  return [
    for (final (index, spans) in paragraphs.indexed)
      Padding(
        padding: EdgeInsets.only(
          bottom: index == paragraphs.length - 1
              ? 0
              : preferences.paragraphSpacing,
        ),
        child: Text.rich(
          TextSpan(
            children: [
              if (preferences.firstLineIndent > 0)
                _indentSpan(context, preferences),
              ...spans,
            ],
          ),
          textAlign: _textAlignment(preferences.alignment),
        ),
      ),
  ];
}

List<InlineSpan> _chapterTextSpans(
  BuildContext context,
  FlowChapter chapter,
  TextReadingPreferences preferences,
  _FlowLinkRecognizer linkRecognizerFor,
) {
  return _flowInlineSpans(
    context,
    chapter.inlines.isEmpty
        ? [FlowInline(text: chapter.text)]
        : chapter.inlines,
    preferences,
    linkRecognizerFor,
  );
}

WidgetSpan _mediaSpan(FlowMedia media) => WidgetSpan(
  alignment: PlaceholderAlignment.middle,
  child: Builder(
    builder: (context) {
      final pager = context.findAncestorStateOfType<_FlowChapterPagerState>();
      if (pager == null) return const SizedBox.shrink();
      // 整行参与分页，但按钮、标题和播放时间不参与正文定位。
      return FlowTextDecoration(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Center(
            heightFactor: 1,
            child: InlineEpubMedia(
              key: ValueKey(media),
              session: pager.widget.session,
              media: media,
              active: pager._media,
            ),
          ),
        ),
      );
    },
  ),
);

Widget _paragraphImage(
  FlowInline segment,
  FlowImageLayout layout,
  double fontSize,
  double rootFontSize,
  _FlowLinkRecognizer linkRecognizerFor, {
  Size? resolvedSize,
}) {
  final target = segment.linkTarget;
  final bytes = segment.imageBytes;
  return GestureDetector(
    onTap: target == null ? null : linkRecognizerFor(target).onTap,
    child: Semantics(
      image: true,
      label: layout.alt,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scaler = MediaQuery.textScalerOf(context);
          final screen = MediaQuery.sizeOf(context);
          final width = constraints.hasBoundedWidth
              ? constraints.maxWidth
              : screen.width;
          final height = math.max(1.0, screen.height - 96);
          double? resolve(FlowLength? length) => length?.resolve(
            fontSize: scaler.scale(fontSize),
            rootFontSize: scaler.scale(rootFontSize),
            containingWidth: width,
          );
          final w =
              resolvedSize?.width ?? resolve(layout.width)?.clamp(0.0, width);
          final h =
              resolvedSize?.height ??
              resolve(layout.height)?.clamp(0.0, height);
          if (w == 0 || h == 0) return const SizedBox.shrink();
          return Container(
            width: w,
            height: h,
            constraints: BoxConstraints(maxWidth: width, maxHeight: height),
            child: bytes == null
                ? Icon(
                    Icons.broken_image_outlined,
                    size: scaler.scale(fontSize),
                  )
                : ReaderImage(
                    bytes: bytes,
                    mediaType: segment.imageMimeType,
                    intrinsicWidth: layout.intrinsicWidth,
                    intrinsicHeight: layout.intrinsicHeight,
                    maxWidth: w ?? width,
                    maxHeight: h ?? height,
                  ),
          );
        },
      ),
    ),
  );
}

List<InlineSpan> _flowInlineSpans(
  BuildContext context,
  List<FlowInline> segments,
  TextReadingPreferences preferences,
  _FlowLinkRecognizer linkRecognizerFor, {
  TextStyle? style,
  bool formulaTableCell = false,
}) {
  final baseStyle =
      style ??
      Theme.of(context).textTheme.bodyLarge?.copyWith(
        color: _foregroundColor(preferences.appearance),
        fontSize: preferences.fontSize,
        height: preferences.lineHeight,
        letterSpacing: preferences.letterSpacing,
      );
  return [
    for (final segment in segments)
      if (segment.media case final media?)
        _mediaSpan(media)
      else if (segment.formula != null)
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: ReaderFormula(
            formula: segment.formula!,
            style: baseStyle,
            tableCell: formulaTableCell,
          ),
        )
      else if (segment.imageLayout case final layout?)
        WidgetSpan(
          alignment: switch (layout.alignment) {
            'top' => PlaceholderAlignment.top,
            'bottom' => PlaceholderAlignment.bottom,
            'middle' => PlaceholderAlignment.middle,
            _ => PlaceholderAlignment.baseline,
          },
          baseline: TextBaseline.alphabetic,
          child: _paragraphImage(
            segment,
            layout,
            baseStyle?.fontSize ?? preferences.fontSize,
            preferences.fontSize,
            linkRecognizerFor,
          ),
        )
      else if (segment.isImage)
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: _InlineEpubImage(bytes: segment.imageBytes!),
        )
      else if (segment.isTable)
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: _InlineEpubTable(
            table: segment.table!,
            preferences: preferences,
            linkRecognizerFor: linkRecognizerFor,
          ),
        )
      else
        TextSpan(
          text: segment.text,
          style: _segmentTextStyle(baseStyle, segment, preferences),
          recognizer: segment.linkTarget != null
              ? linkRecognizerFor(segment.linkTarget!)
              : segment.linkTargetChapterIndex != null
              ? linkRecognizerFor(
                  FlowLinkTarget(chapterIndex: segment.linkTargetChapterIndex!),
                  legacy: true,
                )
              : null,
        ),
  ];
}

List<Widget> _flowBlockWidgets(
  BuildContext context,
  List<FlowBlock> blocks,
  TextReadingPreferences preferences,
  _FlowLinkRecognizer linkRecognizerFor, {
  Object? blockScope,
  required double maxImageWidth,
  required double maxImageHeight,
}) {
  List<Widget> normal(List<FlowBlock> items) => _regularFlowBlocks(
    context,
    items,
    preferences,
    linkRecognizerFor,
    blockScope: blockScope,
    maxImageWidth: maxImageWidth,
    maxImageHeight: maxImageHeight,
  );
  if (!blocks.any(_startsFloat)) return normal(blocks);
  return _wrapFlowBlocks(
    blocks,
    preferences,
    linkRecognizerFor,
    normal,
    maxImageHeight,
  );
}

List<Widget> _regularFlowBlocks(
  BuildContext context,
  List<FlowBlock> blocks,
  TextReadingPreferences preferences,
  _FlowLinkRecognizer linkRecognizerFor, {
  Object? blockScope,
  required double maxImageWidth,
  required double maxImageHeight,
}) => blocks.any(_hasFlowMargin)
    ? [
        FlowBlockMarginView(
          blocks: blocks,
          preferences: preferences,
          foreground: _foregroundColor(preferences.appearance),
          buildLeaf:
              (
                block,
                width, {
                required removeQuoteIndent,
                required removeListIndent,
                required markerGutterCredit,
              }) => _flowBlockWidgetsWithoutMargins(
                context,
                [block],
                preferences,
                linkRecognizerFor,
                maxImageWidth: width,
                maxImageHeight: maxImageHeight,
                useDefaultSpacing: false,
                removeQuoteIndent: removeQuoteIndent,
                removeListIndent: removeListIndent,
                markerGutterCredit: markerGutterCredit,
              ).single,
        ),
      ]
    : _keyedFlowBlockWidgets(
        blockScope,
        blocks,
        _flowBlockWidgetsWithoutMargins(
          context,
          blocks,
          preferences,
          linkRecognizerFor,
          maxImageWidth: maxImageWidth,
          maxImageHeight: maxImageHeight,
        ),
      );

List<Widget> _keyedFlowBlockWidgets(
  Object? scope,
  List<FlowBlock> blocks,
  List<Widget> children,
) {
  assert(blocks.length == children.length);
  // 窗口退出前缀时保留重叠块的排版与图像状态；同级重复实例仍有独立身份。
  final occurrences = Map<FlowBlock, int>.identity();
  return [
    for (final (index, block) in blocks.indexed)
      KeyedSubtree(
        key: ValueKey((
          scope,
          ObjectKey(block),
          occurrences.update(block, (count) => count + 1, ifAbsent: () => 0),
        )),
        child: block.kind == FlowBlockKind.paragraph
            ? _FlowParagraphPaintBoundary(child: children[index])
            : children[index],
      ),
  ];
}

class _FlowParagraphPaintBoundary extends SingleChildRenderObjectWidget {
  const _FlowParagraphPaintBoundary({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFlowParagraphPaintBoundary();
}

class _RenderFlowParagraphPaintBoundary extends RenderRepaintBoundary {
  @override
  void paint(PaintingContext context, Offset offset) {
    // 保留绘制记录以避免窗口交接重绘；大段落不额外建立位图缓存。
    context.setWillChangeHint();
    super.paint(context, offset);
  }
}

List<Widget> _flowBlockWidgetsWithoutMargins(
  BuildContext context,
  List<FlowBlock> blocks,
  TextReadingPreferences preferences,
  _FlowLinkRecognizer linkRecognizerFor, {
  required double maxImageWidth,
  required double maxImageHeight,
  bool useDefaultSpacing = true,
  bool removeQuoteIndent = false,
  bool removeListIndent = false,
  double markerGutterCredit = 0,
}) => [
  for (final block in blocks)
    switch (block.kind) {
      FlowBlockKind.image => Semantics(
        label: block.alternativeText,
        image: true,
        child: block.imageBytes == null
            ? const Icon(Icons.broken_image_outlined)
            : Align(
                child: _InlineEpubImage(
                  bytes: block.imageBytes!,
                  mediaType: block.imageMediaType,
                  intrinsicWidth: block.imageWidth,
                  intrinsicHeight: block.imageHeight,
                  maxWidth: maxImageWidth,
                  maxHeight: maxImageHeight,
                ),
              ),
      ),
      FlowBlockKind.formula => Align(
        child: ReaderFormula(
          formula: block.formula!,
          style: TextStyle(
            color: _foregroundColor(preferences.appearance),
            fontSize: preferences.fontSize,
          ),
          maxWidth: maxImageWidth,
        ),
      ),
      FlowBlockKind.table => _InlineEpubTable(
        table: block.table!,
        preferences: preferences,
        linkRecognizerFor: linkRecognizerFor,
      ),
      FlowBlockKind.divider => const Divider(),
      FlowBlockKind.group => LayoutBuilder(
        builder: (context, constraints) {
          final group = flowTableCaptionGroup(block);
          if (group != null) {
            final rtl = group.table.rightToLeft ?? preferences.rightToLeft;
            return Directionality(
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: FlowTableCaptionLayout(
                  availableWidth: constraints.hasBoundedWidth
                      ? constraints.maxWidth
                      : maxImageWidth,
                  captions: _flowBlockWidgetsWithoutMargins(
                    context,
                    group.captions,
                    preferences,
                    linkRecognizerFor,
                    maxImageWidth: maxImageWidth,
                    maxImageHeight: maxImageHeight,
                    useDefaultSpacing: false,
                  ),
                  table: _InlineEpubTable(
                    table: group.table,
                    preferences: preferences,
                    linkRecognizerFor: linkRecognizerFor,
                    scrollable: false,
                  ),
                ),
              ),
            );
          }
          final collapsed = collapsedFlowTableBox(block, preferences);
          final box = collapsed == null
              ? block.padding?.resolve(preferences.rightToLeft)
              : null;
          double resolve(FlowLength? length) =>
              length?.resolve(
                fontSize: preferences.fontSize,
                rootFontSize: preferences.fontSize,
                containingWidth: constraints.maxWidth,
              ) ??
              0;
          final padding = EdgeInsets.fromLTRB(
            resolve(box?.left),
            resolve(box?.top),
            resolve(box?.right),
            resolve(box?.bottom),
          );
          final decoration = collapsed == null
              ? block.decoration?.resolve(preferences.rightToLeft)
              : null;
          Color color(FlowBoxColor value) => value.argb == null
              ? _foregroundColor(preferences.appearance)
              : Color(value.argb!);
          BorderSide side(FlowBoxBorderSide? value) {
            final width = value == null || !value.visible
                ? 0.0
                : resolve(value.width);
            return width > 0
                ? BorderSide(width: width, color: color(value!.color))
                : BorderSide.none;
          }

          final border = flowPatternBorder(
            Border(
              top: side(decoration?.top),
              right: side(decoration?.right),
              bottom: side(decoration?.bottom),
              left: side(decoration?.left),
            ),
            decoration,
          );
          return Container(
            decoration: BoxDecoration(
              color: decoration?.backgroundColor == null
                  ? null
                  : color(decoration!.backgroundColor!),
              border: border,
            ),
            child: Stack(
              children: [
                if (block.background != null && collapsed == null)
                  Positioned.fill(
                    child: ReaderBackgroundImage(background: block.background!),
                  ),
                Padding(
                  padding: padding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: _flowBlockWidgets(
                      context,
                      block.children,
                      preferences,
                      linkRecognizerFor,
                      maxImageWidth:
                          (constraints.maxWidth -
                                  padding.horizontal -
                                  border.dimensions.horizontal)
                              .clamp(0, maxImageWidth),
                      maxImageHeight: maxImageHeight,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
      _ => _flowTextBlock(
        context,
        block,
        preferences,
        linkRecognizerFor,
        useDefaultSpacing: useDefaultSpacing,
        removeQuoteIndent: removeQuoteIndent,
        removeListIndent: removeListIndent,
        markerGutterCredit: markerGutterCredit,
      ),
    },
];

bool _hasFlowMargin(FlowBlock block) =>
    block.margin != null || block.children.any(_hasFlowMargin);

TextStyle? _blockTextStyle(
  BuildContext context,
  FlowBlock block,
  TextReadingPreferences preferences,
  double scale,
) {
  final heading = block.kind == FlowBlockKind.heading;
  final preformatted = block.kind == FlowBlockKind.preformatted;
  return Theme.of(context).textTheme.bodyLarge?.copyWith(
    color: _foregroundColor(preferences.appearance),
    fontSize: preferences.fontSize * scale,
    height: preferences.lineHeight,
    letterSpacing: preferences.letterSpacing,
    fontStyle: _flowFontStyle(block.fontStyle),
    fontWeight:
        _flowFontWeight(block.fontWeight) ?? (heading ? FontWeight.bold : null),
    fontFamily:
        preformatted && preferences.fontId.isEmpty && block.fontFamilies == null
        ? 'monospace'
        : null,
  );
}

Widget _flowTextBlock(
  BuildContext context,
  FlowBlock block,
  TextReadingPreferences preferences,
  _FlowLinkRecognizer linkRecognizerFor, {
  bool useDefaultSpacing = true,
  bool removeQuoteIndent = false,
  bool listenToFontChanges = true,
  bool removeListIndent = false,
  double markerGutterCredit = 0,
  double? markerAvailableWidth,
}) {
  if (block.markerParts != null && markerAvailableWidth == null) {
    return LayoutBuilder(
      builder: (context, constraints) => _flowTextBlock(
        context,
        block,
        preferences,
        linkRecognizerFor,
        useDefaultSpacing: useDefaultSpacing,
        removeQuoteIndent: removeQuoteIndent,
        listenToFontChanges: listenToFontChanges,
        removeListIndent: removeListIndent,
        markerGutterCredit: markerGutterCredit,
        markerAvailableWidth: constraints.maxWidth,
      ),
    );
  }
  final heading = block.kind == FlowBlockKind.heading;
  final preformatted = block.kind == FlowBlockKind.preformatted;
  final scale = heading
      ? const [2.0, 1.5, 1.17, 1.0, .83, .67][block.headingLevel - 1]
      : 1.0;
  final baseStyle = _blockTextStyle(context, block, preferences, scale);
  final markerStyle = _flowFontFamilyStyle(
    baseStyle,
    block.fontFamilies,
    preferences,
  );
  final alignment =
      _textAlignment(preferences.alignment) ??
      _blockTextAlignment(block.alignment);
  final imageMarker = block.markerMode == FlowListMarkerMode.decoration
      ? block.markerImage
      : null;
  final direction = (block.rightToLeft ?? preferences.rightToLeft)
      ? TextDirection.rtl
      : TextDirection.ltr;
  final em = preferences.fontSize * scale;
  var counterParts =
      imageMarker == null && block.markerMode == FlowListMarkerMode.decoration
      ? block.markerParts
      : null;
  final counterStyle =
      markerStyle ?? DefaultTextStyle.of(context).style.copyWith(fontSize: em);
  var counterWidth = 0.0;
  if (counterParts != null) {
    final measured = measureReaderCounterMarker(
      counterParts,
      style: counterStyle,
      size: em,
      direction: direction,
    );
    final factor = em == 0
        ? 1.0
        : MediaQuery.textScalerOf(context).scale(em) / em;
    counterWidth = measured.width * factor;
    final limit =
        (markerAvailableWidth ?? double.infinity) *
        (block.markerOutside == true ? 1 / 3 : .5);
    if (!counterWidth.isFinite || counterWidth > limit) counterParts = null;
  }
  final outsideTextMarker =
      imageMarker == null &&
      block.markerMode == FlowListMarkerMode.decoration &&
      block.markerOutside == true &&
      (block.marker != null || counterParts != null);
  if (outsideTextMarker && listenToFontChanges) {
    return ListenableBuilder(
      listenable: PaintingBinding.instance.systemFonts,
      builder: (context, _) => _flowTextBlock(
        context,
        block,
        preferences,
        linkRecognizerFor,
        useDefaultSpacing: useDefaultSpacing,
        removeQuoteIndent: removeQuoteIndent,
        listenToFontChanges: false,
        removeListIndent: removeListIndent,
        markerGutterCredit: markerGutterCredit,
        markerAvailableWidth: markerAvailableWidth,
      ),
    );
  }
  var markerGutter = imageMarker != null && !imageMarker.inside
      ? em * 1.25
      : 0.0;
  if (outsideTextMarker) {
    if (counterParts != null) {
      markerGutter = math.max(em * 2, counterWidth);
    } else {
      final painter = TextPainter(
        text: TextSpan(
          text: '${block.marker}${block.markerSeparator}',
          style: markerStyle,
        ),
        textDirection: direction,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      markerGutter = math.max(em * 2, painter.width);
      painter.dispose();
    }
  }

  markerGutter = math.max(0, markerGutter - markerGutterCredit);
  final marker = imageMarker == null
      ? null
      : ReaderListImageMarker(
          bytes: imageMarker.bytes,
          size: em,
          fallback: block.marker ?? '',
          fallbackStyle: markerStyle,
        );
  final markerPadding = direction == TextDirection.rtl
      ? EdgeInsets.only(left: em * .25)
      : EdgeInsets.only(right: em * .25);
  final text = Text.rich(
    TextSpan(
      style: baseStyle,
      children: [
        // 为缺少装饰行框的 RTL 正文保留逻辑起点；none 列表也保留同一槽。
        // 只有零宽、有效行高的槽能避免 Flutter 反向展开跨段选区。
        if (imageMarker == null &&
            counterParts == null &&
            (block.marker == null ||
                block.markerMode == FlowListMarkerMode.text) &&
            (direction == TextDirection.rtl ||
                block.kind == FlowBlockKind.listItem &&
                    block.markerMode == FlowListMarkerMode.decoration))
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: SizedBox(width: 0, height: em),
          ),
        if (imageMarker != null)
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: imageMarker.inside
                ? Padding(padding: markerPadding, child: marker!)
                : Directionality(
                    textDirection: direction,
                    child: SizedBox(
                      width: 0,
                      height: em,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          PositionedDirectional(
                            start: -em * 1.25,
                            top: 0,
                            width: em,
                            height: em,
                            child: marker!,
                          ),
                        ],
                      ),
                    ),
                  ),
          )
        else if (counterParts != null)
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: FlowTextDecoration(
              outside: outsideTextMarker,
              direction: direction,
              child: ReaderCounterMarker(
                parts: counterParts,
                size: em,
                style: counterStyle,
                direction: direction,
                fallback: block.marker ?? '',
              ),
            ),
          )
        else if (block.marker != null)
          if (block.markerMode == FlowListMarkerMode.text)
            TextSpan(
              text: '${block.marker}${block.markerSeparator}',
              style: markerStyle,
            )
          else
            WidgetSpan(
              alignment: PlaceholderAlignment.baseline,
              baseline: TextBaseline.alphabetic,
              child: FlowTextDecoration(
                outside: outsideTextMarker,
                direction: direction,
                child: SelectionContainer.disabled(
                  child: Text(
                    '${block.marker}${block.markerSeparator}',
                    style: markerStyle,
                    textDirection:
                        (block.rightToLeft ?? preferences.rightToLeft)
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                  ),
                ),
              ),
            ),
        if (block.kind == FlowBlockKind.paragraph &&
            preferences.firstLineIndent > 0)
          _indentSpan(context, preferences),
        ..._flowInlineSpans(
          context,
          block.inlines,
          preferences,
          linkRecognizerFor,
          style: baseStyle,
        ),
      ],
    ),
    textAlign: alignment,
    textDirection: (block.rightToLeft ?? preferences.rightToLeft)
        ? TextDirection.rtl
        : TextDirection.ltr,
    softWrap: !preformatted,
  );
  // 外置标记锚定正文行框，保留同一可选段落；正文缩进为标记预留逻辑侧空间。
  return Padding(
    padding:
        EdgeInsetsDirectional.only(
          start:
              ((removeListIndent ? 0 : block.depth * 20.0) +
                      (block.kind == FlowBlockKind.quote && !removeQuoteIndent
                          ? 16
                          : 0))
                  .clamp(0, MediaQuery.sizeOf(context).width / 4) +
              markerGutter,
          top: useDefaultSpacing && heading ? 12 : 0,
          bottom: !useDefaultSpacing
              ? 0
              : heading
              ? 12
              : preferences.paragraphSpacing,
        ).resolve(
          imageMarker == null && counterParts == null && !outsideTextMarker
              ? Directionality.of(context)
              : direction,
        ),
    child: preformatted
        ? SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: direction == TextDirection.rtl
                ? FlowParagraphSelection(child: text)
                : text,
          )
        : direction == TextDirection.rtl
        ? FlowParagraphSelection(child: text)
        : text,
  );
}

class _InlineEpubImage extends StatelessWidget {
  const _InlineEpubImage({
    required this.bytes,
    this.maxWidth = 300,
    this.maxHeight = 320,
    this.mediaType,
    this.intrinsicWidth,
    this.intrinsicHeight,
  });

  final Uint8List bytes;
  final double maxWidth;
  final double maxHeight;
  final String? mediaType;
  final double? intrinsicWidth;
  final double? intrinsicHeight;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
      child: ReaderImage(
        bytes: bytes,
        mediaType: mediaType,
        intrinsicWidth: intrinsicWidth,
        intrinsicHeight: intrinsicHeight,
        maxWidth: maxWidth,
        maxHeight: maxHeight,
      ),
    ),
  );
}

List<double> _tableRowMinimumHeights(
  FlowTable table,
  FlowTableGrid? grid,
  double fontSize,
) {
  if (!table.rowLayout.any((row) => row.minimumHeight != null)) return const [];
  final result = List<double>.filled(grid?.rows ?? table.rows.length, 0);
  for (final (index, row) in table.rowLayout.indexed) {
    // 无效跨度采用正文矩阵时，空布局行不改变正文行的归属。
    final target = grid == null ? row.sourceIndex : index;
    if (target == null || target < 0 || target >= result.length) continue;
    final height = row.minimumHeight?.resolve(
      fontSize: fontSize,
      rootFontSize: fontSize,
      containingWidth: 0,
    );
    if (height != null && height.isFinite && height > result[target]) {
      result[target] = height;
    }
  }
  return result;
}

List<double> _tableColumnMinimumWidths(
  FlowTable table,
  FlowTableGrid? grid,
  double fontSize,
) {
  if (grid == null) return const [];
  if (!table.columnGroups.any((track) => track.minimumWidth != null) &&
      !table.columnLayout.any((track) => track.minimumWidth != null)) {
    return const [];
  }
  final result = List<double>.filled(grid.columns, 0);
  void apply(FlowTableTrackLayout track) {
    final width = track.minimumWidth?.resolve(
      fontSize: fontSize,
      rootFontSize: fontSize,
      containingWidth: 0,
    );
    if (width == null || !width.isFinite || width < 0) return;
    for (
      var column = track.start;
      column < track.start + track.span && column < result.length;
      column++
    ) {
      result[column] = width;
    }
  }

  // 组宽提供逐列缺省值，显式列宽随后覆盖；auto 列继续使用组的缺省值。
  table.columnGroups.forEach(apply);
  table.columnLayout.forEach(apply);
  return result.any((width) => width > 0) ? result : const [];
}

class _InlineEpubTable extends StatelessWidget {
  const _InlineEpubTable({
    required this.table,
    required this.preferences,
    required this.linkRecognizerFor,
    this.scrollable = true,
  });

  final FlowTable table;
  final TextReadingPreferences preferences;
  final _FlowLinkRecognizer linkRecognizerFor;
  final bool scrollable;

  Widget _styledCell(
    BuildContext context,
    int row,
    int column,
    bool tableRtl, [
    FlowTableBorderInsets? collapsedInsets,
  ]) {
    final style =
        row < table.cellStyles.length && column < table.cellStyles[row].length
        ? table.cellStyles[row][column]
        : const FlowTableCellStyle();
    final direction = (style.rightToLeft ?? tableRtl)
        ? TextDirection.rtl
        : TextDirection.ltr;
    final alignment =
        _textAlignment(preferences.alignment) ??
        _blockTextAlignment(style.alignment);
    final base = Theme.of(context).textTheme.bodyLarge?.copyWith(
      color: _foregroundColor(preferences.appearance),
      fontSize: preferences.fontSize,
      height: preferences.lineHeight,
      letterSpacing: preferences.letterSpacing,
    );
    final content =
        row < table.cellInlines.length && column < table.cellInlines[row].length
        ? Text.rich(
            TextSpan(
              children: _flowInlineSpans(
                context,
                table.cellInlines[row][column],
                preferences,
                linkRecognizerFor,
                style: base,
                formulaTableCell: true,
              ),
            ),
            style: base,
            textAlign: alignment,
            textDirection: direction,
          )
        : Text(
            column < table.rows[row].length ? table.rows[row][column] : '',
            style: base,
            textAlign: alignment,
            textDirection: direction,
          );
    return FlowTableCellBox(
      collapsedBorderInsets: collapsedInsets == null
          ? null
          : EdgeInsets.fromLTRB(
              tableRtl
                  ? collapsedInsets.inlineEnd
                  : collapsedInsets.inlineStart,
              collapsedInsets.top,
              tableRtl
                  ? collapsedInsets.inlineStart
                  : collapsedInsets.inlineEnd,
              collapsedInsets.bottom,
            ),
      style: style,
      fontSize: preferences.fontSize,
      rootRightToLeft: preferences.rightToLeft,
      foreground: _foregroundColor(preferences.appearance),
      textDirection: direction,
      textAlign: alignment,
      child: direction == TextDirection.rtl
          ? FlowParagraphSelection(child: content)
          : content,
    );
  }

  @override
  Widget build(BuildContext context) {
    final foreground = DefaultTextStyle.of(context).style.color;
    final collapsed = buildFlowCollapsedTableLayout(
      table,
      fontSize: preferences.fontSize,
      rootRightToLeft: preferences.rightToLeft,
    );
    final columnCount = table.rows.fold<int>(
      0,
      (count, row) => count > row.length ? count : row.length,
    );
    if (table.cellStyles.isNotEmpty || collapsed != null) {
      if (columnCount == 0) return const SizedBox.shrink();
      final rtl = table.rightToLeft ?? preferences.rightToLeft;
      final direction = rtl ? TextDirection.rtl : TextDirection.ltr;
      final grid = collapsed?.grid ?? buildFlowTableGrid(table);
      Widget content = FlowTableSelection(
        child: FlowTableLayout(
          collapsedLayout: collapsed,
          foreground: _foregroundColor(preferences.appearance),
          columns: grid?.columns ?? columnCount,
          grid: grid,
          rowMinimumHeights: _tableRowMinimumHeights(
            table,
            grid,
            preferences.fontSize,
          ),
          columnMinimumWidths: _tableColumnMinimumWidths(
            table,
            grid,
            preferences.fontSize,
          ),
          textDirection: direction,
          horizontalSpacing:
              table.spacing?.horizontal.resolve(
                fontSize: preferences.fontSize,
                rootFontSize: preferences.fontSize,
                containingWidth: 0,
              ) ??
              0,
          verticalSpacing:
              table.spacing?.vertical.resolve(
                fontSize: preferences.fontSize,
                rootFontSize: preferences.fontSize,
                containingWidth: 0,
              ) ??
              0,
          children: [
            if (grid != null)
              for (final (index, cell) in grid.cells.indexed)
                _styledCell(
                  context,
                  cell.sourceRow,
                  cell.sourceColumn,
                  rtl,
                  collapsed?.metrics.cells[index],
                )
            else
              for (var row = 0; row < table.rows.length; row++)
                for (var column = 0; column < columnCount; column++)
                  _styledCell(context, row, column, rtl),
          ],
        ),
      );
      if (collapsed != null) {
        final color = table.decoration
            ?.resolve(preferences.rightToLeft)
            .backgroundColor;
        content = DecoratedBox(
          decoration: BoxDecoration(
            color: color == null
                ? null
                : color.argb == null
                ? _foregroundColor(preferences.appearance)
                : Color(color.argb!),
          ),
          child: Stack(
            children: [
              if (table.background != null)
                Positioned.fill(
                  child: ReaderBackgroundImage(background: table.background!),
                ),
              content,
            ],
          ),
        );
      }
      return Directionality(
        textDirection: direction,
        child: !scrollable
            ? content
            : SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: content,
              ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(
          border: TableBorder.all(
            color: foreground?.withValues(alpha: 0.3) ?? Colors.black26,
          ),
          defaultColumnWidth: const IntrinsicColumnWidth(),
          children: [
            for (var rowIndex = 0; rowIndex < table.rows.length; rowIndex++)
              TableRow(
                children: [
                  for (var index = 0; index < columnCount; index++)
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child:
                          rowIndex < table.cellInlines.length &&
                              index < table.cellInlines[rowIndex].length
                          ? Text.rich(
                              TextSpan(
                                children: _flowInlineSpans(
                                  context,
                                  table.cellInlines[rowIndex][index],
                                  preferences,
                                  linkRecognizerFor,
                                  formulaTableCell: true,
                                ),
                              ),
                            )
                          : Text(
                              index < table.rows[rowIndex].length
                                  ? table.rows[rowIndex][index]
                                  : '',
                            ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

TextAlign _blockTextAlignment(FlowBlockAlignment? alignment) =>
    switch (alignment) {
      FlowBlockAlignment.start || null => TextAlign.start,
      FlowBlockAlignment.center => TextAlign.center,
      FlowBlockAlignment.end => TextAlign.end,
      FlowBlockAlignment.justify => TextAlign.justify,
      FlowBlockAlignment.left => TextAlign.left,
      FlowBlockAlignment.right => TextAlign.right,
    };

FontStyle? _flowFontStyle(FlowFontStyle? style) => switch (style) {
  FlowFontStyle.normal => FontStyle.normal,
  FlowFontStyle.italic => FontStyle.italic,
  null => null,
};

FontWeight? _flowFontWeight(int? weight) =>
    weight == null ? null : FontWeight.values[weight ~/ 100 - 1];

TextStyle? _flowFontFamilyStyle(
  TextStyle? baseStyle,
  List<String>? families,
  TextReadingPreferences preferences,
) {
  if (preferences.fontId.isNotEmpty || families == null || families.isEmpty) {
    return baseStyle;
  }
  return baseStyle?.copyWith(
    fontFamily: families.first,
    fontFamilyFallback: [...?baseStyle.fontFamilyFallback, ...families.skip(1)],
  );
}

TextStyle? _segmentTextStyle(
  TextStyle? baseStyle,
  FlowInline segment,
  TextReadingPreferences preferences,
) {
  final linked =
      segment.linkTarget != null || segment.linkTargetChapterIndex != null;
  final decorations = [
    if (linked ||
        (segment.decorationLines?.contains(FlowTextDecorationLine.underline) ??
            segment.underlined))
      TextDecoration.underline,
    if (segment.decorationLines?.contains(FlowTextDecorationLine.overline) ==
        true)
      TextDecoration.overline,
    if (segment.decorationLines?.contains(FlowTextDecorationLine.lineThrough) ??
        segment.struckThrough)
      TextDecoration.lineThrough,
  ];
  return _flowFontFamilyStyle(
    baseStyle,
    segment.fontFamilies,
    preferences,
  )?.copyWith(
    fontStyle:
        _flowFontStyle(segment.fontStyle) ??
        (segment.emphasized ? FontStyle.italic : null),
    fontWeight:
        _flowFontWeight(segment.fontWeight) ??
        (segment.strong ? FontWeight.bold : null),
    fontFamily: preferences.fontId.isEmpty && segment.fontFamilies == null
        ? (segment.monospace ? 'monospace' : segment.fontFamily)
        : null,
    fontFeatures: switch (segment.script) {
      FlowInlineScript.normal => null,
      FlowInlineScript.superscript => const [ui.FontFeature.superscripts()],
      FlowInlineScript.subscript => const [ui.FontFeature.subscripts()],
    },
    color: linked ? baseStyle?.color?.withValues(alpha: .8) : null,
    decoration: decorations.isEmpty
        ? (segment.decorationLines == null ? null : TextDecoration.none)
        : TextDecoration.combine(decorations),
  );
}

Future<void> _showTextReadingSettings(
  BuildContext context,
  WidgetRef ref,
  PublicationId publicationId,
) {
  final session = ref.read(flowReadingSessionProvider(publicationId)).asData?.value;
  return showReaderPanel(
    context,
    desktopKey: const Key('text-reader-desktop-settings'),
    child: _TextReadingSettingsPanel(
      ref: ref,
      publicationId: publicationId,
      source: session?.document.chapters.firstOrNull?.sourceKey,
      kf8: session is Kf8PreviewSession && session.canPreviewKf8,
      forceBookOnly: ReaderPaneScope.maybeOf(context)?.paired == true,
    ),
  );
}

class _TextReadingSettingsPanel extends StatefulWidget {
  const _TextReadingSettingsPanel({
    required this.ref,
    required this.publicationId,
    required this.forceBookOnly,
    required this.kf8,
    required this.source,
  });

  final String? source;
  final WidgetRef ref;
  final PublicationId publicationId;
  final bool forceBookOnly;
  final bool kf8;

  @override
  State<_TextReadingSettingsPanel> createState() =>
      _TextReadingSettingsPanelState();
}

class _TextReadingSettingsPanelState extends State<_TextReadingSettingsPanel> {
  late TextReadingPreferences preferences;
  var _saving = false;
  late bool _bookOnly;
  String? _settingsError;

  @override
  void initState() {
    super.initState();
    preferences =
        widget.ref
            .read(effectiveTextReadingPreferencesProvider(widget.publicationId))
            .value ??
        TextReadingPreferences.defaults;
    _bookOnly =
        widget.forceBookOnly ||
        widget.ref
                .read(textReadingOverrideProvider(widget.publicationId))
                .value !=
            null;
    if (widget.forceBookOnly &&
        widget.ref
                .read(textReadingOverrideProvider(widget.publicationId))
                .value ==
            null) {
      preferences = preferences.copyWith(
        direction: FlowReadingDirection.automatic,
      );
    }
  }

  Future<void> _update(TextReadingPreferences next) async {
    if (_saving) return;
    final container = ProviderScope.containerOf(context, listen: false);
    final previous = preferences;
    setState(() {
      preferences = next;
      _saving = true;
      _settingsError = null;
    });
    try {
      if (_bookOnly) {
        await container
            .read(textReadingOverrideRepositoryProvider)
            .save(widget.publicationId, next);
        container.invalidate(textReadingOverrideProvider(widget.publicationId));
      } else {
        await container
            .read(textReadingPreferencesRepositoryProvider)
            .save(next);
        container.invalidate(textReadingPreferencesProvider);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          preferences = previous;
          _settingsError = '$error';
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _setBookOnly(bool value) async {
    if (_saving) return;
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _saving = true;
      _settingsError = null;
    });
    try {
      final restored = value
          ? preferences.copyWith(direction: FlowReadingDirection.automatic)
          : await container.read(textReadingPreferencesProvider.future);
      final repository = container.read(textReadingOverrideRepositoryProvider);
      if (value) {
        await repository.save(widget.publicationId, restored);
      } else {
        await repository.clear(widget.publicationId);
      }
      container.invalidate(textReadingOverrideProvider(widget.publicationId));
      if (mounted) {
        setState(() {
          _bookOnly = value;
          preferences = restored;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _settingsError = '$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: _textReaderTheme(preferences.appearance),
    child: ReaderSettingsPanel(
      surfaceKey: const Key('text-reading-settings-surface'),
      scopeSetting: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(AppLocalizations.of(context).readerBookOnly),
            subtitle: Text(
              _bookOnly
                  ? AppLocalizations.of(context).readerBookOverrideHint
                  : AppLocalizations.of(context).readerGlobalHint,
            ),
            value: _bookOnly,
            onChanged: _saving || widget.forceBookOnly ? null : _setBookOnly,
          ),
          if (_settingsError != null)
            Text(
              _settingsError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
      readingMode: ReaderSettingsReadingMode(
        value: preferences.readingMode,
        onChanged: _saving
            ? null
            : (mode) => _update(preferences.copyWith(readingMode: mode)),
      ),
      pageLayout: ReaderSettingsPageLayout(
        controlKey: const Key('text-reading-page-layout'),
        value: preferences.doublePage,
        onChanged: !_saving && preferences.mode != TextReadingMode.scroll
            ? (value) => _update(preferences.copyWith(doublePage: value))
            : null,
        disabledHint: preferences.mode == TextReadingMode.scroll
            ? AppLocalizations.of(context).comicDoublePageHorizontalOnly
            : null,
      ),
      background: ReaderSettingsBackground<TextReadingAppearance>(
        value: preferences.appearance,
        light: TextReadingAppearance.light,
        gray: TextReadingAppearance.gray,
        sepia: TextReadingAppearance.sepia,
        dark: TextReadingAppearance.dark,
        onChanged: _saving
            ? null
            : (value) => _update(preferences.copyWith(appearance: value)),
      ),
      curlRenderer: preferences.readingMode == ReadingMode.paperCurl
          ? const ReaderCurlRendererSetting()
          : null,
      timeSetting: const ReaderTimeSetting(),
      children: [
        if (originalPlatformSupported &&
            (!_bookOnly || widget.kf8 || widget.source?.startsWith('epub:') == true))
          InputDecorator(
            decoration: InputDecoration(
              labelText: AppLocalizations.of(context).epubEngine,
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<EpubEngine>(
                key: const Key('epub-engine'),
                isExpanded: true,
                isDense: true,
                value: preferences.epubEngine,
                items: [
                  for (final engine in EpubEngine.values)
                    DropdownMenuItem(
                      value: engine,
                      child: Text(switch (engine) {
                        EpubEngine.standard => AppLocalizations.of(
                          context,
                        ).epubFlutter,
                        EpubEngine.original => AppLocalizations.of(
                          context,
                        ).epubOriginal,
                        EpubEngine.automatic => AppLocalizations.of(
                          context,
                        ).epubAutoEngine,
                      }),
                    ),
                ],
                onChanged: _saving
                    ? null
                    : (engine) {
                        if (engine != null) {
                          _update(preferences.copyWith(epubEngine: engine));
                        }
                      },
              ),
            ),
          ),
        if (!_bookOnly || !_supportsPlainVertical(widget.source)) ...[
          InputDecorator(
            decoration: InputDecoration(
              labelText: AppLocalizations.of(context).epubPageLayout,
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<EpubPageLayout>(
                key: const Key('epub-page-layout'),
                isExpanded: true,
                isDense: true,
                value: preferences.epubPageLayout,
                items: [
                  for (final mode in EpubPageLayout.values)
                    DropdownMenuItem(
                      value: mode,
                      child: Text(
                        switch (mode) {
                          EpubPageLayout.reflow => AppLocalizations.of(
                            context,
                          ).epubReflow,
                          EpubPageLayout.automatic => AppLocalizations.of(
                            context,
                          ).epubAutoLayout,
                          EpubPageLayout.fixed => AppLocalizations.of(
                            context,
                          ).epubPreferFixed,
                        },
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _saving
                    ? null
                    : (mode) {
                        if (mode != null) {
                          _update(preferences.copyWith(epubPageLayout: mode));
                        }
                      },
              ),
            ),
          ),
          InputDecorator(
            decoration: InputDecoration(
              labelText: AppLocalizations.of(context).epubWritingMode,
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<EpubWritingMode>(
                key: const Key('epub-writing-mode'),
                isExpanded: true,
                isDense: true,
                value: preferences.epubWritingMode,
                items: [
                  for (final mode in EpubWritingMode.values)
                    DropdownMenuItem(
                      value: mode,
                      child: Text(
                        switch (mode) {
                          EpubWritingMode.author => AppLocalizations.of(
                            context,
                          ).epubFollowAuthor,
                          EpubWritingMode.horizontal => AppLocalizations.of(
                            context,
                          ).epubHorizontal,
                          EpubWritingMode.vertical => AppLocalizations.of(
                            context,
                          ).epubVertical,
                        },
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _saving
                    ? null
                    : (mode) {
                        if (mode != null) {
                          _update(preferences.copyWith(epubWritingMode: mode));
                        }
                      },
              ),
            ),
          ),
        ],
        if (!_bookOnly || _supportsPlainVertical(widget.source))
          SwitchListTile(
            key: const Key('plain-text-vertical'),
            contentPadding: EdgeInsets.zero,
            title: Text(AppLocalizations.of(context).plainTextVertical),
            value: preferences.plainTextVertical,
            onChanged: _saving
                ? null
                : (value) =>
                      _update(preferences.copyWith(plainTextVertical: value)),
          ),
        InputDecorator(
          decoration: InputDecoration(
            labelText: AppLocalizations.of(context).readerDirection,
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<FlowReadingDirection>(
              key: const Key('text-reading-direction'),
              isExpanded: true,
              isDense: true,
              value: preferences.direction,
              items: [
                for (final direction in FlowReadingDirection.values)
                  DropdownMenuItem(
                    value: direction,
                    child: Text(
                      switch (direction) {
                        FlowReadingDirection.automatic => AppLocalizations.of(
                          context,
                        ).readerDirectionAutomatic,
                        FlowReadingDirection.leftToRight => AppLocalizations.of(
                          context,
                        ).readerDirectionLtr,
                        FlowReadingDirection.rightToLeft => AppLocalizations.of(
                          context,
                        ).readerDirectionRtl,
                      },
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: _saving
                  ? null
                  : (direction) {
                      if (direction != null) {
                        _update(preferences.copyWith(direction: direction));
                      }
                    },
            ),
          ),
        ),
        ReaderFontSettings(
          preferences: preferences,
          onChanged: _saving ? null : _update,
        ),
        _TextPreferenceSlider(
          label: AppLocalizations.of(context).textSize,
          valueLabel: (value) => '${value.round()} pt',
          value: preferences.fontSize,
          min: 14,
          max: 28,
          divisions: 14,
          onChangeEnd: _saving
              ? null
              : (value) => _update(preferences.copyWith(fontSize: value)),
        ),
        _TextPreferenceSlider(
          label: AppLocalizations.of(context).lineHeight,
          valueLabel: (value) => value.toStringAsFixed(1),
          value: preferences.lineHeight,
          min: 1.3,
          max: 2.1,
          divisions: 8,
          onChangeEnd: _saving
              ? null
              : (value) => _update(preferences.copyWith(lineHeight: value)),
        ),
        _TextPreferenceSlider(
          label: AppLocalizations.of(context).readerParagraphSpacing,
          valueLabel: (value) => '${value.toStringAsFixed(1)} px',
          value: preferences.paragraphSpacing,
          min: 0,
          max: 48,
          divisions: 12,
          onChangeEnd: _saving
              ? null
              : (value) =>
                    _update(preferences.copyWith(paragraphSpacing: value)),
        ),
        _TextPreferenceSlider(
          label: AppLocalizations.of(context).readerFirstLineIndent,
          valueLabel: (value) => '${value.round()}',
          value: preferences.firstLineIndent.toDouble(),
          min: 0,
          max: 4,
          divisions: 4,
          onChangeEnd: _saving
              ? null
              : (value) => _update(
                  preferences.copyWith(firstLineIndent: value.round()),
                ),
        ),
        _TextPreferenceSlider(
          label: AppLocalizations.of(context).readerLetterSpacing,
          valueLabel: (value) => '${value.toStringAsFixed(1)} px',
          value: preferences.letterSpacing,
          min: 0,
          max: 4,
          divisions: 8,
          onChangeEnd: _saving
              ? null
              : (value) => _update(preferences.copyWith(letterSpacing: value)),
        ),
        _TextPreferenceSlider(
          label: AppLocalizations.of(context).readerTopMargin,
          valueLabel: (value) => '${value.toStringAsFixed(1)} px',
          value: preferences.topPadding,
          min: 0,
          max: 96,
          divisions: 12,
          onChangeEnd: _saving
              ? null
              : (value) => _update(preferences.copyWith(topPadding: value)),
        ),
        _TextPreferenceSlider(
          label: AppLocalizations.of(context).readerBottomMargin,
          valueLabel: (value) => '${value.toStringAsFixed(1)} px',
          value: preferences.bottomPadding,
          min: 0,
          max: 96,
          divisions: 12,
          onChangeEnd: _saving
              ? null
              : (value) => _update(preferences.copyWith(bottomPadding: value)),
        ),
        DropdownButtonFormField<TextReadingAlignment>(
          initialValue: preferences.alignment,
          key: ValueKey(preferences.alignment),
          decoration: InputDecoration(
            labelText: AppLocalizations.of(context).readerAlignment,
          ),
          items: [
            for (final value in TextReadingAlignment.values)
              DropdownMenuItem(
                value: value,
                child: Text(
                  switch (value) {
                    TextReadingAlignment.inherit => AppLocalizations.of(
                      context,
                    ).readerAlignDefault,
                    TextReadingAlignment.start => AppLocalizations.of(
                      context,
                    ).readerAlignStart,
                    TextReadingAlignment.justify => AppLocalizations.of(
                      context,
                    ).readerAlignJustify,
                    TextReadingAlignment.center => AppLocalizations.of(
                      context,
                    ).readerAlignCenter,
                  },
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: _saving
              ? null
              : (value) {
                  if (value != null) {
                    _update(preferences.copyWith(alignment: value));
                  }
                },
        ),
        _TextPreferenceSlider(
          label: AppLocalizations.of(context).pageMargins,
          valueLabel: (value) => '${value.round()} px',
          value: preferences.horizontalPadding,
          min: 16,
          max: 64,
          divisions: 6,
          onChangeEnd: _saving
              ? null
              : (value) =>
                    _update(preferences.copyWith(horizontalPadding: value)),
        ),
      ],
    ),
  );
}

class _TextPreferenceSlider extends StatefulWidget {
  const _TextPreferenceSlider({
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChangeEnd,
  });

  final String label;
  final String Function(double) valueLabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double>? onChangeEnd;

  @override
  State<_TextPreferenceSlider> createState() => _TextPreferenceSliderState();
}

class _TextPreferenceSliderState extends State<_TextPreferenceSlider> {
  double? _draft;

  void _adjust(double direction) {
    final value =
        ((_draft ?? widget.value) +
                direction * (widget.max - widget.min) / widget.divisions)
            .clamp(widget.min, widget.max);
    setState(() => _draft = null);
    widget.onChangeEnd?.call(value);
  }

  @override
  void didUpdateWidget(covariant _TextPreferenceSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value ||
        widget.label != oldWidget.label ||
        widget.onChangeEnd == null) {
      _draft = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = _draft ?? widget.value;
    final label = widget.valueLabel(value);
    // iOS 使用原生风格滑块，避开离散 Material 值浮层关闭后的语义树丢失。
    final nativeSlider = Theme.of(context).platform == TargetPlatform.iOS;
    final createSlider = nativeSlider ? Slider.adaptive : Slider.new;
    final slider = createSlider(
      value: value,
      min: widget.min,
      max: widget.max,
      divisions: widget.divisions,
      label: label,
      // 拖动只更新预览；松手再保存，避免异步保存禁用滑块而截断手势。
      onChanged: widget.onChangeEnd == null
          ? null
          : (value) => setState(() => _draft = value),
      onChangeEnd: widget.onChangeEnd == null
          ? null
          : (value) {
              setState(() => _draft = null);
              widget.onChangeEnd?.call(value);
            },
    );
    return ReaderSettingsField(
      label: widget.label,
      valueLabel: label,
      // Cupertino 默认只读百分比，合并标签以保留 pt / px 等原有格式化数值。
      child: nativeSlider
          ? MergeSemantics(
              child: Semantics(
                label: label,
                // Cupertino 的语义动作只回调 onChanged，需直接提交一次。
                onIncrease: widget.onChangeEnd == null
                    ? null
                    : () => _adjust(1),
                onDecrease: widget.onChangeEnd == null
                    ? null
                    : () => _adjust(-1),
                child: slider,
              ),
            )
          : slider,
    );
  }
}

Color _backgroundColor(TextReadingAppearance appearance) =>
    switch (appearance) {
      TextReadingAppearance.light => Colors.white,
      TextReadingAppearance.gray => const Color(0xFFE8E7E2),
      TextReadingAppearance.dark => const Color(0xFF242424),
      TextReadingAppearance.sepia => const Color(0xFFF5F1E8),
    };

ThemeData _textReaderTheme(
  TextReadingAppearance appearance, {
  TextReadingPreferences? preferences,
  List<ReaderFont> fonts = const [],
}) {
  final brightness = appearance == TextReadingAppearance.dark
      ? Brightness.dark
      : Brightness.light;
  final theme = buildFbooksTheme(brightness);
  String? family(String? id) => fonts
      .where((font) => font.id == id && font.available)
      .firstOrNull
      ?.family;
  final primary = family(preferences?.fontId);
  final fallback = family(preferences?.fallbackFontId);
  final text = theme.textTheme.apply(fontFamily: primary);
  final fallbackFamilies = fallback == null ? null : [fallback];
  return theme.copyWith(
    textTheme: text.copyWith(
      bodyLarge: text.bodyLarge?.copyWith(fontFamilyFallback: fallbackFamilies),
      bodyMedium: text.bodyMedium?.copyWith(
        fontFamilyFallback: fallbackFamilies,
      ),
      bodySmall: text.bodySmall?.copyWith(fontFamilyFallback: fallbackFamilies),
    ),
  );
}

Color _foregroundColor(TextReadingAppearance appearance) =>
    switch (appearance) {
      TextReadingAppearance.light || TextReadingAppearance.gray => Colors.black,
      TextReadingAppearance.sepia => const Color(0xFF333333),
      TextReadingAppearance.dark => const Color(0xFFE0E0E0),
    };
