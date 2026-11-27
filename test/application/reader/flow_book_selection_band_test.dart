import 'dart:async';

import 'package:fbooks/application/reader/flow_book_selection_band.dart';
import 'package:fbooks/application/reader/flow_chapter_windows.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter_test/flutter_test.dart';

class _Session implements FlowReadingSession, FlowChapterWindowReader {
  _Session({this.windowed = true, bool emptyMiddle = false}) {
    chapters = [
      for (var i = 0; i < 3; i++)
        FlowChapter(
          index: i,
          title: 'Chapter $i',
          sourceKey: 'source:$i',
          text: emptyMiddle && i == 1 ? '' : flowBlocksText(blocks(i)),
          blocks: emptyMiddle && i == 1 ? const [] : blocks(i),
        ),
    ];
    windows = [
      for (final chapter in chapters)
        windowed
            ? partitionFlowChapter(chapter, targetCharacters: 30)
            : <FlowChapterWindow>[],
    ];
  }
  List<FlowBlock> blocks(int i) => [
    for (var p = 0; p < 5; p++)
      FlowBlock.text([FlowInline(text: 'Chapter $i paragraph $p words.')]),
  ];
  final bool windowed;
  late final List<FlowChapter> chapters;
  late final List<List<FlowChapterWindow>> windows;
  final reads = <(int, int)>[];
  final fullReads = <int>[];
  Future<FlowChapterWindow> Function(int, int)? onWindow;
  @override
  FlowDocument get document =>
      FlowDocument(publicationId: 'book', chapters: chapters);
  @override
  FlowChapterWindowIndex? chapterWindows(int chapter) =>
      windows[chapter].isEmpty ? null : windows[chapter].first.index;
  @override
  Future<FlowChapterWindow> loadWindow(int chapter, int window) async {
    reads.add((chapter, window));
    return onWindow == null
        ? windows[chapter][window]
        : await onWindow!(chapter, window);
  }

  @override
  Future<FlowChapter> loadChapter(int index) async {
    fullReads.add(index);
    return chapters[index];
  }

  @override
  Future<void> close() async {}
  FlowBookSelectionPart part(int chapter, int window) {
    final value = windows[chapter][window];
    return FlowBookSelectionPart(
      content: value.content,
      index: FlowTextIndex.window(
        content: value.content,
        chapterKey: value.index.chapterKey,
        revision: value.index.revision,
        start: value.start,
        chapterLength: value.index.characterCount,
      ),
    );
  }

  FlowBookSelectionBand band(FlowBookSelectionPart part) =>
      FlowBookSelectionBand(
        key: 'transient:book',
        revision: 'gesture',
        parts: [part],
        start: part.index.start,
      );
}

void main() {
  test('adjacent source windows merge into one original chapter range without full chapter reads', () async {
    final source = _Session();
    final initial = source.band(source.part(1, 1));
    final next = (await initial.expand(source, 1, isActive: () => true))!;
    expect(source.reads, [(1, 2)]);
    expect(source.fullReads, isEmpty);
    expect(initial.parts, hasLength(1));
    final band = next.band;
    final selected = band.selection(
      band.index.range(band.start, band.index.end),
      band.content.text,
    )!;
    final locator = selected.locator as TextOffsetLocator;
    expect(locator.chapterIndex, 1);
    expect(locator.textRange!.chapterKey, 'source:1');
    expect(locator.textRange!.start, initial.parts.single.index.start);
    expect(locator.textRange!.end, source.windows[1][2].end);
  });

  test('forward chapter expansion loads only its first window and keeps both stable identities', () async {
    final source = _Session();
    final first = source.part(0, source.windows[0].length - 1);
    final initial = source.band(first);
    final expanded = (await initial.expand(source, 1, isActive: () => true))!;
    expect(source.reads, [(1, 0)]);
    expect(source.fullReads, isEmpty);
    expect(expanded.coordinateShift, 0);
    final band = expanded.band;
    final selected = band.selection(
      band.index.range(band.start + 2, band.index.end - 2),
      band.index.textFor(band.index.range(band.start + 2, band.index.end - 2))!,
    )!;
    final ranges = (selected.locator as TextMultiChapterLocator).ranges;
    expect(ranges.map((r) => r.chapterIndex), [0, 1]);
    expect(ranges.first.textRange!.revision, first.index.revision);
    expect(
      ranges.last.textRange!.revision,
      source.windows[1].first.index.revision,
    );
    expect(ranges.first.textRange!.start, first.index.start + 2);
    expect(ranges.last.textRange!.end, source.windows[1].first.end - 2);
    expect(band.position(first.index.end).chapterIndex, 1);
  });

  test('backward expansion reports exact temporary coordinate translation and preserves old source anchors', () async {
    final source = _Session();
    final initial = source.band(source.part(1, 0));
    final before = initial.position(3);
    final expanded = (await initial.expand(source, -1, isActive: () => true))!;
    final length = FlowTextIndex.normalize(source.windows[0].last.content.text)
        .length;
    expect(source.reads, [(0, source.windows[0].length - 1)]);
    expect(expanded.coordinateShift, length);
    final restored = expanded.band.position(3 + expanded.coordinateShift);
    expect(restored.chapterIndex, before.chapterIndex);
    expect(restored.textRange!.chapterKey, before.textRange!.chapterKey);
    expect(restored.textRange!.revision, before.textRange!.revision);
    expect(restored.textRange!.start, before.textRange!.start);
    expect(initial.start, 0);
    expect(initial.parts, hasLength(1));
  });

  test('cancelled late I/O and failed loads leave the old band untouched and permit a new explicit request', () async {
    final source = _Session();
    final initial = source.band(source.part(1, 0));
    final pending = Completer<FlowChapterWindow>();
    source.onWindow = (_, _) => pending.future;
    var active = true;
    final read = initial.expand(source, 1, isActive: () => active);
    active = false;
    pending.complete(source.windows[1][1]);
    expect(await read, isNull);
    expect(initial.parts, hasLength(1));
    source.onWindow = (_, _) async => throw StateError('disk unavailable');
    await expectLater(
      initial.expand(source, 1, isActive: () => true),
      throwsStateError,
    );
    expect(initial.parts, hasLength(1));
    source.onWindow = null;
    expect(
      (await initial.expand(source, 1, isActive: () => true))!.band.parts,
      hasLength(2),
    );
  });

  test('wrong source snapshot and mismatched quotes cannot produce a saved multi-chapter locator', () async {
    final source = _Session();
    final initial = source.band(source.part(1, 0));
    expect(
      initial.selection(
        initial.index.range(initial.start, initial.index.end),
        'wrong quote',
      ),
      isNull,
    );
    final valid = source.windows[1][1];
    source.onWindow = (_, _) async => FlowChapterWindow(
      index: FlowChapterWindowIndex(
        chapterIndex: 1,
        chapterKey: valid.index.chapterKey,
        revision: 'changed',
        ends: valid.index.ends,
      ),
      window: 1,
      content: valid.content,
    );
    await expectLater(
      initial.expand(source, 1, isActive: () => true),
      throwsFormatException,
    );
    expect(initial.parts, hasLength(1));
  });

  test('empty chapters remain renderable but do not create invalid empty annotation segments', () async {
    final source = _Session(windowed: false, emptyMiddle: true);
    final first = FlowBookSelectionPart(
      content: source.chapters[0],
      index: FlowTextIndex(source.chapters[0]),
    );
    var band = source.band(first);
    band = (await band.expand(source, 1, isActive: () => true))!.band;
    band = (await band.expand(source, 1, isActive: () => true))!.band;
    expect(source.fullReads, [1, 2]);
    expect(band.parts, hasLength(3));
    final selected = band.selection(
      band.index.range(0, band.index.end),
      band.content.text,
    )!;
    expect(
      (selected.locator as TextMultiChapterLocator).ranges.map(
        (r) => r.chapterIndex,
      ),
      [0, 2],
    );
  });
}
