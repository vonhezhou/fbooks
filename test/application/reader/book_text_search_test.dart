import 'dart:async';

import 'package:fbooks/application/reader/book_text_search.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const search = BookTextSearch();

  test(
    'searches literal text across chapters with stable ranges and snippets',
    () async {
      final chapters = [
        const FlowChapter(
          index: 0,
          sourceKey: 'one',
          title: 'First',
          text: 'Before A.b after a.B',
        ),
        const FlowChapter(
          index: 1,
          sourceKey: 'two',
          title: 'Second',
          text: '中文 a.b 结尾',
        ),
      ];
      final source = _Source(chapters);
      final updates = await search
          .search(source, ' a.b ', BookSearchRequest())
          .toList();
      final hits = updates.expand((update) => update.hits).toList();
      expect(hits, hasLength(3));
      expect(hits.map((hit) => hit.sectionIndex), [0, 0, 1]);
      for (final hit in hits) {
        final locator = hit.locator as TextOffsetLocator;
        final chapter = chapters[hit.sectionIndex];
        final index = FlowTextIndex(chapter);
        expect(index.validate(locator.textRange!), TextRangeStatus.resolved);
        expect(index.textFor(locator.textRange!)!.toLowerCase(), 'a.b');
        expect(
          hit.snippet,
          contains(chapter.text.substring(hit.start, hit.end)),
        );
      }
      expect(updates.last.scannedSections, 2);
    },
  );

  test(
    'preserves UTF-16 offsets with emoji and whitespace in matched text',
    () async {
      final source = _Source([
        const FlowChapter(index: 0, title: '', text: '😀 开始 目标 文本 结束'),
      ]);
      final update = await search
          .search(source, '目标 文本', BookSearchRequest())
          .single;
      final hit = update.hits.single;
      final index = FlowTextIndex(source.chapters.single);
      expect(
        index.textFor((hit.locator as TextOffsetLocator).textRange!),
        '目标 文本',
      );
      expect(hit.start, 6);
    },
  );

  test(
    'empty query and cancellation avoid loading subsequent chapters',
    () async {
      final source = _Source(
        List.generate(
          3,
          (i) => FlowChapter(index: i, title: '', text: 'needle'),
        ),
      );
      expect(
        await search.search(source, '  ', BookSearchRequest()).toList(),
        isEmpty,
      );
      expect(source.loaded, isEmpty);
      final request = BookSearchRequest();
      final updates = <BookSearchUpdate>[];
      await for (final update in search.search(source, 'needle', request)) {
        updates.add(update);
        request.cancel();
      }
      expect(updates, hasLength(1));
      expect(source.loaded, [0]);
    },
  );

  test('cancellation while loading discards the result', () async {
    final source = _DelayedSource();
    final request = BookSearchRequest();
    final future = search.search(source, 'needle', request).toList();
    await source.started.future;
    request.cancel();
    source.ready.complete(const BookSearchSection(index: 0, text: 'needle'));
    expect(await future, isEmpty);
  });

  test('no matches still reports all scanned sections', () async {
    final source = _Source([
      const FlowChapter(index: 0, title: '', text: 'body'),
    ]);
    final updates = await search
        .search(source, 'missing', BookSearchRequest())
        .toList();
    expect(updates.single.hits, isEmpty);
    expect(updates.single.scannedSections, 1);
  });

  test(
    'PDF text results retain independent page locators and source offsets',
    () async {
      final source = _DelayedSource();
      source.ready.complete(
        const BookSearchSection(index: 2, text: 'PDF needle'),
      );
      final hit =
          (await search.search(source, 'needle', BookSearchRequest()).single)
              .hits
              .single;
      expect((hit.locator as PdfPageLocator).pageNumber, 3);
      expect((hit.start, hit.end), (4, 10));
    },
  );

  test(
    'caps results and stops loading when the displayed limit is reached',
    () async {
      final source = _Source([
        FlowChapter(
          index: 0,
          title: '',
          text: List.filled(1001, 'needle').join(' '),
        ),
        const FlowChapter(index: 1, title: '', text: 'needle'),
      ]);
      final updates = await search
          .search(source, 'needle', BookSearchRequest())
          .toList();
      expect(updates.single.hits, hasLength(BookTextSearch.resultLimit));
      expect(updates.single.limited, isTrue);
      expect(source.loaded, [0]);
    },
  );

  test('flow search uses the lightweight session boundary', () async {
    final session = _SearchSession();
    final source = FlowBookSearchSource(session);
    final hit =
        (await search.search(source, 'needle', BookSearchRequest()).single)
            .hits
            .single;
    expect(hit.chapterTitle, 'First');
    expect(session.renderLoads, 0);
  });

  test(
    'section failures propagate so partial results can be retried',
    () async {
      final source = _DelayedSource();
      final result = search.search(source, 'x', BookSearchRequest()).toList();
      final expectation = expectLater(result, throwsStateError);
      await source.started.future;
      source.ready.completeError(StateError('unreadable'));
      await expectation;
    },
  );
}

class _Source implements BookSearchSource {
  _Source(this.chapters);
  final List<FlowChapter> chapters;
  final loaded = <int>[];
  @override
  int get sectionCount => chapters.length;
  @override
  Future<BookSearchSection> loadSection(int index) async {
    loaded.add(index);
    return BookSearchSection(
      index: index,
      text: chapters[index].text,
      chapter: chapters[index],
    );
  }
}

class _DelayedSource implements BookSearchSource {
  final started = Completer<void>();
  final ready = Completer<BookSearchSection>();
  @override
  int get sectionCount => 1;
  @override
  Future<BookSearchSection> loadSection(int index) {
    started.complete();
    return ready.future;
  }
}

class _SearchSession implements FlowReadingSession, FlowSearchReadingSession {
  int renderLoads = 0;
  @override
  final document = const FlowDocument(
    publicationId: 'book',
    chapters: [FlowChapter(index: 0, title: 'First', text: 'needle')],
  );
  @override
  Future<FlowChapter> loadChapter(int index) async {
    renderLoads++;
    return document.chapters[index];
  }

  @override
  Future<FlowChapter> loadSearchChapter(int index) async =>
      document.chapters[index];
  @override
  Future<void> close() async {}
}
