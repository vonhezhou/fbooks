import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/application/speech/speech_passage.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sentence ranges preserve original spaces and canonical coverage', () {
    const chapter = FlowChapter(
      index: 2,
      title: 'Title',
      sourceKey: 'body',
      text: ' 第一段。\nHello world! A value 3.14 ends.\n\ufffc尾段😀',
    );
    final passages = speechPassages(chapter);
    expect(passages.map((p) => p.text), [
      '第一段。',
      'Hello world!',
      'A value 3.14 ends.',
      '尾段😀',
    ]);
    final index = FlowTextIndex(chapter);
    var cursor = 0;
    for (final passage in passages) {
      final range = passage.locator.textRange!;
      expect(range.start, cursor);
      expect(index.validate(range), TextRangeStatus.resolved);
      expect(
        FlowTextIndex.normalize(passage.text),
        index.text.substring(range.start, range.end),
      );
      cursor = range.end;
    }
    expect(cursor, index.text.length);
  });
  test('long passages avoid splitting surrogate pairs and keep all text', () {
    final text = '${'中' * 279}😀${'文' * 600}';
    final passages = speechPassages(
      FlowChapter(index: 0, title: '', text: text),
    );
    expect(passages.map((p) => p.text).join(), text);
    expect(passages.every((p) => p.text.length <= 281), isTrue);
    expect(passages.first.text.endsWith('😀'), isTrue);
  });
  test('whitespace and objects produce no speech passages', () {
    expect(
      speechPassages(
        const FlowChapter(index: 0, title: '', text: ' \n\ufffc\t'),
      ),
      isEmpty,
    );
  });
}
