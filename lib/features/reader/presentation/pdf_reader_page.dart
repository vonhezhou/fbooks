import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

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

class _PdfReaderPageState extends ConsumerState<PdfReaderPage> {
  final _viewer = PdfViewerController();
  late Future<Publication?> _publication;
  Timer? _pendingSave;
  var _page = 1;
  var _pageCount = 0;
  var _controlsVisible = false;
  Future<List<PdfOutlineNode>>? _outline;
  late ReadingProgressRepository _progressRepository;
  ReadingProgress? _unsavedProgress;
  Future<void> _progressWrites = Future.value();

  @override
  void initState() {
    super.initState();
    _progressRepository = ref.read(readingProgressRepositoryProvider);
    _publication = ref
        .read(publicationRepositoryProvider)
        .findById(widget.publicationId);
  }

  @override
  void didUpdateWidget(covariant PdfReaderPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.publicationId != widget.publicationId) {
      _pendingSave?.cancel();
      unawaited(_flushProgress());
      _outline = null;
      _controlsVisible = false;
      _page = 1;
      _pageCount = 0;
      _publication = ref
          .read(publicationRepositoryProvider)
          .findById(widget.publicationId);
    }
  }

  @override
  void dispose() {
    _pendingSave?.cancel();
    unawaited(_flushProgress());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(readingProgressProvider(widget.publicationId));
    final colors = Theme.of(context).colorScheme;
    final preferenceState = ref.watch(pdfReadingPreferencesProvider);
    final preferences =
        preferenceState.asData?.value ?? const PdfReadingPreferences();
    final background = switch (preferences.background) {
      PdfReaderBackground.gray => colors.surfaceContainerLow,
      PdfReaderBackground.black => const Color(0xFF111111),
      PdfReaderBackground.sepia => const Color(0xFFE9DFC9),
    };
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: background,
      body: CallbackShortcuts(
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
                child: _buildDocument(
                  progress,
                  preferences,
                  background,
                  !preferenceState.hasValue && preferenceState.isLoading,
                ),
              ),
              Align(
                alignment: Alignment.topCenter,
                child: ReaderControlsVisibility(
                  visible: _controlsVisible || _pageCount == 0,
                  visibilityKey: const Key('pdf-reader-toolbar-visibility'),
                  child: ReaderToolbar(
                    title: widget.title,
                    height: MediaQuery.sizeOf(context).width < 600 ? 56 : 64,
                    leadingActions: [
                      IconButton(
                        tooltip: l10n.tableOfContents,
                        onPressed: _pageCount > 0 ? _showContents : null,
                        icon: const Icon(Icons.toc),
                      ),
                    ],
                    progress: _pageCount > 0
                        ? Text('$_page / $_pageCount')
                        : null,
                    actions: [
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
              ReaderEndNotice(visible: _pageCount > 0 && _page == _pageCount),
              if (_pageCount > 0)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: ReaderControlsVisibility(
                    visible: _controlsVisible,
                    visibilityKey: const Key('pdf-reader-progress-visibility'),
                    child: ReaderPageNavigation(
                      currentPage: _page,
                      pageCount: _pageCount,
                      onPageSelected: _goToPage,
                      onPrevious: _page > 1 ? () => _goToPage(_page - 1) : null,
                      onNext: _page < _pageCount
                          ? () => _goToPage(_page + 1)
                          : null,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDocument(
    AsyncValue<ReadingProgress?> progress,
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
      final page = progress.asData?.value?.locator;
      final initialPage = page is PdfPageLocator ? page.pageNumber : 1;
      final viewer = PdfViewer.file(
        filePath,
        key: ValueKey(widget.publicationId),
        controller: _viewer,
        initialPageNumber: initialPage,
        params: PdfViewerParams(
          backgroundColor: background,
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
          layoutPages: preferences.direction == PdfScrollDirection.horizontal
              ? _horizontalLayout
              : null,
          scrollHorizontallyByMouseWheel:
              preferences.direction == PdfScrollDirection.horizontal,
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
                _fitPage(_page, duration: Duration.zero);
              }
            });
          },
          calculateCurrentPageNumber: (viewport, pages, controller) =>
              mostVisiblePdfPage(
                viewport,
                pages,
                currentPage: controller.pageNumber ?? 1,
              ),
          onPageChanged: _savePage,
          onViewerReady: (document, controller) {
            if (!mounted) return;
            setState(() {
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
              }
            });
          },
        ),
      );
      final content = !preferences.invertColors
          ? viewer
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
              child: viewer,
            );
      return ReaderTapRegion(
        key: const Key('pdf-reader-stage-gesture'),
        onTap: () => setState(() => _controlsVisible = !_controlsVisible),
        child: content,
      );
    },
  );

  PdfPageLayout _horizontalLayout(List<PdfPage> pages, PdfViewerParams params) {
    final height =
        pages.fold<double>(0, (height, page) => math.max(height, page.height)) +
        params.margin * 2;
    var x = params.margin;
    final layouts = <Rect>[];
    for (final page in pages) {
      layouts.add(
        Rect.fromLTWH(x, (height - page.height) / 2, page.width, page.height),
      );
      x += page.width + params.margin;
    }
    return PdfPageLayout(pageLayouts: layouts, documentSize: Size(x, height));
  }

  void _resetZoom() => _goToPage(_page);

  void _fitPage(
    int page, {
    Duration duration = const Duration(milliseconds: 200),
  }) {
    if (!_viewer.isReady) return;
    final preferences =
        ref.read(pdfReadingPreferencesProvider).asData?.value ??
        const PdfReadingPreferences();
    final rect = _viewer.layout.pageLayouts[page - 1].inflate(
      preferences.pageGap,
    );
    if (preferences.fit == PdfPageFit.width) {
      final zoom = _viewer.viewSize.width / rect.width;
      final center = Offset(
        rect.center.dx,
        rect.top + _viewer.viewSize.height / zoom / 2,
      );
      unawaited(
        _viewer.goTo(
          _viewer.calcMatrixFor(center, zoom: zoom),
          duration: duration,
        ),
      );
    } else {
      unawaited(
        _viewer.goToArea(
          rect: rect,
          anchor: PdfPageAnchor.all,
          duration: duration,
        ),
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
          return ReaderContentsPanel(
            loading: snapshot.connectionState != ConnectionState.done,
            itemCount: entries.isEmpty ? _pageCount : entries.length,
            itemBuilder: (context, index) {
              final entry = entries.isEmpty ? null : entries[index];
              final page = entry?.$1.dest?.pageNumber ?? index + 1;
              return ListTile(
                key: Key('pdf-toc-$index'),
                contentPadding: EdgeInsets.only(
                  left: 24 + math.min(entry?.$2 ?? 0, 8) * 16.0,
                  right: 24,
                ),
                selected: page == _page,
                title: Text(
                  entry?.$1.title ??
                      AppLocalizations.of(context)
                          .pageProgress(page, _pageCount),
                ),
                trailing: Text('$page'),
                onTap: entry != null && entry.$1.dest == null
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
        onChanged: (previous, next) {
          if (previous.fit != next.fit ||
              previous.direction != next.direction ||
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

  void _goToPage(int page) {
    if (_viewer.isReady && page >= 1 && page <= _pageCount) {
      _fitPage(page);
    }
  }

  void _savePage(int? pageNumber) {
    if (pageNumber == null) return;
    if (mounted) setState(() => _page = pageNumber);
    _pendingSave?.cancel();
    _unsavedProgress = ReadingProgress(
      publicationId: widget.publicationId,
      locator: PdfPageLocator(pageNumber),
      updatedAt: DateTime.now(),
    );
    _pendingSave = Timer(const Duration(milliseconds: 400), _flushProgress);
  }

  Future<void> _flushProgress() {
    final progress = _unsavedProgress;
    _unsavedProgress = null;
    if (progress == null) return _progressWrites;
    _progressWrites = _progressWrites
        .then((_) => _progressRepository.save(progress))
        .catchError((Object error, StackTrace stack) {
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
  const _PdfReadingSettingsPanel({required this.onChanged});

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
        ref.read(pdfReadingPreferencesProvider).asData?.value ??
        const PdfReadingPreferences();
  }

  Future<void> _update(PdfReadingPreferences next) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final previous =
        container.read(pdfReadingPreferencesProvider).asData?.value ??
        _preferences;
    setState(() {
      _saving = true;
      _preferences = next;
    });
    try {
      await container.read(pdfReadingPreferencesRepositoryProvider).save(next);
      container.invalidate(pdfReadingPreferencesProvider);
      await container.read(pdfReadingPreferencesProvider.future);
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
    return Material(
      key: const Key('pdf-reading-settings-surface'),
      color: Theme.of(context).colorScheme.surface,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.readingSettings,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: l10n.closeSettings,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 20),
            DropdownButtonFormField<PdfPageFit>(
              initialValue: _preferences.fit,
              decoration: InputDecoration(labelText: l10n.pdfFit),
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
            const SizedBox(height: 20),
            DropdownButtonFormField<PdfScrollDirection>(
              initialValue: _preferences.direction,
              decoration: InputDecoration(labelText: l10n.pdfScrollDirection),
              items: [
                DropdownMenuItem(
                  value: PdfScrollDirection.vertical,
                  child: Text(l10n.pdfVerticalScroll),
                ),
                DropdownMenuItem(
                  value: PdfScrollDirection.horizontal,
                  child: Text(l10n.pdfHorizontalScroll),
                ),
              ],
              onChanged: _saving
                  ? null
                  : (value) {
                      if (value != null) {
                        _update(_preferences.copyWith(direction: value));
                      }
                    },
            ),
            const SizedBox(height: 20),
            DropdownButtonFormField<PdfReaderBackground>(
              initialValue: _preferences.background,
              decoration: InputDecoration(labelText: l10n.readerBackground),
              items: [
                DropdownMenuItem(
                  value: PdfReaderBackground.gray,
                  child: Text(l10n.readerBackgroundGray),
                ),
                DropdownMenuItem(
                  value: PdfReaderBackground.black,
                  child: Text(l10n.readerBackgroundBlack),
                ),
                DropdownMenuItem(
                  value: PdfReaderBackground.sepia,
                  child: Text(l10n.readerBackgroundSepia),
                ),
              ],
              onChanged: _saving
                  ? null
                  : (value) {
                      if (value != null) {
                        _update(_preferences.copyWith(background: value));
                      }
                    },
            ),
            const SizedBox(height: 20),
            Text(l10n.readerPageGap),
            Slider(
              key: const Key('pdf-page-gap'),
              value: _preferences.pageGap,
              min: 0,
              max: 32,
              divisions: 16,
              label: '${_preferences.pageGap.round()}',
              onChanged: _saving
                  ? null
                  : (value) => setState(
                      () =>
                          _preferences = _preferences.copyWith(pageGap: value),
                    ),
              onChangeEnd: _saving
                  ? null
                  : (value) => _update(_preferences.copyWith(pageGap: value)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.pdfPageShadow),
              value: _preferences.pageShadow,
              onChanged: _saving
                  ? null
                  : (value) =>
                        _update(_preferences.copyWith(pageShadow: value)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.pdfInvertColors),
              value: _preferences.invertColors,
              onChanged: _saving
                  ? null
                  : (value) =>
                        _update(_preferences.copyWith(invertColors: value)),
            ),
          ],
        ),
      ),
    );
  }
}

// 按实际可见面积确定页码，兼容横向排版及同一文档内不同纸张尺寸。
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
