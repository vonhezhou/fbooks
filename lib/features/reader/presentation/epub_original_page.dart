import 'dart:async';

import 'package:fbooks/features/reader/presentation/desktop_original_view.dart';
import 'package:fbooks/application/reader/kf8_preview.dart';
import 'package:fbooks/application/reader/epub_original.dart';
import 'package:fbooks/application/reader/epub_original_position.dart';
import 'package:fbooks/features/reader/presentation/epub_media_player.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_link_resolver.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/features/reader/presentation/flow_text_selection.dart';
import 'package:fbooks/features/reader/presentation/flow_footnote_dialog.dart';
import 'package:fbooks/features/reader/presentation/reader_bookmarks_panel.dart';
import 'package:fbooks/features/reader/presentation/reader_search_panel.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_highlight.dart';
import 'package:fbooks/features/reader/presentation/epub_original_images.dart';
import 'package:fbooks/features/reader/presentation/epub_original_viewport.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/epub_fixed_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';

const _viewType = 'fbooks/epub-original';

bool get originalPlatformSupported =>
    !kIsWeb &&
    const {
      TargetPlatform.iOS,
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
      TargetPlatform.android,
    }.contains(defaultTargetPlatform);

bool supportsOriginalView(FlowReadingSession session) =>
    originalPlatformSupported &&
    session is FlowAnnotationEvidenceReadingSession &&
    (session as FlowAnnotationEvidenceReadingSession)
            .annotationSourceIdentity
            ?.scope ==
        'original-file';

bool preferOriginalChapter(
  TextReadingPreferences preferences,
  FlowChapter chapter,
) {
  final key = chapter.sourceKey;
  if (key == null || !(key.startsWith('epub:') || key.startsWith('mobi:'))) return false;
  switch (preferences.epubEngine) {
    case EpubEngine.standard:
      return false;
    case EpubEngine.original:
      return true;
    case EpubEngine.automatic:
      if (chapter.requiresSpatialLayout ||
          chapter.layoutFeatures.contains(FlowLayoutFeature.fixedLayout)) {
        return true;
      }
      if (chapter.layoutFeatures.contains(FlowLayoutFeature.verticalWriting)) {
        return preferences.epubWritingMode != EpubWritingMode.horizontal &&
            VerticalTextPreview.parse(chapter) == null;
      }
      // 旧章节可能已把同段图片拆成独立块，不能仅凭相邻文字推断原位置。
      var hasInlineImage = false;
      bool needsOriginal(List<FlowInline> spans) {
        var missing = false;
        for (final span in spans) {
          if (!span.isImage) continue;
          hasInlineImage = true;
          if (span.imageBytes == null) missing = true;
        }
        return missing && spans.any((run) => run.plainText.trim().isNotEmpty);
      }

      bool requiresLayout(FlowBlock block) =>
          needsOriginal(block.inlines) ||
          block.children.any(requiresLayout);
      final unsupported = chapter.blocks.isEmpty
          ? needsOriginal(chapter.inlines)
          : chapter.blocks.any(requiresLayout);
      return unsupported || (chapter.hasMixedImages && !hasInlineImage);
  }
}

/// 只有整章原文核对成功后才允许自动返回阅读位置。
class EpubOriginalPage extends StatefulWidget {
  const EpubOriginalPage({
    super.key,
    required this.session,
    required this.initialChapter,
    this.onSpeech,
    this.onOverlay,
    this.initialPosition,
    required this.open,
    this.onAnnotate,
    this.onAnnotations,
    this.onEdit,
    this.onContents,
    this.search,
    this.highlights = const [],
  });

  final FlowReadingSession session;
  final int initialChapter;
  final ValueChanged<TextOffsetLocator?>? onSpeech;
  final VoidCallback? onOverlay;
  final TextOffsetLocator? initialPosition;
  final OpenEpubOriginal open;
  final Future<void> Function(ReadingLocator, String, bool)? onAnnotate;
  final Future<void> Function(ValueChanged<ReadingLocator>)? onAnnotations;
  final Future<void> Function(ResolvedReadingHighlight)? onEdit;
  final Future<void> Function(int, ValueChanged<FlowTableOfContentsEntry>)?
  onContents;
  final ReaderSearchController? search;
  final List<ReadingHighlight> highlights;

  @override
  State<EpubOriginalPage> createState() => EpubOriginalPageState();
}

class EpubOriginalPageState extends State<EpubOriginalPage> {
  late int _chapter = widget.initialChapter;
  int _attempt = 0;
  bool _failed = false;
  bool _closing = false;
  GlobalKey<_OriginalChapterState> _key = GlobalKey();
  bool _mapped = false;

  bool _preferPages = false;
  bool _paged = false;
  bool _turning = false;
  bool _startAtEnd = false;

  Future<void> _page(OriginalPageAction action) async {
    final state = _key.currentState;
    if (_turning || _closing || _failed || state == null || !state.canPage) {
      return;
    }
    _turning = true;
    final result = await state.page(action);
    if (!mounted || state != _key.currentState || _failed || _closing) return;
    _turning = false;
    switch (result) {
      case OriginalPageResult.applied:
        if (action == OriginalPageAction.paginate ||
            action == OriginalPageAction.scroll) {
          setState(
            () => _preferPages = _paged = action == OriginalPageAction.paginate,
          );
          if (_paged && _startAtEnd) {
            _startAtEnd = false;
            await _page(OriginalPageAction.last);
          }
        }
      case OriginalPageResult.boundary:
        final back = action == OriginalPageAction.previous;
        final index = _chapter + (back ? -1 : 1);
        if (index >= 0 && index < widget.session.document.chapters.length) {
          _show(index, fromContents: true, startAtEnd: back);
        }
      case OriginalPageResult.unavailable:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).unavailable)),
        );
    }
  }

  Future<void> _close() async {
    if (_closing) return;
    _closing = true;
    final attempt = _attempt;
    final result = _failed
        ? null
        : await _key.currentState?.position(
            // 目录、无锚点链接或跨章翻页也能重新进入入口章。
            jumped: _jump != null || _fromContents,
          );
    if (!mounted) return;
    _closing = false;
    if (attempt == _attempt && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pop(context, _failed ? null : result);
    }
  }

  bool _annotating = false;
  TextOffsetLocator? _jump;
  bool _fromContents = false;

  void _unavailable() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppLocalizations.of(context).selectionPositionUnavailable,
        ),
      ),
    );
  }

  final _dictionary = FlowDictionary();

  Future<void> _speech() async {
    final attempt = _attempt;
    final current = await _key.currentState?.position(bookmark: true);
    if (mounted &&
        !_closing &&
        attempt == _attempt &&
        ModalRoute.of(context)?.isCurrent == true) {
      widget.onSpeech?.call(current);
    }
  }

  bool _matchesChapter(TextOffsetLocator target) {
    final chapters = widget.session.document.chapters;
    final range = target.textRange;
    return range != null &&
        target.chapterIndex >= 0 &&
        target.chapterIndex < chapters.length &&
        chapters[target.chapterIndex].sourceKey == range.chapterKey &&
        (target.chapterId == null || target.chapterId == range.chapterKey);
  }

  // 播放器可能盖在阅读页上，跟随时不关闭播放器，也不打断批注编辑。
  void followPlayback(TextOffsetLocator target) {
    if (_closing || _annotating || !_matchesChapter(target)) return;
    if (target.chapterIndex != _chapter) {
      _show(target.chapterIndex, jump: target);
    } else if (_mapped) {
      unawaited(_key.currentState?.seek(target));
    } else if (!_failed) {
      setState(() => _jump = target);
    }
  }

  Future<void> _bookmarks() async {
    final attempt = _attempt;
    final current = await _key.currentState?.position(bookmark: true);
    if (!mounted ||
        _closing ||
        attempt != _attempt ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final document = widget.session.document;
    final chapter = _chapter;
    await showReaderBookmarks(
      context,
      publicationId: document.publicationId,
      currentLocator: () => current,
      defaultName: () => document.chapters[chapter].title,
      onSelected: _select,
    );
  }

  OriginalTheme _theme = OriginalTheme.book;
  int _fontScale = 100;
  bool _fitWidth = false;

  Future<void> _fitFixed(bool width) async {
    final current = _key.currentState;
    if (current == null || !current.canZoom) return;
    if (await current.fitFixed(width) &&
        mounted &&
        current == _key.currentState) {
      setState(() => _fitWidth = width);
    }
  }

  Future<void> _chooseStyle<T extends Object>(
    String title,
    T current,
    Map<T, String> options,
    Future<bool> Function(_OriginalChapterState, T) apply,
    ValueChanged<T> remember,
  ) async {
    final state = _key.currentState;
    if (state == null || !state.canStyle) return;
    final selected = await showDialog<T>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(title),
        children: [
          for (final option in options.entries)
            ListTile(
              selected: option.key == current,
              trailing: option.key == current ? const Icon(Icons.check) : null,
              title: Text(option.value),
              onTap: () => Navigator.pop(context, option.key),
            ),
        ],
      ),
    );
    if (selected == null ||
        selected == current ||
        !mounted ||
        state != _key.currentState) {
      return;
    }
    if (await apply(state, selected) && mounted && state == _key.currentState) {
      remember(selected);
    }
  }

  Future<void> _chooseTheme() {
    final strings = AppLocalizations.of(context);
    return _chooseStyle(
      strings.readerBackground,
      _theme,
      {
        OriginalTheme.book: strings.epubBookColors,
        OriginalTheme.light: strings.light,
        OriginalTheme.gray: strings.readerBackgroundGray,
        OriginalTheme.sepia: strings.readerBackgroundSepia,
        OriginalTheme.dark: strings.dark,
      },
      (state, theme) => state.applyTheme(theme),
      (theme) => _theme = theme,
    );
  }

  Future<void> _chooseFontScale() => _chooseStyle(
    AppLocalizations.of(context).textSize,
    _fontScale,
    {
      for (final scale in [80, 100, 110, 125, 150, 175, 200]) scale: '$scale%',
    },
    (state, scale) => state.applyFontScale(scale),
    (scale) => _fontScale = scale,
  );

  final _media = EpubMediaDialog();

  @override
  void dispose() {
    _media.close();
    super.dispose();
  }

  int _linkRequest = 0;

  Future<void> _contents(FlowTableOfContentsEntry entry) => _follow(
    FlowLinkTarget(chapterIndex: entry.chapterIndex, anchor: entry.anchor),
    previewNote: false,
  );

  Future<void> _follow(FlowLinkTarget target, {bool previewNote = true}) async {
    if (!mounted || _closing) return;
    final attempt = _attempt;
    if (target.mediaIndex case final index?) {
      final source = _key.currentState?._source;
      if (source is EpubChapterMedia) {
        await _media.show(
          context,
          widget.session,
          _chapter,
          source: source as EpubChapterMedia,
          index: index,
        );
      }
      return;
    }
    final request = ++_linkRequest;
    if (target.chapterIndex < 0 ||
        target.chapterIndex >= widget.session.document.chapters.length) {
      _unavailable();
      return;
    }
    if (target.anchor?.isNotEmpty != true && !target.isFootnote) {
      _show(target.chapterIndex, fromContents: true);
      return;
    }
    FlowLinkContent? content;
    try {
      content = await resolveFlowLink(widget.session, target);
    } on Exception {
      // 锚点无法核对时不猜测章内位置。
    } on StateError {
      return;
    }
    if (!mounted ||
        _closing ||
        attempt != _attempt ||
        request != _linkRequest ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    if (content == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).readingLinkUnavailable),
        ),
      );
      return;
    }
    final destination = content.locator;
    final note = content.footnote;
    if (previewNote && note != null) {
      await showDialog<void>(
        context: context,
        builder: (_) => FlowFootnoteDialog(
          footnote: note,
          onLinkSelected: _follow,
          onShowInText: () => _select(destination),
        ),
      );
    } else {
      await _select(destination);
    }
  }

  Future<void> _useSelection({
    bool withNote = false,
    bool lookup = false,
  }) async {
    final state = _key.currentState;
    if (state == null || _annotating || _closing) return;
    _annotating = true;
    try {
      final selected = await state.selection();
      if (!mounted ||
          state != _key.currentState ||
          _closing ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      if (selected == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).epubSelectText)),
        );
        return;
      }
      if (lookup) {
        await _dictionary.lookup(
          context,
          selected.quote,
          () => state == _key.currentState,
        );
      } else {
        await widget.onAnnotate!(selected.locator, selected.quote, withNote);
      }
    } finally {
      _annotating = false;
    }
  }

  Future<void> _select(ReadingLocator locator) async {
    final target = locator.textSegments.firstOrNull;
    if (!mounted || _closing || target == null) return;
    final state = _key.currentState;
    if (!_matchesChapter(target)) {
      _unavailable();
      return;
    }
    if (target.chapterIndex != _chapter) {
      _show(target.chapterIndex, jump: target);
    } else if (await state?.seek(target) != true &&
        mounted &&
        state == _key.currentState) {
      _unavailable();
    }
  }

  void _show(
    int index, {
    TextOffsetLocator? jump,
    bool fromContents = false,
    bool startAtEnd = false,
  }) => setState(() {
    _fromContents = fromContents;
    _startAtEnd = startAtEnd;
    _paged = false;
    _turning = false;
    _jump = jump;
    _media.close();
    _chapter = index;
    _attempt++;
    _key = GlobalKey();
    _mapped = false;
    _failed = false;
  });

  Future<void> _edit(List<ResolvedReadingHighlight> hits) async {
    if (_annotating || _closing || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    if (hits.length > 1) {
      await widget.onAnnotations?.call(_select);
      return;
    }
    if (hits.isEmpty) return;
    _annotating = true;
    try {
      await widget.onEdit?.call(hits.single);
    } finally {
      _annotating = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final chapters = widget.session.document.chapters;
    final attempt = _attempt;
    final chapter = _chapter;
    final current = _failed ? null : _key.currentState;
    final canStyle = current?.canStyle == true;
    final canZoom = current?.canZoom == true;
    final hasImages = current?.images != null;
    return PopScope<TextOffsetLocator>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) unawaited(_close());
      },
      child: Scaffold(
        appBar: AppBar(
          leading: CloseButton(onPressed: _close),
          actions: [
            if (widget.onAnnotations != null)
              IconButton(
                tooltip: strings.annotations,
                onPressed: () => widget.onAnnotations!(_select),
                icon: const Icon(Icons.edit_note),
              ),
            if (widget.onContents != null || canStyle || canZoom || hasImages)
              PopupMenuButton<VoidCallback>(
                key: const Key('epub-original-tools'),
                tooltip: strings.readingActions,
                onSelected: (action) => action(),
                itemBuilder: (_) => [
                  if (canZoom) ...[
                    PopupMenuItem(
                      value: () => _fitFixed(!_fitWidth),
                      child: Text(
                        _fitWidth ? strings.pdfFitPage : strings.pdfFitWidth,
                      ),
                    ),
                    PopupMenuItem(
                      value: () => _fitFixed(_fitWidth),
                      child: Text(strings.resetZoom),
                    ),
                  ],
                  if (hasImages)
                    PopupMenuItem(
                      value: () => current?.showImage(0),
                      child: Text(strings.epubImages),
                    ),
                  if (_paged && !_failed) ...[
                    if (chapter > 0)
                      PopupMenuItem(
                        value: () => _show(chapter - 1),
                        child: Text(strings.previousChapter),
                      ),
                    if (chapter + 1 < chapters.length)
                      PopupMenuItem(
                        value: () => _show(chapter + 1),
                        child: Text(strings.nextChapter),
                      ),
                  ],
                  if (current?.canPage == true)
                    PopupMenuItem(
                      value: () => _page(
                        _paged
                            ? OriginalPageAction.scroll
                            : OriginalPageAction.paginate,
                      ),
                      child: Text(
                        _paged ? strings.textScrollMode : strings.textPagedMode,
                      ),
                    ),
                  if (canStyle)
                    PopupMenuItem(
                      value: _chooseFontScale,
                      child: Text(strings.textSize),
                    ),
                  if (canStyle)
                    PopupMenuItem(
                      value: _chooseTheme,
                      child: Text(strings.readerBackground),
                    ),
                  if (widget.onContents != null)
                    PopupMenuItem(
                      value: () => widget.onContents!(chapter, _contents),
                      child: Text(strings.tableOfContents),
                    ),
                  PopupMenuItem(
                    value: _bookmarks,
                    child: Text(strings.bookmarks),
                  ),
                  if (widget.onSpeech != null)
                    PopupMenuItem(
                      value: _speech,
                      child: Text(strings.speechTitle),
                    ),
                  if (widget.onOverlay case final overlay?)
                    PopupMenuItem(
                      value: overlay,
                      child: Text(strings.mediaOverlayTitle),
                    ),
                  if (widget.search case final search?)
                    PopupMenuItem(
                      value: () => showReaderSearch(
                        context,
                        controller: search,
                        onSelected: (hit) => _select(hit.locator),
                      ),
                      child: Text(strings.searchInBook),
                    ),
                ],
              ),
            if (!_failed && chapter != widget.initialChapter)
              IconButton(
                tooltip: strings.epubOpenChapter,
                onPressed: () => Navigator.pop(
                  context,
                  TextOffsetLocator(chapterIndex: chapter, offset: 0),
                ),
                icon: const Icon(Icons.menu_book),
              ),
          ],
          title: Text(chapters[chapter].title, overflow: TextOverflow.ellipsis),
        ),
        body: SafeArea(
          child: _failed
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(strings.epubOriginalFailed),
                        TextButton(
                          onPressed: () => _show(
                            chapter,
                            jump: _jump,
                            fromContents: _fromContents,
                            startAtEnd: _startAtEnd,
                          ),
                          child: Text(strings.retry),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(strings.epubStandard),
                        ),
                      ],
                    ),
                  ),
                )
              : _OriginalChapter(
                  key: _key,
                  session: widget.session,
                  chapter: chapter,
                  sameChapter: chapter == widget.initialChapter,
                  highlights: widget.highlights,
                  onEdit: _edit,
                  onLink: _follow,
                  initial:
                      _jump ??
                      (!_fromContents && chapter == widget.initialChapter
                          ? widget.initialPosition
                          : null),
                  theme: _theme,
                  fontScale: _fontScale,
                  fitWidth: _fitWidth,
                  onTurn: _paged ? _page : null,
                  onReady: () {
                    if (!mounted || attempt != _attempt) return;
                    setState(() {});
                    if (_preferPages) {
                      unawaited(_page(OriginalPageAction.paginate));
                    }
                  },
                  onUnmapped: () {
                    if (mounted && attempt == _attempt && _jump != null) {
                      _unavailable();
                    }
                  },
                  onMapped: () {
                    if (mounted && attempt == _attempt) {
                      setState(() => _mapped = true);
                    }
                  },
                  open: (cancelled) =>
                      widget.open(widget.session, chapter, cancelled),
                  onFailure: () {
                    if (mounted && attempt == _attempt) {
                      setState(() => _failed = true);
                    }
                  },
                ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 两种提示可能换行不同，切换时不能改变已核对的 WebView 视口。
              IndexedStack(
                index: _mapped && !_failed ? 1 : 0,
                alignment: Alignment.center,
                children: [
                  for (final message in [
                    strings.epubOriginalPosition,
                    strings.epubOriginalResume,
                  ])
                    Text(
                      message,
                      style: Theme.of(context).textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                ],
              ),
              Row(
                children: [
                  if (_paged && !_failed)
                    IconButton(
                      tooltip: strings.previousPage,
                      onPressed: () => _page(OriginalPageAction.previous),
                      icon: const Icon(Icons.chevron_left),
                    )
                  else
                    IconButton(
                      tooltip: strings.previousChapter,
                      onPressed: chapter == 0 ? null : () => _show(chapter - 1),
                      icon: const Icon(Icons.skip_previous),
                    ),
                  if (_mapped && !_failed && widget.onAnnotate != null)
                    IconButton(
                      tooltip: strings.highlightSelection,
                      onPressed: () => _useSelection(),
                      icon: const Icon(Icons.highlight),
                    ),
                  if (_mapped &&
                      !_failed &&
                      _dictionary.supported)
                    IconButton(
                      tooltip: strings.lookupSelection,
                      onPressed: () => _useSelection(lookup: true),
                      icon: const Icon(Icons.menu_book_outlined),
                    ),
                  Expanded(
                    child: Text(
                      strings.chapterProgress(chapter + 1, chapters.length),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  if (_mapped && !_failed && widget.onAnnotate != null)
                    IconButton(
                      tooltip: strings.addNote,
                      onPressed: () => _useSelection(withNote: true),
                      icon: const Icon(Icons.note_add_outlined),
                    ),
                  if (_paged && !_failed)
                    IconButton(
                      tooltip: strings.nextPage,
                      onPressed: () => _page(OriginalPageAction.next),
                      icon: const Icon(Icons.chevron_right),
                    )
                  else
                    IconButton(
                      tooltip: strings.nextChapter,
                      onPressed: chapter + 1 == chapters.length
                          ? null
                          : () => _show(chapter + 1),
                      icon: const Icon(Icons.skip_next),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OriginalChapter extends StatefulWidget {
  const _OriginalChapter({
    super.key,
    required this.open,
    required this.onFailure,
    required this.session,
    required this.chapter,
    required this.sameChapter,
    required this.initial,
    required this.onMapped,
    required this.theme,
    required this.fontScale,
    required this.fitWidth,
    required this.onTurn,
    required this.onReady,
    required this.onUnmapped,
    required this.highlights,
    required this.onEdit,
    required this.onLink,
  });
  final Future<EpubOriginal> Function(bool Function() cancelled) open;
  final VoidCallback onFailure;
  final FlowReadingSession session;
  final int chapter;
  final bool sameChapter;
  final TextOffsetLocator? initial;
  final VoidCallback onMapped;
  final OriginalTheme theme;
  final int fontScale;
  final bool fitWidth;
  final ValueChanged<OriginalPageAction>? onTurn;
  final VoidCallback onReady;
  final VoidCallback onUnmapped;
  final ValueChanged<FlowLinkTarget> onLink;
  final ValueChanged<List<ResolvedReadingHighlight>> onEdit;
  final List<ReadingHighlight> highlights;

  @override
  State<_OriginalChapter> createState() => _OriginalChapterState();
}

class _OriginalChapterState extends State<_OriginalChapter> {
  EpubOriginal? _source;
  MethodChannel? _channel;
  bool _ready = false;
  Timer? _deadline;
  EpubOriginalPosition? _position;
  TextOffsetLocator? _pendingSeek;

  bool _horizontal = false;
  bool get canPage => _ready && _position != null && _horizontal;
  Future<OriginalPageResult> page(OriginalPageAction action) =>
      changeOriginalPage(_channel!, action);

  bool get canStyle => _ready && _canMeasure;

  Size? _fixedSize;
  bool get canZoom => _ready && _fixedSize != null;

  Future<bool> fitFixed(bool width) => _applyStyle(
    (channel) =>
        fitOriginalPage(channel, _fixedSize!, context.size!, fitWidth: width),
  );

  Future<void> _prepareFixed(MethodChannel channel) async {
    try {
      final size = await readFixedViewport(channel);
      if (!mounted || size == null) return;
      if (await fitOriginalPage(
        channel,
        size,
        context.size!,
        fitWidth: widget.fitWidth,
      )) {
        _fixedSize = size;
      }
    } on Exception {
      // 旧宿主或无效视口仍可使用原生缩放。
    }
  }

  bool _resizeFixed(SizeChangedLayoutNotification notification) {
    if (canZoom) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && canZoom) unawaited(fitFixed(widget.fitWidth));
      });
    }
    return false;
  }

  EpubChapterImages? get images {
    final source = _source;
    if (!_ready || source is! EpubChapterImages) return null;
    final images = source as EpubChapterImages;
    return images.imageCount > 0 ? images : null;
  }

  MaterialPageRoute<void>? _preview;
  Future<void> showImage(int index) async {
    if (!mounted ||
        _preview != null ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final source = images;
    if (source == null || index < 0 || index >= source.imageCount) return;
    final route = MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => EpubOriginalImages(source: source, index: index),
    );
    _preview = route;
    try {
      await Navigator.of(context).push(route);
    } finally {
      _preview = null;
    }
  }

  Future<bool> applyTheme(OriginalTheme theme) =>
      _applyStyle((channel) => applyOriginalTheme(channel, theme));

  Future<bool> applyFontScale(int percent) => _applyStyle((channel) async {
    // 首次载入时由 _preparePosition 恢复位置。阅读中换字号则锚定当前原文。
    final before = _ready && widget.onTurn == null
        ? await readOriginalViewport(channel)
        : null;
    if (!mounted || !await applyOriginalFontScale(channel, percent)) {
      return false;
    }
    if (mounted && before != null && before.scroll != (0, 0)) {
      await readOriginalViewport(channel, seek: before.start);
    }
    return true;
  });

  Future<bool> _applyStyle(Future<bool> Function(MethodChannel) apply) async {
    try {
      if (await apply(_channel!)) return true;
    } on Exception {
      // 宿主缺少脚本或章节已关闭时仍可继续阅读。
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).unavailable)),
      );
    }
    return false;
  }

  bool get _canMeasure {
    final session = widget.session;
    return !_source!.fixed &&
        (session is! FlowChapterWindowReader ||
            (session as FlowChapterWindowReader).chapterWindows(
                  widget.chapter,
                ) ==
                null);
  }

  Future<void> _preparePosition(MethodChannel channel) async {
    final reading = widget.session;
    final chapter = widget.chapter;
    if (!_canMeasure) return;
    try {
      final view = await readOriginalViewport(channel);
      if (!mounted || view == null) return;
      final content = await reading.loadChapter(chapter);
      if (!mounted ||
          content.index != chapter ||
          content.sourceKey != reading.document.chapters[chapter].sourceKey) {
        return;
      }
      final source = _source;
      EpubOriginalPosition? matchView(OriginalViewport current) =>
          source is Kf8Preview
              ? source.matchPosition(content, current)
              : EpubOriginalPosition.match(content, current);
      var match = matchView(view);
      if (match == null) return;
      final initial = widget.initial;
      final seek = match.restore(initial);
      // KF8 首标题不计入 DOM 坐标，已核对的章首可直接保留初始视口。
      if (initial != null && initial.textRange != null && seek == null &&
          (source is! Kf8Preview ||
              initial.textRange!.start != 0 ||
              !match.matchesLocator(initial))) {
        return;
      }
      if (seek != null && (seek > 0 || source is Kf8Preview)) {
        final restored = await _seekViewport(channel, match, initial!, seek);
        if (restored == null) return;
        match = matchView(restored);
      }
      _horizontal = !content.layoutFeatures.contains(
        FlowLayoutFeature.verticalWriting,
      );
      _position = match;
      if (match != null) {
        widget.onMapped();
        // 合成首帧期间可能已播放到下一句，完成定位后追到最新范围。
        if (!identical(initial, widget.initial)) _pendingSeek = widget.initial;
      }
    } on StateError {
      // 切换版本或关闭会话时，读取可能已失效。
    } on Exception {
      // 定位是可选能力，不能阻断原版显示。
    }
  }

  Future<({TextOffsetLocator locator, String quote})?> selection() async {
    final match = _position;
    final channel = _channel;
    if (!_ready || match == null || channel == null) return null;
    try {
      final selected = await readOriginalSelection(channel);
      if (!mounted || selected == null) return null;
      return match.selection(selected.body, selected.start, selected.end);
    } on Exception {
      return null;
    }
  }

  // 首次恢复、同章跳转和朗读跟随共用相同的落点校验。
  Future<OriginalViewport?> _seekViewport(
    MethodChannel channel,
    EpubOriginalPosition match,
    TextOffsetLocator target,
    int offset,
  ) async {
    final source = _source;
    final moved = await readOriginalViewport(channel, seek: offset);
    if (!mounted || moved == null || !match.matchesBody(moved.body)) return null;
    if (source is! Kf8Preview) return moved;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return null;
    final current = await readOriginalViewport(channel);
    if (!mounted || current == null) return null;
    try {
      source.offsets!.verifySeek(
        target: target.textRange!.start,
        moved: moved,
        reread: current,
      );
      return current;
    } on StateError {
      return null;
    }
  }

  Future<bool> seek(TextOffsetLocator target) async {
    final match = _position;
    final channel = _channel;
    if (!_ready || match == null || channel == null) return false;
    final offset = match.restore(target);
    if (offset == null) return false;
    try {
      return await _seekViewport(channel, match, target, offset) != null;
    } on Exception {
      return false;
    }
  }

  @override
  void didUpdateWidget(_OriginalChapter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.highlights, widget.highlights)) {
      unawaited(_paintHighlights());
    }
  }

  bool _hasHighlights = false;
  List<ReadingHighlight>? _paintedItems;
  bool _warned = false;
  Future<void> _paintHighlights() async {
    final match = _position;
    final channel = _channel;
    if (!_ready || match == null || channel == null) return;
    final items = widget.highlights;
    _paintedItems = null;
    final ranges = match.highlights(items);
    if (ranges.isEmpty && !_hasHighlights) return;
    _hasHighlights = ranges.isNotEmpty;
    try {
      if (await paintOriginalHighlights(channel, ranges)) {
        if (mounted && identical(items, widget.highlights)) {
          _paintedItems = items;
        }
        return;
      }
    } on Exception {
      // 旧版 WebView 仍可在批注面板中修改笔记。
    }
    if (!mounted || !identical(items, widget.highlights) || _warned) return;
    _warned = true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).epubHighlightsUnavailable),
      ),
    );
  }

  PointerDownEvent? _down;
  PointerDownEvent? _swipe;
  PointerUpEvent? _firstTap;
  int? _gripPointer;
  PointerMoveEvent? _pendingMove;
  bool _sendingGrip = false;

  // 网页可能收不到系统选区手柄的移动。仅命中端点后才转发位移，
  // 等待 WebKit 回应期间只留最新位置，抬手和取消则始终按顺序送达。
  Future<void> _sendGrip(String phase, PointerEvent event) async {
    final pointer = event.pointer;
    final position = event.localPosition;
    if (phase == 'start' || phase == 'move') {
      _sendingGrip = true;
    } else {
      _gripPointer = null;
      _pendingMove = null;
    }
    var active = false;
    try {
      active =
          await _channel?.invokeMethod<bool>('fixedGrip', [
            phase,
            position.dx,
            position.dy,
          ]) ??
          false;
    } on PlatformException {
      // 转屏或退出时宿主可能已经销毁。
    }
    if (!mounted || _gripPointer != pointer) return;
    _sendingGrip = false;
    final pending = _pendingMove;
    _pendingMove = null;
    if (!active) {
      _gripPointer = null;
    } else if (pending != null) {
      unawaited(_sendGrip('move', pending));
    }
  }

  void _finishPointer(PointerUpEvent event) {
    if (_gripPointer == event.pointer) unawaited(_sendGrip('end', event));
    final start = _swipe;
    _swipe = null;
    if (start != null &&
        start.pointer == event.pointer &&
        event.timeStamp - start.timeStamp < const Duration(milliseconds: 500)) {
      final delta = event.position - start.position;
      if (delta.dx.abs() > 48 && delta.dx.abs() > 2 * delta.dy.abs()) {
        _down = null;
        widget.onTurn?.call(
          delta.dx < 0 ? OriginalPageAction.next : OriginalPageAction.previous,
        );
        return;
      }
    }
    _up(event);
  }

  void _up(PointerUpEvent event) {
    final down = _down;
    _down = null;
    final previous = _firstTap;
    _firstTap = null;
    if (down == null ||
        event.pointer != down.pointer ||
        event.timeStamp - down.timeStamp > const Duration(milliseconds: 350) ||
        (event.localPosition - down.localPosition).distance > 8) {
      return;
    }
    final size = context.size;
    if (size == null || size.isEmpty) return;
    // 放大后的 WKWebView 可能只上报一次网页触摸。使用外层完整的触点序列，
    // 不参加手势竞争，让链接和选区菜单仍由原版页响应。
    if (canZoom && defaultTargetPlatform == TargetPlatform.iOS) {
      if (previous != null &&
          event.timeStamp - previous.timeStamp < kDoubleTapTimeout &&
          (event.localPosition - previous.localPosition).distance < 40) {
        unawaited(_fixedDoubleTap(event.localPosition));
      } else {
        _firstTap = event;
      }
      return;
    }
    unawaited(
      _hit(
        event.localPosition.dx / size.width,
        event.localPosition.dy / size.height,
      ),
    );
  }

  Future<void> _fixedDoubleTap(Offset position) async {
    try {
      await _channel?.invokeMethod<bool>('fixedDoubleTap', [
        position.dx,
        position.dy,
      ]);
    } on PlatformException {
      // 转屏或退出后宿主可能已经销毁。
    }
  }

  Future<void> _hit(double x, double y) async {
    final match = _position;
    final channel = _channel;
    final items = _paintedItems;
    if (channel == null || !canStyle || (!_hasHighlights && images == null)) {
      return;
    }
    try {
      final hits = await readOriginalHits(channel, x, y, onImage: showImage);
      if (!mounted ||
          hits.isEmpty ||
          items == null ||
          match == null ||
          !identical(items, widget.highlights)) {
        return;
      }
      final edits = match.matchingHighlights(items, hits).toList();
      if (edits.isNotEmpty) widget.onEdit(edits);
    } on Exception {
      // 平台视图已关闭时丢弃点击。
    }
  }

  Future<TextOffsetLocator?> position({
    bool bookmark = false,
    bool jumped = false,
  }) async {
    final match = _position;
    final channel = _channel;
    if (!_ready || match == null || channel == null) return null;
    try {
      final view = await readOriginalViewport(channel);
      if (!mounted || view == null) return null;
      final result = bookmark
          ? match.visiblePosition(view)
          : match.resume(view, sameChapter: widget.sameChapter, jumped: jumped);
      if (_source is! Kf8Preview || result == null) return result;
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return null;
      final next = await readOriginalViewport(channel);
      return mounted && next != null && next.start == view.start &&
              next.size == view.size && match.matchesBody(next.body)
          ? result
          : null;
    } on Exception {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _deadline = Timer(const Duration(seconds: 15), _fail);
    unawaited(_open());
  }

  void _fail() {
    if (mounted) widget.onFailure();
  }

  Future<void> _open() async {
    try {
      final source = await widget.open(() => !mounted);
      // 全屏转场会改变 WebKit 视口高度，首次恢复和下一帧复核需要相同的尺寸。
      if (mounted &&
          !source.fixed &&
          (defaultTargetPlatform == TargetPlatform.iOS ||
              defaultTargetPlatform == TargetPlatform.macOS)) {
        final animation = ModalRoute.of(context)?.animation;
        while (mounted && animation?.status == AnimationStatus.forward) {
          await WidgetsBinding.instance.endOfFrame;
        }
      }
      if (!mounted) {
        await source.close();
        return;
      }
      setState(() => _source = source);
    } catch (_) {
      _fail();
    }
  }

  void _created(int id) => unawaited(_connect(MethodChannel('$_viewType/$id')));

  Future<void> _connect(MethodChannel channel) async {
    if (!mounted) return;
    final source = _source!;
    _channel = channel;
    channel.setMethodCallHandler((call) async {
      if (!mounted || channel != _channel) return null;
      switch (call.method) {
        case 'navigate':
          if (!_ready || call.arguments is! String) return null;
          final id = desktopLinkId(source.location, call.arguments as String);
          final target = id == null ? null : source.linkAt(id);
          if (target != null) widget.onLink(target);
        case 'link':
          if (!_ready) return null;
          if (call.arguments case final int id) {
            final target = source.linkAt(id);
            if (target != null) widget.onLink(target);
          }
        case 'tap':
          if (call.arguments case [num x, num y]) {
            unawaited(_hit(x.toDouble(), y.toDouble()));
          }
        case 'read':
          final uri = Uri.tryParse(call.arguments as String);
          if (uri == null) return null;
          final result = await source.read(uri);
          if (channel is DesktopOriginalChannel && mounted &&
              result == null && uri == source.location && channel == _channel) {
            _fail();
          }
          if (!mounted || result == null || channel != _channel) return null;
          return {'type': result.mimeType, 'bytes': result.bytes};
        case 'ready':
          if (_ready) return null;
          if (source.fixed) {
            await _prepareFixed(channel);
            if (!mounted) return null;
          }
          if (_canMeasure && widget.theme != OriginalTheme.book) {
            await applyTheme(widget.theme);
            if (!mounted) return null;
          }
          if (_canMeasure && widget.fontScale != 100) {
            await applyFontScale(widget.fontScale);
            if (!mounted) return null;
          }
          await _preparePosition(channel);
          if (!mounted) return null;
          _deadline?.cancel();
          setState(() => _ready = true);
          widget.onReady();
          if (_position == null) widget.onUnmapped();
          if (_pendingSeek case final target?) {
            _pendingSeek = null;
            unawaited(seek(target));
          }
          unawaited(_paintHighlights());
        case 'failed':
          _fail();
      }
      return null;
    });
    try {
      final opened = await channel.invokeMethod<bool>('open', {
        'url': source.location.toString(),
        'fixed': source.fixed,
        'measure': _canMeasure,
      });
      if (opened != true) _fail();
    } on Exception {
      _fail();
    }
  }

  Future<void> _closeChannel(MethodChannel channel) async {
    channel.setMethodCallHandler(null);
    try {
      await channel.invokeMethod<void>('close');
    } on PlatformException {
      // 宿主销毁与路由关闭可能同时发生。
    } on MissingPluginException {
      // 原生视图可能已经先于路由销毁。
    }
  }

  @override
  void dispose() {
    _deadline?.cancel();
    final preview = _preview;
    if (preview != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (preview.isActive) preview.navigator?.removeRoute(preview);
      });
    }
    if (_channel case final channel?) unawaited(_closeChannel(channel));
    unawaited(_source?.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewport = _viewport();
    if (_source?.fixed != true) return viewport;
    return NotificationListener<SizeChangedLayoutNotification>(
      onNotification: _resizeFixed,
      child: SizeChangedLayoutNotifier(child: viewport),
    );
  }

  Widget _viewport() => Listener(
    onPointerDown: (event) {
      if (canZoom && defaultTargetPlatform == TargetPlatform.iOS) {
        if (_gripPointer != null) {
          unawaited(_sendGrip('cancel', event));
        } else if (_down == null && event.buttons == 1) {
          _gripPointer = event.pointer;
          unawaited(_sendGrip('start', event));
        }
      }
      if (widget.onTurn != null) {
        _swipe = _swipe == null && event.buttons == 1 ? event : null;
      }
      if (defaultTargetPlatform != TargetPlatform.macOS) {
        _down = _down == null && event.buttons == 1 ? event : null;
      }
    },
    onPointerMove: (event) {
      if (_gripPointer == event.pointer) {
        if (_sendingGrip) {
          _pendingMove = event;
        } else {
          unawaited(_sendGrip('move', event));
        }
      }
      if (_down case final down?
          when (event.position - down.position).distance > 8) {
        _down = null;
      }
    },
    onPointerCancel: (event) {
      if (_gripPointer == event.pointer) unawaited(_sendGrip('cancel', event));
      _down = _swipe = null;
      _firstTap = null;
    },
    onPointerUp: _finishPointer,
    child: Stack(
      fit: StackFit.expand,
      children: [
        if (_source != null)
          switch (defaultTargetPlatform) {
            TargetPlatform.windows || TargetPlatform.linux => DesktopOriginalView(
              onCreated: _connect,
              onFailure: _fail,
            ),
            TargetPlatform.iOS => UiKitView(
              viewType: _viewType,
              onPlatformViewCreated: _created,
            ),
            TargetPlatform.macOS => AppKitView(
              viewType: _viewType,
              onPlatformViewCreated: _created,
            ),
            // 系统选词放大镜从原生窗口采样，纹理合成的 WebView 在部分手机上只显示灰块。
            TargetPlatform.android when _source!.fixed => PlatformViewLink(
              viewType: _viewType,
              surfaceFactory: (context, controller) => AndroidViewSurface(
                controller: controller as AndroidViewController,
                hitTestBehavior: PlatformViewHitTestBehavior.opaque,
                gestureRecognizers: const {},
              ),
              onCreatePlatformView: (params) =>
                  PlatformViewsService.initExpensiveAndroidView(
                      id: params.id,
                      viewType: params.viewType,
                      layoutDirection: Directionality.of(context),
                      onFocus: () => params.onFocusChanged(true),
                    )
                    ..addOnPlatformViewCreatedListener(params.onPlatformViewCreated)
                    ..addOnPlatformViewCreatedListener(_created)
                    ..create(),
            ),
            TargetPlatform.android => AndroidView(
              viewType: _viewType,
              onPlatformViewCreated: _created,
            ),
            _ => const SizedBox.shrink(),
          },
        if (!_ready) const Center(child: CircularProgressIndicator()),
      ],
    ),
  );
}
