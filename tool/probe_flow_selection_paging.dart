// 独立模拟器的分页选文冒烟入口；只使用合成正文，不接触用户书库。
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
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
const _legacy = bool.fromEnvironment('FBOOKS_PAGING_LEGACY');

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
      'selection-paging-${_rtl ? 'rtl' : 'ltr'}-${_legacy ? 'legacy' : 'semantic'}-20261124',
    ),
  );
  await root.create(recursive: true);
  for (final name in [
    'select-request.json',
    'drag-request.json',
    'menu-request.json',
    'state.json',
    'report.json',
  ]) {
    final file = File('${root.path}/$name');
    if (file.existsSync()) file.deleteSync();
  }
  final lines = List.generate(
    60,
    (i) => _rtl
        ? 'سطر $i. ${'مرحبا بكم في القراءة العربية الجميلة اليوم نحفظ موضع النص بدقة. ' * 2}'
        : 'Line $i. ${'Reading words preserve their exact source positions. ' * 2}',
  );
  final source =
      '<html><body><div style="margin:0 36px">${lines.map((s) => '<p dir="${_rtl ? 'rtl' : 'ltr'}">$s</p>').join()}</div></body></html>';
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
  FlowPagination? pages;
  TextOffsetLocator? position;
  TextRange? annotation;
  String? quote;
  final errors = <String>[];
  FlutterError.onError = (e) => errors.add(e.exceptionAsString());
  final events = <Map<String, Object?>>[];
  final pageSamples = <Map<String, Object?>>[];
  final clock = Stopwatch()..start();
  var dragPhase = false;
  int? dragPointer;
  int? pageAtRelease;
  int? releaseMs;
  Map<String, Object?>? initial;
  Map<String, Object?>? lastSelected;
  var fixedStartStayed = true;
  void observe(PointerEvent event) {
    if (event is! PointerDownEvent &&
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
    if (event.pointer == dragPointer &&
        (event is PointerUpEvent || event is PointerCancelEvent)) {
      pageAtRelease = pages!.pageIndex;
      releaseMs = clock.elapsedMilliseconds;
    }
  }

  GestureBinding.instance.pointerRouter.addGlobalRoute(observe);
  runApp(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SafeArea(
          child: FlowChapterRenderer(
            chapter: chapter,
            showChapterTitle: false,
            initialPosition: const TextOffsetLocator(
              chapterIndex: 0,
              offset: 0,
            ),
            preferences: TextReadingPreferences(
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
            onPaginationChanged: (value) {
              pages = value;
              if (pageSamples.isEmpty ||
                  pageSamples.last['page'] != value.pageIndex) {
                pageSamples.add({
                  'ms': clock.elapsedMilliseconds,
                  'page': value.pageIndex,
                });
              }
            },
            onAnnotate: (locator, text, _) async {
              annotation = locator.textRange;
              quote = text;
            },
          ),
        ),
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
    'rtl': _rtl,
    'legacy': _legacy,
    'sourceSha256': sha256.convert(utf8.encode(source)).toString(),
    'canonicalCharacters': index.text.length,
  };
  try {
    await _until(
      () =>
          pages != null &&
          pages!.pageCount > 3 &&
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
    final word = _rtl ? 'القراءة' : 'Reading';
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
      final result = <String, Object?>{
        'pid': pid,
        'page': pages!.pageIndex,
        'start': range?.startOffset,
        'end': range?.endOffset,
        'text': selected,
      };
      if (selected?.isNotEmpty == true) {
        final point = delegate.value.endSelectionPoint;
        if (point != null) {
          final controls = Platform.isIOS
              ? cupertinoTextSelectionHandleControls
              : materialTextSelectionHandleControls;
          final caret = MatrixUtils.transformPoint(
            delegate.getTransformTo(null),
            point.localPosition,
          );
          final handle =
              caret -
              controls.getHandleAnchor(point.handleType, point.lineHeight) +
              controls.getHandleSize(point.lineHeight).center(Offset.zero);
          result['handle'] = {'x': handle.dx, 'y': handle.dy};
        }
        if (initial != null && result['start'] != initial['start']) {
          fixedStartStayed = false;
        }
        lastSelected = result;
      }
      _write(root, 'state.json', result);
      return result;
    }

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
    });
    await _until(
      () => lastSelected?['text'] == word && lastSelected?['handle'] != null,
      'First native long press',
    );
    await _until(
      () => events.any((event) => event['type'] == 'PointerUpEvent'),
      'Initial long press released',
    );
    await WidgetsBinding.instance.endOfFrame;
    sample();
    initial = Map.of(lastSelected!);
    _check((initial['start']! as int) > 0, 'Nonzero initial source offset');
    dragPhase = true;
    _write(root, 'drag-request.json', {
      'pid': pid,
      'handle': initial['handle'],
      'x': _rtl ? bounds.left + 5 : bounds.right - 5,
      'y': bounds.center.dy,
      'devicePixelRatio': View.of(viewElement).devicePixelRatio,
    });
    await _until(() => pageAtRelease != null, 'Native handle drag release');
    _check(
      pageAtRelease! >= 2,
      'Native edge dwell repeats across at least two pages',
    );
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    _check(
      pages!.pageIndex == pageAtRelease,
      'Release stops automatic page turns',
    );
    _check(fixedStartStayed, 'The opposite logical endpoint never moved');
    final selected = Map.of(lastSelected!);
    _check(
      (selected['end']! as int) > (initial['end']! as int),
      'The dragged endpoint expanded',
    );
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
    _check(errors.isEmpty, 'No framework errors');
    report.addAll({
      'passed': true,
      'initialSelection': {'start': initial['start'], 'end': initial['end']},
      'finalSelection': {'start': selected['start'], 'end': selected['end']},
      'pageAtRelease': pageAtRelease,
      'pageAfterReleaseWait': pages!.pageIndex,
      'releaseMs': releaseMs,
      'fixedStartStayed': fixedStartStayed,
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
      'frameworkErrors': errors,
    });
  } catch (e, stack) {
    report.addAll({
      'passed': false,
      'error': e.toString(),
      'initialSelection': initial,
      'lastSelection': lastSelected,
      'pageAtRelease': pageAtRelease,
      'stack': stack.toString(),
      'pageSamples': pageSamples,
      'pointerEvents': events,
      'frameworkErrors': errors,
    });
  } finally {
    sampling?.cancel();
    GestureBinding.instance.pointerRouter.removeGlobalRoute(observe);
    _write(root, 'report.json', report);
  }
}
