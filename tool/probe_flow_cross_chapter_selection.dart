import 'package:crypto/crypto.dart';
import 'package:fbooks/application/reader/annotation_resolver.dart';
import 'package:fbooks/application/reader/flow_annotation_evidence_reader.dart';
import 'package:fbooks/data/persistence/annotation_anchor_proof_codec.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/reading_highlight.dart';
import 'package:drift/native.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_annotation_repository.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';

// 专用模拟器跨章选文契约；合成正文，不连接用户书库。
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fbooks/application/reader/flow_chapter_windows.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_content_viewport.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/reader/presentation/flow_text_selection.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/cupertino.dart'
    show cupertinoTextSelectionHandleControls;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';

import 'epub_native_probe_paths.dart';

const _start = bool.fromEnvironment('FBOOKS_SELECTION_START');
const _scroll = bool.fromEnvironment('FBOOKS_SELECTION_SCROLL');
const _rtl = bool.fromEnvironment('FBOOKS_PAGING_RTL');
const _spread = bool.fromEnvironment('FBOOKS_SELECTION_SPREAD');
const _mixed = bool.fromEnvironment('FBOOKS_SELECTION_MIXED');
const _body = bool.fromEnvironment('FBOOKS_SELECTION_BODY');

class _Session
    implements
        FlowReadingSession,
        FlowChapterWindowReader,
        FlowAnnotationEvidenceReadingSession {
  @override
  AnnotationSourceIdentity get annotationSourceIdentity =>
      AnnotationSourceIdentity(
        scope: 'fixed-text-snapshot',
        sha256: sha256
            .convert(
              utf8.encode(
                jsonEncode([
                  for (final chapter in chapters)
                    [chapter.sourceKey, chapter.text],
                ]),
              ),
            )
            .toString(),
      );
  static FlowChapter chapter(int chapter) {
    if (_mixed) {
      final html =
          '<html><body>${List.generate(12, (line) => line.isEven ? '<p dir="rtl">فصل $chapter سطر $line. مرحبا بكم في القراءة العربية <span dir="ltr">Reading ABC-$line 123 words.</span> نحفظ موضع النص بدقة.</p>' : '<p dir="ltr">Chapter $chapter line $line. Reading words preserve <span dir="rtl">القراءة العربية ١٢٣</span> their exact source positions.</p>').join()}</body></html>';
      final parsed = parseFlowHtml(html);
      return FlowChapter(
        index: chapter,
        sourceKey: 'source:$chapter',
        title: 'Chapter $chapter',
        text: parsed.text,
        blocks: parsed.blocks,
      );
    }
    final blocks = [
      for (var line = 0; line < 12; line++)
        FlowBlock.text([
          FlowInline(
            text:
                'Chapter $chapter line $line. Reading keeps exact source positions. Reading words cross chapter boundaries safely.',
          ),
        ]),
    ];
    return FlowChapter(
      index: chapter,
      sourceKey: 'source:$chapter',
      title: 'Chapter $chapter',
      text: flowBlocksText(blocks),
      blocks: blocks,
    );
  }

  final chapters = [for (var index = 0; index < 3; index++) chapter(index)];
  late final windows = [
    for (final chapter in chapters)
      partitionFlowChapter(chapter, targetCharacters: 300),
  ];
  final reads = <(int, int)>[];
  int fullReads = 0;
  @override
  FlowDocument get document =>
      FlowDocument(publicationId: 'probe', chapters: chapters);
  @override
  FlowChapterWindowIndex chapterWindows(int chapter) =>
      windows[chapter].first.index;
  @override
  Future<FlowChapterWindow> loadWindow(int chapter, int window) async {
    reads.add((chapter, window));
    return windows[chapter][window];
  }

  @override
  Future<FlowChapter> loadChapter(int chapter) async {
    fullReads++;
    return chapters[chapter];
  }

  @override
  Future<void> close() async {}
}

List<Element> _elements() {
  final result = <Element>[];
  void visit(Element element) {
    result.add(element);
    element.visitChildElements(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildElements(visit);
  return result;
}

T _widget<T extends Widget>() =>
    _elements().map((e) => e.widget).whereType<T>().single;
StaticSelectionContainerDelegate _selection() =>
    _elements()
            .map((e) => e.widget)
            .whereType<SelectionContainer>()
            .firstWhere((w) => w.child is Listener)
            .delegate!
        as StaticSelectionContainerDelegate;
TextRange? _range() {
  final selected = _selection();
  final raw = selected.getSelection();
  return raw == null
      ? null
      : _widget<FlowTextSelection>().resolveRange(
          raw.startOffset,
          raw.endOffset,
          selected.getSelectedContent()?.plainText ?? '',
        );
}

void _check(bool valid, String message) {
  if (!valid) throw StateError(message);
}

Future<void> _until(bool Function() ready, String message) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (!ready()) {
    _check(DateTime.now().isBefore(deadline), message);
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final root = Directory(
    await isolatedNativeEpubProbePath(
      (await getApplicationSupportDirectory()).path,
      'selection-cross${_body ? '-body' : ''}${_scroll ? '-scroll' : ''}${_start ? '-start' : ''}${_rtl ? '-rtl' : ''}${_spread ? '-spread' : ''}${_mixed ? '-mixed' : ''}-20261125',
    ),
  );
  await root.create(recursive: true);
  void write(String name, Map<String, Object?> value) {
    final staged = File('${root.path}/$name.tmp')
      ..writeAsStringSync(jsonEncode({'pid': pid, ...value}));
    staged.renameSync('${root.path}/$name');
  }

  final database = LocalDatabase.forTesting(
    NativeDatabase(File('${root.path}/library.sqlite')),
  );
  final annotations = DriftReadingAnnotationRepository(database);
  final restored = await annotations.list('probe');
  if (restored.isEmpty) {
    await DriftPublicationRepository(database).save(
      const Publication(
        id: 'probe',
        source: LibrarySource(
          id: 'local',
          kind: LibrarySourceKind.local,
          name: 'Probe',
        ),
        title: 'Probe',
        format: PublicationFormat.epub,
      ),
    );
  }
  final errors = <String>[];
  FlutterError.onError = (error) => errors.add(error.exceptionAsString());
  final source = _Session();
  final resolver = AnnotationResolver(
    reader: FlowAnnotationEvidenceReader(source),
    codec: const JsonAnnotationAnchorProofCodec(),
  );
  final restoredHighlights = <ReadingHighlight>[];
  for (final annotation in restored) {
    final resolution = await resolver.resolve(annotation);
    if (resolution.isValid) {
      restoredHighlights.add(ResolvedReadingHighlight(annotation, resolution));
    }
  }
  final middle = FlowTextIndex(source.chapters[1]);
  ReadingLocator? saved;
  String? quote;
  TextOffsetLocator? position;
  var releases = 0;
  final events = <Map<String, Object?>>[];
  GestureBinding.instance.pointerRouter.addGlobalRoute((event) {
    if (event is PointerDownEvent ||
        event is PointerUpEvent ||
        event is PointerMoveEvent) {
      events.add({
        'type': event.runtimeType.toString(),
        'pointer': event.pointer,
        'kind': event.kind.name,
        'x': event.position.dx,
        'y': event.position.dy,
      });
    }
    if (event is PointerUpEvent) releases++;
  });
  runApp(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: FlowBookSelectionView(
          session: source,
          annotations: restoredHighlights,
          initialPosition: restored.isNotEmpty
              ? (restored.single.locator as TextMultiChapterLocator)
                    .ranges
                    .first
              : TextOffsetLocator(
                  chapterIndex: 1,
                  offset: 0,
                  chapterId: middle.chapterKey,
                  textRange: middle.range(
                    source.chapterWindows(1).start(1),
                    source.chapterWindows(1).start(1),
                  ),
                ),
          preferences: TextReadingPreferences(
            mode: _scroll ? TextReadingMode.scroll : TextReadingMode.paged,
            doublePage: _spread,
            direction: _rtl
                ? FlowReadingDirection.rightToLeft
                : FlowReadingDirection.leftToRight,
          ),
          onPositionChanged: (value) => position = value,
          onChapterSelected: (_) {},
          onPaginationChanged: (_) {},
          onAnnotate: (locator, text, _) async {
            final captured = await resolver.capture(
              publicationId: 'probe',
              locator: locator,
            );
            if (captured == null) {
              throw StateError('Selection source proof unavailable');
            }
            final now = DateTime.now().toUtc();
            await annotations.save(
              ReadingAnnotation(
                id: 'one-cross-chapter',
                publicationId: 'probe',
                locator: locator,
                quote: captured.quote,
                anchorProof: captured.anchorProof,
                color: AnnotationColor.blue,
                note: 'One cross-chapter note',
                createdAt: now,
                updatedAt: now,
              ),
            );
            saved = locator;
            quote = text;
          },
        ),
      ),
    ),
  );
  try {
    await _until(
      () =>
          _elements().any((e) => e.widget is FlowTextSelection) &&
          _selection().value.hasContent,
      'Initial selection tree',
    );
    if (restored.isNotEmpty) {
      final annotation = restored.single;
      final encoded = ReadingLocatorCodec.encode(annotation.locator);
      _check(
        annotation.locator is TextMultiChapterLocator &&
            _widget<FlowChapterRenderer>().annotations.any(
              (part) => part.annotation?.id == annotation.id,
            ),
        'Reopened database annotation reaches the visible chapter',
      );
      write('restore-report.json', {
        'passed': true,
        'recordCount': restored.length,
        'id': annotation.id,
        'quote': annotation.quote,
        'note': annotation.note,
        'color': annotation.color.name,
        'createdAt': annotation.createdAt.toUtc().toIso8601String(),
        'updatedAt': annotation.updatedAt.toUtc().toIso8601String(),
        'locatorType': encoded.type,
        'locatorValue': encoded.value,
        'frameworkErrors': errors,
      });
      await database.close();
      return;
    }
    await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    var metrics = (view.physicalSize, view.viewPadding, view.viewInsets);
    var stableSince = DateTime.now();
    await _until(() {
      final current = (view.physicalSize, view.viewPadding, view.viewInsets);
      if (current != metrics) {
        metrics = current;
        stableSince = DateTime.now();
      }
      return DateTime.now().difference(stableSince).inMilliseconds >= 1000;
    }, 'Stable platform viewport metrics');
    final element = _elements().singleWhere(
      (e) => e.widget is FlowContentViewport,
    );
    final viewport = element.findRenderObject()! as RenderBox;
    final bounds = viewport.localToGlobal(Offset.zero) & viewport.size;
    final directions = <TextDirection>{};
    Offset? target;
    var distance = double.infinity;
    for (final e in _elements().whereType<RenderObjectElement>()) {
      final paragraph = e.renderObject;
      if (paragraph is! RenderParagraph) continue;
      if (_mixed) {
        final text = paragraph.text.toPlainText();
        directions.addAll(
          paragraph
              .getBoxesForSelection(
                TextSelection(baseOffset: 0, extentOffset: text.length),
              )
              .map((box) => box.direction),
        );
      }
      for (final match in RegExp(
        'Reading',
      ).allMatches(paragraph.text.toPlainText())) {
        for (final glyph in paragraph.getBoxesForSelection(
          TextSelection(baseOffset: match.start, extentOffset: match.end),
        )) {
          final point = paragraph.localToGlobal(glyph.toRect().center);
          final hit = BoxHitTestResult();
          viewport.hitTest(hit, position: viewport.globalToLocal(point));
          if (!bounds.deflate(24).contains(point) ||
              !hit.path.any((entry) => identical(entry.target, paragraph))) {
            continue;
          }
          final delta = (point - bounds.center).distanceSquared;
          if (delta < distance) {
            distance = delta;
            target = point;
          }
        }
      }
    }
    _check(target != null, 'Visible source word');
    if (_mixed) {
      _check(
        directions.containsAll(TextDirection.values),
        'Both bidi glyph directions',
      );
    }
    final edge = Offset(
      _scroll
          ? bounds.center.dx
          : (_start != _rtl)
          ? bounds.left + 5
          : bounds.right - 5,
      _scroll
          ? (_start ? bounds.top + 5 : bounds.bottom - 5)
          : bounds.center.dy,
    );
    final ratio = View.of(element).devicePixelRatio;
    write('select-request.json', {
      'x': target!.dx,
      'y': target.dy,
      'devicePixelRatio': ratio,
      if (_body) 'bodyTarget': {'x': edge.dx, 'y': edge.dy},
    });
    await _until(
      () => (_body || releases >= 1) && _range() != null,
      'Native long press',
    );
    final seed = _range()!;
    if (!_body) {
      final point = (_start
          ? _selection().value.startSelectionPoint
          : _selection().value.endSelectionPoint)!;
      final controls = Platform.isIOS
          ? cupertinoTextSelectionHandleControls
          : materialTextSelectionHandleControls;
      final handle =
          MatrixUtils.transformPoint(
            _selection().getTransformTo(null),
            point.localPosition,
          ) -
          controls.getHandleAnchor(point.handleType, point.lineHeight) +
          controls.getHandleSize(point.lineHeight).center(Offset.zero);
      write('drag-request.json', {
        'handle': {'x': handle.dx, 'y': handle.dy},
        'x': _scroll
            ? bounds.center.dx
            : (_start != _rtl)
            ? bounds.left + 5
            : bounds.right - 5,
        'y': _scroll
            ? (_start ? bounds.top + 5 : bounds.bottom - 5)
            : bounds.center.dy,
        'devicePixelRatio': ratio,
      });
    }
    await _until(() => releases >= (_body ? 1 : 2), 'Native selection release');
    final selectionEvents = List<Map<String, Object?>>.of(events);
    if (_body) {
      final downs = selectionEvents
          .where((event) => event['type'] == 'PointerDownEvent')
          .toList();
      final ups = selectionEvents
          .where((event) => event['type'] == 'PointerUpEvent')
          .toList();
      _check(
        downs.length == 1 &&
            ups.length == 1 &&
            downs.single['pointer'] == ups.single['pointer'],
        'One actual pointer from long press to release',
      );
    }
    await WidgetsBinding.instance.endOfFrame;
    final released = _range();
    _check(released != null, 'Released selection');
    final readCount = source.reads.length;
    final reading = position?.textRange;
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    final stable = _range();
    _check(
      stable?.start == released!.start &&
          stable?.end == released.end &&
          source.reads.length == readCount,
      'Release preserves selection and stops reads',
    );
    _check(
      position?.textRange?.chapterKey == reading?.chapterKey &&
          position?.textRange?.start == reading?.start,
      'Release preserves source position',
    );
    final selectedText = _selection().getSelectedContent()!.plainText;
    write('menu-request.json', {});
    await _until(() => saved != null, 'Native Highlight action');
    _check(saved is TextMultiChapterLocator, 'One multi-chapter annotation');
    final ranges = (saved! as TextMultiChapterLocator).ranges;
    _check(
      ranges.length == 2 &&
          ranges.first.chapterIndex == (_start ? 0 : 1) &&
          ranges.last.chapterIndex == (_start ? 1 : 2),
      'Two ordered source chapters',
    );
    for (final range in ranges) {
      _check(
        FlowTextIndex(source.chapters[range.chapterIndex])
                .validate(range.textRange!) ==
            TextRangeStatus.resolved,
        'Independent source key and revision',
      );
    }
    _check(
      (_start ? ranges.last.textRange!.end : ranges.first.textRange!.start) ==
          (_start ? seed.end : seed.start),
      'Opposite source endpoint stays fixed',
    );
    _check(
      FlowTextIndex.normalize(quote!) == FlowTextIndex.normalize(selectedText),
      'Exact SDK quote',
    );
    final encoded = ReadingLocatorCodec.encode(saved!);
    final decoded = ReadingLocatorCodec.decode(
      type: encoded.type,
      value: encoded.value,
    ) as TextMultiChapterLocator;
    _check(
      decoded.ranges.length == 2 && source.fullReads == 0 && errors.isEmpty,
      'Codec and window-only reading',
    );
    final persisted = (await annotations.list('probe')).single;
    await database.close();
    write('report.json', {
      'passed': true,
      'recordCount': 1,
      'id': persisted.id,
      'quote': persisted.quote,
      'note': persisted.note,
      'color': persisted.color.name,
      'createdAt': persisted.createdAt.toUtc().toIso8601String(),
      'updatedAt': persisted.updatedAt.toUtc().toIso8601String(),
      'crossChapter': true,
      'startHandle': _start,
      'scroll': _scroll,
      'rtl': _rtl,
      'spread': _spread,
      'mixed': _mixed,
      'body': _body,
      'selectionPointerEvents': selectionEvents,
      'glyphDirections': directions.map((value) => value.name).toList(),
      'fullChapterReads': source.fullReads,
      'locatorType': encoded.type,
      'locatorValue': encoded.value,
      'reads': [
        for (final read in source.reads) [read.$1, read.$2],
      ],
      'pointerEvents': events,
      'frameworkErrors': errors,
      'releaseStable': true,
      'oppositeEndpointStayed': true,
    });
  } catch (error, stack) {
    write('report.json', {
      'passed': false,
      'error': '$error',
      'stack': '$stack',
      'frameworkErrors': errors,
      'pointerEvents': events,
    });
  }
}
