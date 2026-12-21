import 'package:fbooks/application/reader/epub_original_position.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_highlight.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const chapter = FlowChapter(
    index: 2,
    title: '',
    sourceKey: 'epub:body.xhtml#',
    text: '甲𠮷乙甲𠮷乙',
  );
  const body = '甲𠮷乙\n 甲𠮷乙';
  OriginalViewport view({
    int start = 0,
    int scroll = 0,
    String text = body,
    int width = 400,
  }) => (body: text, start: start, scroll: (scroll, 0), size: (width, 800));
  final index = FlowTextIndex(chapter);
  final mapping = EpubOriginalPosition.match(chapter, view())!;

  test('添加书签读取当前可见原文，未滚动时仍不覆盖阅读进度', () {
    final current = view(start: 7);
    final mark = mapping.visiblePosition(current)!;
    expect(mark.textRange!.start, 5);
    expect(mapping.restore(mark), 7);
    expect(mapping.resume(current, sameChapter: true), isNull);
    expect(mapping.visiblePosition(view(start: 4)), isNull);
    expect(mapping.visiblePosition(view(text: '旧版')), isNull);
    expect(mapping.visiblePosition(view(start: 8)), isNull);
  });

  test('选区保留重复引文的第二次出现，批注反投影排除首尾空白和其他章节', () {
    final selected = mapping.selection(body, 4, 9)!;
    expect(selected.quote, '甲𠮷');
    expect(selected.locator.textRange!.start, 4);
    expect(selected.locator.textRange!.end, 7);
    final annotation = ReadingAnnotation(
      id: 'note',
      publicationId: 'book',
      locator: selected.locator,
      quote: selected.quote,
      anchorProof: null,
      color: AnnotationColor.pink,
      note: 'private',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
    ResolvedReadingHighlight project(int chapter, int start, int end) =>
        ResolvedReadingHighlight(
          annotation,
          AnnotationResolution(
            AnnotationResolutionState.valid,
            targetLocator: TextOffsetLocator(
              chapterIndex: chapter,
              offset: 0,
              textRange: index.range(start, end),
            ),
          ),
        );
    final first = project(2, 0, 3);
    final second = project(2, 4, 7);
    final wrong = project(1, 4, 7);
    final items = [first, second, wrong];
    expect(mapping.matchingHighlights(items, [(6, 9)]), [second]);
    expect(mapping.matchingHighlights(items, [(0, 3), (6, 9)]), [
      first,
      second,
    ]);
    expect(mapping.matchingHighlights(items, [(6, 8)]), isEmpty);
    expect(
      mapping.highlights([
        ResolvedReadingHighlight(annotation, AnnotationResolution.valid),
        project(1, 0, 4),
        project(2, 0, 2),
        project(2, 2, 3),
        project(2, 0, 4),
      ]),
      [6, 9, 3, 0, 4, 3],
    );
  });

  test('拒绝正文变化、空白选区、越界和截断扩展汉字', () {
    expect(mapping.selection('乙${body.substring(1)}', 0, 1), isNull);
    for (final (start, end) in [
      (4, 6),
      (-1, 3),
      (3, 2),
      (1, 2),
      (2, 3),
      (6, 11),
    ]) {
      expect(mapping.selection(body, start, end), isNull);
    }
  });

  test('整章匹配，重复引文按 UTF-16 原文顺序双向转换', () {
    final locator = mapping.resume(
      view(start: 7, scroll: -100),
      sameChapter: true,
    )!;
    expect(locator.chapterIndex, 2);
    expect(index.validate(locator.textRange!), TextRangeStatus.resolved);
    expect(locator.textRange!.start, 5);
    expect(mapping.restore(locator), 7);
    expect(
      mapping.resume(view(start: 8, scroll: 10), sameChapter: true),
      isNull,
    );
    expect(
      mapping.resume(view(start: 4, scroll: 10), sameChapter: true),
      isNull,
    );
  });
  test('原文改变、旧修订和章节错位不猜测原文锚点', () {
    expect(EpubOriginalPosition.match(chapter, view(text: '甲𠮷乙')), isNull);
    expect(
      mapping.resume(
        view(start: 1, scroll: 2, text: '甲𠮷乙'),
        sameChapter: true,
      ),
      isNull,
    );
    expect(
      mapping.restore(
        TextOffsetLocator(
          chapterIndex: 1,
          offset: 0,
          textRange: index.range(1, 1),
        ),
      ),
      isNull,
    );
    final old = FlowTextIndex(
      const FlowChapter(
        index: 2,
        title: '',
        sourceKey: 'epub:body.xhtml#',
        text: '旧版',
      ),
    );
    expect(
      mapping.restore(
        TextOffsetLocator(
          chapterIndex: 2,
          offset: 0,
          textRange: old.range(1, 1),
        ),
      ),
      isNull,
    );
  });
  test('跨章批注跳回入口章后直接关闭，接续已核对的首个可见字', () {
    final landed = view(start: 7, scroll: 120);
    final restored = EpubOriginalPosition.match(chapter, landed)!;
    expect(restored.resume(landed, sameChapter: true), isNull);
    TextOffsetLocator? close(OriginalViewport current) =>
        restored.resume(current, sameChapter: true, jumped: true);
    final result = close(landed)!;
    expect(result.chapterIndex, chapter.index);
    expect(result.textRange!.start, 5);
    expect(close(view(start: 7, scroll: 120, width: 600)), isNull);
    expect(close(view(start: 7, scroll: 120, text: '不同正文')), isNull);
  });

  test('同章未移动或窗口变化保留旧定位，换章可接续首字', () {
    for (final current in [
      view(),
      view(start: 1),
      view(scroll: 1),
      view(start: 1, scroll: 2, width: 800),
    ]) {
      expect(mapping.resume(current, sameChapter: true), isNull);
    }
    expect(mapping.resume(view(), sameChapter: false)!.textRange!.start, 0);
  });
}
