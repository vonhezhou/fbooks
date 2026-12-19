import 'package:fbooks/application/reader/epub_original_position.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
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
