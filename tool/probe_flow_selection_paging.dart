// 独立模拟器的分页／全章选文冒烟入口；只使用合成正文，不接触用户书库。
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/application/reader/flow_chapter_windows.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/reader/presentation/flow_text_selection.dart';
import 'package:fbooks/features/reader/presentation/flow_spread_selection.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/cupertino.dart'
    show cupertinoTextSelectionHandleControls;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';

import 'epub_native_probe_paths.dart';

const _rtl = bool.fromEnvironment('FBOOKS_PAGING_RTL', defaultValue: true);
const _whole = bool.fromEnvironment('FBOOKS_SELECTION_WHOLE');
const _windowed = bool.fromEnvironment('FBOOKS_SELECTION_WINDOWED');
const _scroll = bool.fromEnvironment('FBOOKS_SELECTION_SCROLL');
const _body = bool.fromEnvironment('FBOOKS_SELECTION_BODY');
const _startHandle = bool.fromEnvironment('FBOOKS_SELECTION_START');
const _spread = bool.fromEnvironment('FBOOKS_SELECTION_SPREAD');
const _mixed = bool.fromEnvironment('FBOOKS_SELECTION_MIXED');
const _legacy = bool.fromEnvironment('FBOOKS_PAGING_LEGACY');

class _Windows implements FlowChapterWindowReader {
  _Windows(FlowChapter chapter, {int target = 6000})
    : pieces = partitionFlowChapter(chapter, targetCharacters: target);
  final List<FlowChapterWindow> pieces;
  final reads = <int>[];
  @override
  FlowChapterWindowIndex? chapterWindows(int chapter) => pieces.first.index;
  @override
  Future<FlowChapterWindow> loadWindow(int chapter, int window) async {
    reads.add(window);
    return pieces[window];
  }
}

void _check(bool condition, String message) {
  if (!condition) throw StateError(message);
}

Future<void> _until(bool Function() ready, String message) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (!ready()) {
    _check(DateTime.now().isBefore(deadline), message);
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
}

List<Element> _elements() {
  final result = <Element>[];
  void visit(Element e) {
    result.add(e);
    e.visitChildElements(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildElements(visit);
  return result;
}

void _write(Directory root, String name, Map<String, Object?> value) {
  final staged = File('${root.path}/$name.tmp');
  staged.writeAsStringSync(jsonEncode(value));
  staged.renameSync('${root.path}/$name');
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final root = Directory(
    await isolatedNativeEpubProbePath(
      (await getApplicationSupportDirectory()).path,
      'selection-${_whole
          ? 'whole'
          : _windowed
          ? (_body
                ? (_scroll ? 'window-body-scroll' : 'window-body-paging')
                : _startHandle
                ? (_scroll ? 'window-start-scroll' : 'window-start-paging')
                : (_scroll ? 'window-scroll' : 'window-paging'))
          : 'paging'}${_spread ? '-spread' : ''}${_mixed ? '-mixed' : ''}-${_rtl ? 'rtl' : 'ltr'}-${_legacy ? 'legacy' : 'semantic'}-20261124',
    ),
  );
  await root.create(recursive: true);
  _check(!_body || _windowed, 'Body probe requires windowed chapter');
  _check(
    !_startHandle || (_windowed && !_body && !_whole && !_legacy),
    'Start handle probe requires semantic windowed chapter',
  );
  _check(
    !_spread || (_windowed && !_whole && !_legacy && !_scroll),
    'Spread probe requires semantic windowed paging',
  );
  _check(
    !_mixed || (_windowed && !_whole && !_legacy),
    'Mixed probe requires semantic windowed chapter',
  );
  for (final name in [
    'select-request.json',
    'all-request.json',
    'drag-request.json',
    'menu-request.json',
    'state.json',
    'report.json',
  ]) {
    final file = File('${root.path}/$name');
    if (file.existsSync()) file.deleteSync();
  }
  final lines = List.generate(
    _whole ? 30 : 60,
    (i) => _rtl
        ? 'سطر $i. ${'مرحبا بكم في القراءة العربية الجميلة اليوم نحفظ موضع النص بدقة. ' * 2}'
        : 'Line $i. ${'Reading words preserve their exact source positions. ' * 2}',
  );
  if (_whole) {
    _check(!_legacy, 'Whole probe uses semantic scroll');
    for (var i = 0; i < lines.length; i++) {
      lines[i] = _rtl
          ? 'سطر $i. ${'مرحبا بكم في القراءة العربية. ' * 130}'
          : 'Paragraph $i. ${'Read this text 中文. ' * 250}';
    }
  }
  final ordinarySource =
      '<html><body><div style="margin:0 36px">${lines.map((s) => '<p dir="${_rtl ? 'rtl' : 'ltr'}">$s</p>').join()}</div></body></html>';
  final source = _mixed
      ? '<html><body><div style="margin:0 36px">${List.generate(60, (i) => i.isEven ? '<p dir="rtl">سطر $i. مرحبا بكم في القراءة العربية <span dir="ltr">Reading ABC-$i 123 words.</span> نحفظ موضع النص بدقة.</p>' : '<p dir="ltr">Line $i. Reading words preserve <span dir="rtl">القراءة العربية ١٢٣</span> their exact source positions.</p>').join()}</div></body></html>'
      : ordinarySource;
  final parsed = parseFlowHtml(source);
  final chapter = FlowChapter(
    index: 0,
    title: 'Paging acceptance',
    sourceKey: 'paging:synthetic',
    text: parsed.text,
    blocks: _legacy ? const [] : parsed.blocks,
    transitionalHtml: _legacy ? source : null,
  );
  final index = FlowTextIndex(chapter);
  final windows = _whole || _windowed
      ? _Windows(chapter, target: _windowed ? 400 : 6000)
      : null;
  var fullReads = 0;
  int? initialBandLength;
  int? initialBandStart;
  int? initialBandEnd;
  FlowPagination? pages;
  TextOffsetLocator? position;
  TextRange? annotation;
  String? quote;
  final errors = <String>[];
  FlutterError.onError = (e) => errors.add(e.exceptionAsString());
  final events = <Map<String, Object?>>[];
  final pageSamples = <Map<String, Object?>>[];
  final selectionSamples = <Map<String, Object?>>[];
  final clock = Stopwatch()..start();
  var dragPhase = false;
  int? dragPointer;
  int? pageAtRelease;
  int? bandStartAtPointerRelease;
  int? publishedPageAtRelease;
  int? pageAfterReleaseWait;
  int? publishedPageAfterWait;
  final snapshots = FlowPageSnapshotController();
  int? releaseMs;
  int? readsAtPointerRelease;
  int? readingSourceAtRelease;
  int? readingSourceAfterWait;
  int? readsAfterWait;
  Map<String, Object?>? selectedAtPointerRelease;
  Map<String, Object?> Function()? captureSelection;
  Map<String, Object?>? initial;
  Map<String, Object?>? lastSelected;
  final retainedSnapshotSamples = <Map<String, Object?>>[];
  var fixedStartStayed = true;
  final fixedEndpointViolations = <Map<String, Object?>>[];
  final emptyRangeAnchorSamples = <Map<String, Object?>>[];
  void observe(PointerEvent event) {
    if (!(dragPhase && event is PointerMoveEvent) &&
        event is! PointerDownEvent &&
        event is! PointerUpEvent &&
        event is! PointerCancelEvent) {
      return;
    }
    events.add({
      'ms': clock.elapsedMilliseconds,
      'type': event.runtimeType.toString(),
      'pointer': event.pointer,
      'kind': event.kind.name,
      'x': event.position.dx,
      'y': event.position.dy,
      'selection': lastSelected,
    });
    if (dragPhase && dragPointer == null && event is PointerDownEvent) {
      dragPointer = event.pointer;
    }
    if (_body && dragPointer == null && event is PointerDownEvent) {
      dragPointer = event.pointer;
    }
    if (event.pointer == dragPointer &&
        (event is PointerUpEvent || event is PointerCancelEvent)) {
      pageAtRelease = snapshots.currentPageIndex;
      if (_windowed) {
        bandStartAtPointerRelease =
            (_elements()
                        .firstWhere((e) => e.widget is FlowChapterRenderer)
                        .widget
                    as FlowChapterRenderer)
                .windowTextIndex!
                .start;
      }
      publishedPageAtRelease = pages!.pageIndex;
      releaseMs = clock.elapsedMilliseconds;
      readsAtPointerRelease = windows?.reads.length;
      readingSourceAtRelease = position?.textRange?.start;
      selectedAtPointerRelease = captureSelection?.call();
    }
  }

  void receivePagination(FlowPagination value) {
    pages = value;
    if (pageSamples.isEmpty || pageSamples.last['page'] != value.pageIndex) {
      pageSamples.add({
        'ms': clock.elapsedMilliseconds,
        'page': value.pageIndex,
        'logicalPage': snapshots.currentPageIndex,
        'readingSource': position?.textRange?.start,
      });
    }
  }

  GestureBinding.instance.pointerRouter.addGlobalRoute(observe);
  Widget app(TextOffsetLocator initialPosition, {Key? key}) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: SafeArea(
        child: _whole || _windowed
            ? FlowWindowChapterView(
                key: key,
                reader: windows!,
                snapshotController: snapshots,
                windows: windows.chapterWindows(0)!,
                loadChapter: () async {
                  fullReads++;
                  return chapter;
                },
                initialPosition: initialPosition,
                preferences: TextReadingPreferences(
                  doublePage: _spread,
                  mode: _whole || _scroll
                      ? TextReadingMode.scroll
                      : TextReadingMode.paged,
                  lineHeight: _windowed ? 1.5 : 1.7,
                  topPadding: _windowed ? 24 : 16,
                  bottomPadding: _windowed ? 24 : 8,
                  direction: _rtl
                      ? FlowReadingDirection.rightToLeft
                      : FlowReadingDirection.leftToRight,
                ),
                onPositionChanged: (value) => position = value,
                onChapterSelected: (_) {},
                onPaginationChanged: receivePagination,
                onAnnotate: (locator, text, _) async {
                  annotation = locator.textRange;
                  quote = text;
                },
              )
            : FlowChapterRenderer(
                chapter: chapter,
                snapshotController: snapshots,
                showChapterTitle: false,
                initialPosition: const TextOffsetLocator(
                  chapterIndex: 0,
                  offset: 0,
                ),
                preferences: TextReadingPreferences(
                  doublePage: _spread,
                  mode: TextReadingMode.paged,
                  direction: _rtl
                      ? FlowReadingDirection.rightToLeft
                      : FlowReadingDirection.leftToRight,
                  fontSize: 18,
                  lineHeight: 1.5,
                  horizontalPadding: 24,
                  topPadding: 24,
                  bottomPadding: 24,
                ),
                onPositionChanged: (value) => position = value,
                onChapterSelected: (_) {},
                onPaginationChanged: receivePagination,
                onAnnotate: (locator, text, _) async {
                  annotation = locator.textRange;
                  quote = text;
                },
              ),
      ),
    ),
  );
  final initialSource = _startHandle ? windows!.chapterWindows(0)!.start(8) : 0;
  runApp(
    app(
      TextOffsetLocator(
        chapterIndex: 0,
        offset: 0,
        chapterId: _startHandle ? index.chapterKey : null,
        textRange: _startHandle
            ? index.range(initialSource, initialSource)
            : null,
      ),
    ),
  );
  Timer? sampling;
  final report = <String, Object?>{
    'pid': pid,
    'platform': Platform.operatingSystem,
    'buildMode': kReleaseMode
        ? 'release'
        : (kProfileMode ? 'profile' : 'debug'),
    'whole': _whole,
    'windowed': _windowed,
    'scroll': _scroll,
    'body': _body,
    'startHandle': _startHandle,
    'spread': _spread,
    'mixed': _mixed,
    'rtl': _rtl,
    'legacy': _legacy,
    'sourceSha256': sha256.convert(utf8.encode(source)).toString(),
    'canonicalCharacters': index.text.length,
  };
  try {
    await _until(
      () =>
          pages != null &&
          (_whole || pages!.pageCount > 3) &&
          _elements()
                  .map((e) => e.widget)
                  .whereType<SelectionContainer>()
                  .first
                  .delegate
                  ?.value
                  .hasContent ==
              true,
      'Initial selection registration and pagination',
    );
    // Android 首帧后还会应用 edge-to-edge 的平台视口指标；目标必须基于稳定布局。
    await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    var metrics = (view.physicalSize, view.viewPadding, view.viewInsets);
    var stableSince = DateTime.now();
    await _until(() {
      final current = (view.physicalSize, view.viewPadding, view.viewInsets);
      if (metrics != current) {
        metrics = current;
        stableSince = DateTime.now();
      }
      return DateTime.now().difference(stableSince).inMilliseconds >= 1000;
    }, 'Stable platform viewport metrics');
    final viewElement = _elements().firstWhere(
      (e) => e.widget is FlowContentViewport,
    );
    final box = viewElement.findRenderObject()! as RenderBox;
    final bounds = box.localToGlobal(Offset.zero) & box.size;
    Offset? target;
    var distance = double.infinity;
    final word = _rtl ? 'القراءة' : (_whole ? 'Read' : 'Reading');
    if (_whole || _windowed) {
      final band =
          (_elements().firstWhere((e) => e.widget is FlowChapterRenderer).widget
                  as FlowChapterRenderer)
              .windowTextIndex!;
      initialBandLength = band.text.length;
      initialBandStart = band.start;
      initialBandEnd = band.end;
    }
    for (final e in _elements().whereType<RenderObjectElement>()) {
      final paragraph = e.renderObject;
      if (paragraph is! RenderParagraph || !paragraph.hasSize) continue;
      for (final match in RegExp(
        word,
      ).allMatches(paragraph.text.toPlainText())) {
        for (final glyph in paragraph.getBoxesForSelection(
          TextSelection(
            baseOffset: (match.start + match.end) ~/ 2,
            extentOffset: (match.start + match.end) ~/ 2 + 1,
          ),
        )) {
          final point = paragraph.localToGlobal(glyph.toRect().center);
          final delta = (point - bounds.center).distanceSquared;
          if (bounds.deflate(32).contains(point) && delta < distance) {
            target = point;
            distance = delta;
          }
        }
      }
    }
    _check(target != null, 'Visible word target');
    Map<String, Object?>? spreadSetup() {
      if (!_spread) return null;
      final spread = _elements()
          .map((e) => e.widget)
          .whereType<SelectionContainer>()
          .map((w) => w.delegate)
          .whereType<FlowSpreadSelectionDelegate>()
          .single;
      return {
        'firstBounds': spread.pageBounds(false).toString(),
        'secondBounds': spread.pageBounds(true).toString(),
        'firstOrigin': MatrixUtils.transformPoint(
          spread.pageDelegate(false).getTransformTo(null),
          Offset.zero,
        ).toString(),
        'secondOrigin': spread.pageBounds(true) == null
            ? null
            : MatrixUtils.transformPoint(
                spread.pageDelegate(true).getTransformTo(null),
                Offset.zero,
              ).toString(),
        'canonicalTarget': spread.canonicalPosition(target!).toString(),
        'firstRaw': (spread.pageDelegate(
          false,
        ) as StaticSelectionContainerDelegate).getSelection()?.toString(),
        'secondRaw': (spread.pageDelegate(
          true,
        ) as StaticSelectionContainerDelegate).getSelection()?.toString(),
      };
    }

    if (_mixed) {
      final directions = <TextDirection>{};
      for (final element in _elements()) {
        final paragraph = element.findRenderObject();
        if (paragraph is! RenderParagraph) continue;
        final text = paragraph.text.toPlainText();
        if (!text.contains('Reading') || !text.contains('القراءة')) continue;
        directions.addAll(
          paragraph
              .getBoxesForSelection(
                TextSelection(baseOffset: 0, extentOffset: text.length),
              )
              .map((box) => box.direction),
        );
      }
      _check(
        directions.containsAll(TextDirection.values),
        'Both bidi glyph directions are actually laid out',
      );
      report['mixedGlyphDirections'] = directions.map((d) => d.name).toList();
    }
    report['spreadBeforeSelection'] = spreadSetup();

    Map<String, Object?> sample() {
      final delegate =
          _elements()
                  .map((e) => e.widget)
                  .whereType<SelectionContainer>()
                  .firstWhere((w) => w.child is Listener)
                  .delegate!
              as StaticSelectionContainerDelegate;
      final selected = delegate.getSelectedContent()?.plainText;
      final range = delegate.getSelection();
      final retained = delegate is FlowSelectionSnapshot
          ? (delegate as FlowSelectionSnapshot).retainedSourceRange
          : null;
      final result = <String, Object?>{
        'pid': pid,
        'page': snapshots.currentPageIndex,
        'start': range?.startOffset,
        'end': range?.endOffset,
        'text': selected,
        'rawLength': delegate.contentLength,
      };
      if (range != null && selected != null) {
        final source =
            retained ??
            (_elements().firstWhere((e) => e.widget is FlowTextSelection).widget
                    as FlowTextSelection)
                .resolveRange(range.startOffset, range.endOffset, selected);
        result['canonicalProvenance'] = retained == null
            ? 'liveTree'
            : 'retainedSnapshot';
        result['sourceStart'] = source?.start;
        result['sourceEnd'] = source?.end;
        result['sourceKey'] = source?.chapterKey;
        result['sourceRevision'] = source?.revision;
        result['sourceBase'] = range.startOffset <= range.endOffset
            ? source?.start
            : source?.end;
        result['sourceExtent'] = range.startOffset <= range.endOffset
            ? source?.end
            : source?.start;
      }
      if (selected?.isNotEmpty == true) {
        final renderer = _windowed
            ? _elements()
                      .firstWhere((e) => e.widget is FlowChapterRenderer)
                      .widget
                  as FlowChapterRenderer
            : null;
        final band = renderer?.windowTextIndex;
        final currentBand = band == null ? null : (band.start, band.end);
        if (!_body &&
            initial != null &&
            range != null &&
            result['sourceStart'] == null &&
            FlowTextIndex.normalize(selected ?? '').isEmpty &&
            band != null &&
            band.start == initialBandStart &&
            band.end == initialBandEnd &&
            band.chapterKey == initial['sourceKey'] &&
            band.revision == initial['sourceRevision'] &&
            delegate.contentLength == initial['rawLength']) {
          final rawFixed = _startHandle ? range.endOffset : range.startOffset;
          if (rawFixed == initial[_startHandle ? 'end' : 'start']) {
            // 只选空白时没有可持久化范围；正文带、身份、原始总长与固定端
            // 均未改变，仍可证明原固定端身份。不能据此伪造活动端或完整范围。
            final key = _startHandle ? 'sourceExtent' : 'sourceBase';
            result[key] = initial[key];
            result['sourceKey'] = band.chapterKey;
            result['sourceRevision'] = band.revision;
            result['canonicalProvenance'] = 'knownFixedEndpointForWhitespace';
            emptyRangeAnchorSamples.add({
              'ms': clock.elapsedMilliseconds,
              'bandStart': band.start,
              'bandEnd': band.end,
              'rawLength': delegate.contentLength,
              'rawFixed': rawFixed,
              'fixedSource': initial[key],
            });
          }
        }
        if (retained != null) {
          retainedSnapshotSamples.add({
            'ms': clock.elapsedMilliseconds,
            'currentBand': currentBand == null
                ? null
                : [currentBand.$1, currentBand.$2],
            'start': result['start'],
            'end': result['end'],
            'sourceStart': retained.start,
            'sourceEnd': retained.end,
          });
        }
        final point = _startHandle
            ? delegate.value.startSelectionPoint
            : delegate.value.endSelectionPoint;
        if (point != null) {
          final controls = Platform.isIOS
              ? cupertinoTextSelectionHandleControls
              : materialTextSelectionHandleControls;
          final caret = MatrixUtils.transformPoint(
            delegate.getTransformTo(null),
            point.localPosition,
          );
          final size = controls.getHandleSize(point.lineHeight);
          final origin =
              caret -
              controls.getHandleAnchor(point.handleType, point.lineHeight);
          // 章尾手柄可能越出屏幕，只操作它实际可见的部分。
          final visual = origin & size;
          // Flutter 手柄的实际触摸区域至少 48 px；图形中心可能位于
          // Android 强制手势区，按真实触摸区域与系统安全区的交集取点。
          final interactive = visual.expandToInclude(
            Rect.fromCircle(
              center: visual.center,
              radius: kMinInteractiveDimension / 2,
            ),
          );
          final screen =
              Offset.zero & (view.physicalSize / view.devicePixelRatio);
          final safe = EdgeInsets.fromViewPadding(
            view.systemGestureInsets,
            view.devicePixelRatio,
          ).deflateRect(screen);
          final visible = interactive.intersect(bounds).intersect(safe);
          final handle = _whole ? visible.center : visual.center;
          if (_whole) {
            result['handleVisualRect'] = visual.toString();
            result['handleInteractiveRect'] = interactive.toString();
            result['systemSafeRect'] = safe.toString();
            result['handleTargetRect'] = visible.toString();
          }
          result['handle'] = {'x': handle.dx, 'y': handle.dy};
        }
        if (initial != null &&
            (_body
                ? result['sourceBase'] == null ||
                      ![
                        initial['sourceStart'],
                        initial['sourceEnd'],
                      ].contains(result['sourceBase']) ||
                      (result['sourceStart'] as int) >
                          (initial['sourceStart'] as int) ||
                      (result['sourceEnd'] as int) <
                          (initial['sourceEnd'] as int)
                : _windowed
                ? _startHandle
                      ? result['sourceExtent'] == null ||
                            result['sourceExtent'] != initial['sourceExtent']
                      : result['sourceBase'] == null ||
                            result['sourceBase'] != initial['sourceBase']
                : result['start'] != initial['start'])) {
          fixedStartStayed = false;
          fixedEndpointViolations.add({
            'ms': clock.elapsedMilliseconds,
            'band': currentBand == null
                ? null
                : [currentBand.$1, currentBand.$2],
            for (final key in [
              'start',
              'end',
              'sourceStart',
              'sourceEnd',
              'sourceBase',
              'sourceExtent',
              'canonicalProvenance',
            ])
              key: result[key],
          });
        }
        lastSelected = result;
      }
      if (selectionSamples.isEmpty ||
          selectionSamples.last['start'] != result['start'] ||
          selectionSamples.last['end'] != result['end'] ||
          selectionSamples.last['page'] != result['page']) {
        selectionSamples.add({
          'ms': clock.elapsedMilliseconds,
          'start': result['start'],
          'end': result['end'],
          'sourceBase': result['sourceBase'],
          'sourceExtent': result['sourceExtent'],
          'page': result['page'],
          'windows': windows == null ? null : List.of(windows.reads),
        });
      }
      _write(root, 'state.json', result);
      return result;
    }

    captureSelection = sample;
    sampling = Timer.periodic(
      const Duration(milliseconds: 25),
      (_) => sample(),
    );
    final hits = HitTestResult();
    RendererBinding.instance.hitTestInView(hits, target!, view.viewId);
    _check(
      hits.path.any((entry) => entry.target is RenderParagraph),
      'Initial word target hits painted text',
    );
    _write(root, 'select-request.json', {
      'hitTest': hits.path
          .map((entry) => entry.target.runtimeType.toString())
          .toList(),
      'viewport': bounds.toString(),
      'pid': pid,
      'x': target.dx,
      'y': target.dy,
      'devicePixelRatio': View.of(viewElement).devicePixelRatio,
      if (_body)
        'bodyTarget': {
          'x': _scroll
              ? bounds.center.dx
              : ((_rtl != _startHandle) ? bounds.left + 5 : bounds.right - 5),
          'y': _scroll ? bounds.bottom - 5 : bounds.center.dy,
        },
    });
    await _until(
      () => lastSelected?['text'] == word && lastSelected?['handle'] != null,
      'First native long press',
    );
    if (!_body) {
      await _until(
        () => events.any((event) => event['type'] == 'PointerUpEvent'),
        'Initial long press released',
      );
    } else {
      WidgetsBinding.instance.ensureVisualUpdate();
    }
    await WidgetsBinding.instance.endOfFrame;
    sample();
    if (_whole) {
      _write(root, 'all-request.json', {'pid': pid});
      await _until(
        () =>
            fullReads == 1 &&
            FlowTextIndex.normalize(lastSelected?['text'] as String? ?? '') ==
                index.text,
        'Native Select All covers the complete chapter',
      );
      report['allSelectionCharacters'] = index.text.length;
      final scroll = _elements()
          .where((e) => e is StatefulElement && e.state is ScrollableState)
          .cast<StatefulElement>()
          .map((e) => e.state as ScrollableState)
          .singleWhere(
            (s) =>
                s.position.axis == Axis.vertical &&
                s.context
                        .findAncestorWidgetOfExactType<SingleChildScrollView>()
                        ?.key ==
                    const Key('flow-content-scroll'),
          );
      // 仅诊断定位到章尾；这一跳转不作为原生滚动验收。
      scroll.position.jumpTo(scroll.position.maxScrollExtent);
      await WidgetsBinding.instance.endOfFrame;
      sample();
      _check(lastSelected?['handle'] != null, 'Visible chapter-end handle');
    }
    report['spreadAfterSelection'] = spreadSetup();
    initial = Map.of(lastSelected!);
    if (_body) {
      _check(
        initial['text'] == word,
        'Body gesture starts from the original word',
      );
    }
    _check(
      _whole
          ? FlowTextIndex.normalize(initial['text']! as String) == index.text
          : (initial['start']! as int) > 0,
      'Initial source offset',
    );
    dragPhase = true;
    final handleTarget = initial['handle'] as Map;
    final handleHits = HitTestResult();
    RendererBinding.instance.hitTestInView(
      handleHits,
      Offset(handleTarget['x'] as double, handleTarget['y'] as double),
      view.viewId,
    );
    final handleWidgets = <Map<String, Object?>>[];
    for (final e in _elements()) {
      if (e.widget is! RawGestureDetector) continue;
      var isHandle = false;
      e.visitAncestorElements((a) {
        if (a.widget.runtimeType.toString() == '_SelectionHandleOverlay') {
          isHandle = true;
        }
        return !isHandle;
      });
      if (!isHandle) continue;
      final render = e.findRenderObject();
      handleWidgets.add({
        'widget': e.widget.toString(),
        'render': render.toString(),
        if (render is RenderBox && render.hasSize)
          'rect': (render.localToGlobal(Offset.zero) & render.size).toString(),
      });
    }
    _write(root, 'drag-request.json', {
      'mode': _body ? 'body' : 'handle',
      'hitTest': handleHits.path
          .map(
            (e) => e.target is RenderObject
                ? '${e.target} ${(e.target as RenderObject).debugCreator}'
                : e.target.toString(),
          )
          .toList(),
      'handleWidgets': handleWidgets,
      'pid': pid,
      'handle': initial['handle'],
      if (_whole)
        'targetGeometry': {
          for (final key in [
            'handleVisualRect',
            'handleInteractiveRect',
            'systemSafeRect',
            'handleTargetRect',
          ])
            key: initial[key],
        },
      'x': _whole
          ? (initial['handle'] as Map)['x']
          : _scroll
          ? bounds.center.dx
          : ((_rtl != _startHandle) ? bounds.left + 5 : bounds.right - 5),
      'y': _whole
          ? ((initial['handle'] as Map)['y'] as double) - 180
          : _scroll
          ? (_startHandle ? bounds.top + 5 : bounds.bottom - 5)
          : bounds.center.dy,
      'devicePixelRatio': View.of(viewElement).devicePixelRatio,
    });
    await _until(() => pageAtRelease != null, 'Native handle drag release');
    _check(
      _whole || _windowed || pageAtRelease! >= 2,
      'Native edge dwell repeats across at least two pages',
    );
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    readingSourceAfterWait = position?.textRange?.start;
    pageAfterReleaseWait = snapshots.currentPageIndex;
    publishedPageAfterWait = pages!.pageIndex;
    readsAfterWait = windows?.reads.length;
    final bandStartAfterWait = _windowed
        ? (_elements().firstWhere((e) => e.widget is FlowChapterRenderer).widget
                  as FlowChapterRenderer)
              .windowTextIndex!
              .start
        : null;
    _check(
      pageAfterReleaseWait != null &&
          (pageAfterReleaseWait == pageAtRelease ||
              (_startHandle &&
                  bandStartAtPointerRelease != null &&
                  bandStartAfterWait! < bandStartAtPointerRelease!)),
      'Release stops automatic page turns',
    );
    if (_windowed) {
      _check(
        readsAtPointerRelease == readsAfterWait,
        'Release starts no additional window reads',
      );
      _check(
        readingSourceAtRelease != null &&
            readingSourceAtRelease == readingSourceAfterWait,
        'Release preserves the canonical reading source',
      );
      _check(
        selectedAtPointerRelease?['sourceStart'] != null &&
            ['sourceStart', 'sourceEnd', 'sourceKey', 'sourceRevision'].every(
              (key) => selectedAtPointerRelease?[key] == lastSelected?[key],
            ) &&
            FlowTextIndex.normalize(
                  selectedAtPointerRelease!['text'] as String,
                ) ==
                FlowTextIndex.normalize(lastSelected!['text'] as String),
        'Release preserves the exact selected source range',
      );
    }
    if (_body) {
      final handle = lastSelected?['handle'] as Map?;
      _check(
        handle != null &&
            bounds
                .inflate(48)
                .contains(Offset(handle['x'] as double, handle['y'] as double)),
        'Released active endpoint remains beside the committed viewport',
      );
    }
    _check(fixedStartStayed, 'The opposite logical endpoint never moved');
    final selected = Map.of(lastSelected!);
    _check(
      _whole
          ? (selected['end']! as int) < (initial['end']! as int) &&
                FlowTextIndex.normalize(selected['text']! as String).length >
                    initialBandLength! * 3
          : _startHandle
          ? (selected['sourceStart']! as int) < (initial['sourceStart']! as int)
          : (selected['end']! as int) > (initial['end']! as int),
      _whole
          ? 'The dragged endpoint shrank beyond the initial band'
          : 'The dragged endpoint expanded',
    );
    if (_windowed) {
      final renderer =
          _elements().firstWhere((e) => e.widget is FlowChapterRenderer).widget
              as FlowChapterRenderer;
      _check(
        windows!.reads.length > 2 &&
            (_startHandle
                ? renderer.windowTextIndex!.start < initialBandStart!
                : renderer.windowTextIndex!.end > initialBandEnd!),
        'Active native selection loaded another window',
      );
      _check(
        fullReads == 0,
        'Boundary selection never loads the complete chapter',
      );
      report.addAll({
        'initialBandCharacters': initialBandLength,
        'initialBandStart': initialBandStart,
        'initialBandEnd': initialBandEnd,
        'bandStartAtRelease': renderer.windowTextIndex!.start,
        'windowsAtRelease': List.of(windows.reads),
        'bandEndAtRelease': renderer.windowTextIndex!.end,
        'fullChapterReads': fullReads,
      });
    }
    _write(root, 'menu-request.json', {'pid': pid, 'page': pageAtRelease});
    await _until(() => annotation != null, 'Visible native Highlight menu');
    _check(
      index.validate(annotation!) == TextRangeStatus.resolved &&
          index.textFor(annotation!) == quote,
      'Exact source quote and v1 range',
    );
    _check(
      FlowTextIndex.normalize(quote!) ==
          FlowTextIndex.normalize(selected['text']! as String),
      'Actual selected content equals annotation',
    );
    _check(
      position?.textRange != null &&
          index.validate(position!.textRange!) == TextRangeStatus.resolved,
      'Current reading locator resolves',
    );
    if (_whole) {
      sampling.cancel();
      sampling = null;
      final end = annotation!.end;
      final restore = TextOffsetLocator(
        chapterIndex: 0,
        chapterId: index.chapterKey,
        offset: 0,
        textRange: index.range(end, end),
      );
      position = null;
      runApp(app(restore, key: const ValueKey('restored long endpoint')));
      await _until(
        () => position?.textRange?.start == end,
        'Rebuilt reader restores global endpoint',
      );
      final renderer =
          _elements().firstWhere((e) => e.widget is FlowChapterRenderer).widget
              as FlowChapterRenderer;
      _check(
        renderer.windowTextIndex != null &&
            renderer.chapter.text.length < index.text.length ~/ 3,
        'Rebuilt reader returns to window reads',
      );
      _check(fullReads == 1, 'Rebuild does not load complete chapter again');
      report.addAll({
        'initialBandCharacters': initialBandLength,
        'fullChapterReads': fullReads,
        'windowReads': windows!.reads,
        'restoredEndpoint': end,
        'restoredBandCharacters': renderer.chapter.text.length,
        'programmaticTailPositioning': true,
      });
    }
    if (_windowed) {
      _check(
        (_startHandle
            ? annotation!.start < initialBandStart!
            : annotation!.end > initialBandEnd!),
        'The actual annotation enters the previously unloaded window',
      );
    }
    _check(errors.isEmpty, 'No framework errors');
    if (_body) {
      final bodyEvents = events.where((e) => e['pointer'] == dragPointer);
      _check(
        bodyEvents.where((e) => e['type'] == 'PointerDownEvent').length == 1 &&
            bodyEvents.where((e) => e['type'] == 'PointerUpEvent').length ==
                1 &&
            bodyEvents.every((e) => e['type'] != 'PointerCancelEvent'),
        'One uninterrupted native pointer selects and expands the window',
      );
    }
    report.addAll({
      'passed': true,
      'initialSelection': {'start': initial['start'], 'end': initial['end']},
      'initialCanonicalSelection': {
        'start': initial['sourceStart'],
        'end': initial['sourceEnd'],
      },
      'bodyPointer': _body ? dragPointer : null,
      'finalSelection': {'start': selected['start'], 'end': selected['end']},
      'pageAtRelease': pageAtRelease,
      'bandStartAtPointerRelease': bandStartAtPointerRelease,
      'bandStartAfterWait': bandStartAfterWait,
      'publishedPageAtRelease': publishedPageAtRelease,
      'publishedPageAfterWait': publishedPageAfterWait,
      'readsAtPointerRelease': readsAtPointerRelease,
      'readsAfterWait': readsAfterWait,
      'readingSourceAtRelease': readingSourceAtRelease,
      'readingSourceAfterWait': readingSourceAfterWait,
      'logicalPageAfterWait': pageAfterReleaseWait,
      'selectionAtPointerRelease': selectedAtPointerRelease == null
          ? null
          : {
              'start': selectedAtPointerRelease!['start'],
              'end': selectedAtPointerRelease!['end'],
              'sourceStart': selectedAtPointerRelease!['sourceStart'],
              'sourceEnd': selectedAtPointerRelease!['sourceEnd'],
            },
      'pageAfterReleaseWait': pageAfterReleaseWait,
      'releaseMs': releaseMs,
      'fixedStartStayed': fixedStartStayed,
      'oppositeEndpointStayed': fixedStartStayed,
      'emptyRangeAnchorSamples': emptyRangeAnchorSamples,
      'retainedSnapshotSamples': retainedSnapshotSamples,
      'pageSamples': pageSamples,
      'pointerEvents': events,
      'quoteSha256': sha256.convert(utf8.encode(quote!)).toString(),
      'canonicalAnnotation': {
        'key': annotation!.chapterKey,
        'revision': annotation!.revision,
        'start': annotation!.start,
        'end': annotation!.end,
      },
      'readingLocator': jsonDecode(ReadingLocatorCodec.encode(position!).value),
      'selectionSamples': selectionSamples,
      'frameworkErrors': errors,
    });
  } catch (e, stack) {
    report.addAll({
      'passed': false,
      'fixedEndpointViolations': fixedEndpointViolations,
      'emptyRangeAnchorSamples': emptyRangeAnchorSamples,
      'error': e.toString(),
      'initialSelection': initial,
      'lastSelection': lastSelected,
      'pageAtRelease': pageAtRelease,
      'publishedPageAtRelease': publishedPageAtRelease,
      'publishedPageAfterWait': publishedPageAfterWait,
      'readsAtPointerRelease': readsAtPointerRelease,
      'readsAfterWait': readsAfterWait,
      'readingSourceAtRelease': readingSourceAtRelease,
      'readingSourceAfterWait': readingSourceAfterWait,
      'logicalPageAfterWait': pageAfterReleaseWait,
      'selectionAtPointerRelease': selectedAtPointerRelease == null
          ? null
          : {
              'start': selectedAtPointerRelease!['start'],
              'end': selectedAtPointerRelease!['end'],
            },
      'stack': stack.toString(),
      'pageSamples': pageSamples,
      'pointerEvents': events,
      'selectionSamples': selectionSamples,
      'frameworkErrors': errors,
    });
  } finally {
    sampling?.cancel();
    GestureBinding.instance.pointerRouter.removeGlobalRoute(observe);
    _write(root, 'report.json', report);
  }
}
