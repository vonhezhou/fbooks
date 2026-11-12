import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'ambiguous fragment coordinates preserve data by rejecting selection',
    () {
      final index = FlowTextIndex(
        const FlowChapter(index: 0, title: '', text: 'aaaaaa'),
      );
      expect(index.selectionRange(['aa\ufffcaa', 'aa'], 5, 6, 'a'), isNull);
    },
  );
  test('leading inline placeholders use actual fragment coordinates for repeated words', () {
    final index = FlowTextIndex(
      const FlowChapter(index: 0, title: '', text: 'Same Same'),
    );
    final selected = index.selectionRange(
      ['\ufffcSame ', '\ufffcSame'],
      6,
      10,
      'Same',
    );
    expect(selected!.start, 4);
    expect(index.textFor(selected), 'Same');
  });
  test('inline images map paragraph-relative fragment offsets without quote searching', () {
    final index = FlowTextIndex(
      const FlowChapter(index: 0, title: '', text: 'before target after'),
    );
    final selected = index.selectionRange(
      ['before \ufffctarget after'],
      15,
      21,
      'target',
    );
    expect(selected!.start, 6);
    expect(index.textFor(selected), 'target');
  });
  test('selection offsets distinguish repeated text and preserve internal whitespace', () {
    final index = FlowTextIndex(
      const FlowChapter(index: 0, title: '', text: 'Same text. Same text.'),
    );
    final range = index.selectionRange(
      ['Same text.', ' Same text.'],
      11,
      20,
      'Same text',
    );
    expect(range, isNotNull);
    expect(range!.start, 9);
    expect(index.textFor(range), 'Same text');
    final reversed = index.selectionRange(
      ['Same text.', ' Same text.'],
      20,
      11,
      'Same text',
    );
    expect((reversed!.start, reversed.end), (range.start, range.end));
  });
  test('selection requires full canonical layout correspondence', () {
    final index = FlowTextIndex(
      const FlowChapter(
        index: 0,
        title: '',
        text: 'First repeated repeated last',
      ),
    );
    expect(
      index.selectionRange(['repeated repeated last'], 0, 8, 'repeated'),
      isNull,
    );
    expect(
      index.selectionRange(['First repeated repeated last'], 0, 5, 'wrong'),
      isNull,
    );
  });
  test(
    'selection handles UTF-16 and ignores object placeholders without guessing',
    () {
      final index = FlowTextIndex(
        const FlowChapter(index: 0, title: '', text: '😀 target\ntext'),
      );
      final range = index.selectionRange(
        ['😀 ', '\ufffc', 'target\ntext'],
        3,
        14,
        'target\ntext',
      );
      expect(range!.start, 2);
      expect(index.textFor(range), 'target\ntext');
      expect(index.selectionRange(['😀 target\ntext'], 0, 0, ''), isNull);
      expect(
        index.selectionRange(['😀 target\ntext'], 0, 200, 'target'),
        isNull,
      );
    },
  );
}
