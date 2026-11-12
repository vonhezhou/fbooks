import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  FlowTextIndex index({
    String text = '第一段 café\n第二段 👨‍👩‍👧‍👦',
    String key = 'text:body',
  }) => FlowTextIndex(
    FlowChapter(index: 0, title: '标题', text: text, sourceKey: key),
  );

  test('range uses canonical UTF-16 positions across whitespace and layout changes', () {
    final original = index();
    final reflowed = index(text: '第一段  café\r\n\n第二段 👨‍👩‍👧‍👦');
    final range = original.range(0, original.text.length);
    expect(reflowed.validate(range), TextRangeStatus.resolved);
    expect(
      reflowed.text.substring(range.start, range.end),
      '第一段café第二段👨‍👩‍👧‍👦',
    );
    expect(
      original.mapParagraphs([
        '标题',
        '第一段 café',
        '第二段 👨‍👩‍👧‍👦',
      ], leadingParagraphs: 1),
      [null, 0, 7],
    );
    expect(reflowed.mapParagraphs(['第一段 café\n第二段 👨‍👩‍👧‍👦']), [0]);
  });

  test(
    'converts both range endpoints through whitespace and UTF-16 offsets',
    () {
      const paragraph = ' A\n中 😀 B ';
      for (final offset in [1, 3, 5, 7, 8]) {
        final canonical = FlowTextIndex.normalizedOffset(paragraph, offset);
        final restored = FlowTextIndex.paragraphOffset(paragraph, canonical);
        expect(FlowTextIndex.normalizedOffset(paragraph, restored), canonical);
      }
    },
  );

  test(
    'extracts original ranges and ignores display titles in content identity',
    () {
      final original = index();
      final range = original.range(0, original.text.length);
      expect(original.textFor(range), '第一段 café\n第二段 👨‍👩‍👧‍👦');
      expect(original.textFor(original.range(0, 0)), '');
      final renamed = FlowTextIndex(
        FlowChapter(
          index: 0,
          title: '不同文件名',
          text: original.sourceText,
          sourceKey: 'text:body',
        ),
      );
      expect(renamed.validate(range), TextRangeStatus.resolved);
      expect(index(text: 'changed').textFor(range), isNull);
    },
  );

  test(
    'detects revision, identity, version and bounds failures separately',
    () {
      final original = index();
      final range = original.range(3, 5);
      expect(
        index(text: 'changed').validate(range),
        TextRangeStatus.changedContent,
      );
      expect(
        index(key: 'other').validate(range),
        TextRangeStatus.missingChapter,
      );
      expect(
        original.validate(
          TextRange(
            chapterKey: range.chapterKey,
            revision: range.revision,
            start: 0,
            end: 0,
            version: 2,
          ),
        ),
        TextRangeStatus.unsupportedVersion,
      );
      expect(
        original.validate(
          TextRange(
            chapterKey: range.chapterKey,
            revision: range.revision,
            start: 0,
            end: 10000,
          ),
        ),
        TextRangeStatus.unmapped,
      );
      expect(() => original.range(0, 10000), throwsRangeError);
      expect(() => original.range(4, 2), throwsRangeError);
      expect(
        () =>
            TextRange(chapterKey: 'chapter', revision: 'r', start: -1, end: 0),
        throwsArgumentError,
      );
    },
  );

  test(
    'maps repeated paragraphs in order and rejects ambiguous or hidden content',
    () {
      final original = index(text: '重复\n重复\n最后');
      expect(
        original.mapParagraphs(['标题', '重复', '重复', '最后'], leadingParagraphs: 1),
        [null, 0, 2, 4],
      );
      expect(
        original.mapParagraphs([
          '标题',
          '重复',
          '无法映射',
          '最后',
        ], leadingParagraphs: 1),
        everyElement(isNull),
      );
      expect(
        original.mapParagraphs(['标题', '重复', '最后'], leadingParagraphs: 1),
        everyElement(isNull),
      );
    },
  );
}
