import 'package:fbooks/application/reader/flow_page_index.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('window page estimates do not become measured chapter counts or calibrate other chapters', () {
    final index = FlowPageIndex(
      characterCounts: [1000, 1000],
      charactersPerPage: 100,
    );
    index.update(0, 20, estimated: true);
    expect(index.pageCount(0), 20);
    expect(index.pageCount(1), 10);
    expect(index.isEstimated, isTrue);
    index.update(0, 25);
    expect(index.pageCount(0), 25);
    index.update(0, 8, estimated: true);
    expect(index.pageCount(0), 25);
    expect(index.isEstimated, isTrue);
  });
  test('relative book positions invert character-weighted progress across empty chapters', () {
    final index = FlowPageIndex(
      characterCounts: [100, 0, 900],
      charactersPerPage: 200,
    );
    for (final chapter in [0, 1, 2]) {
      for (final fraction in [.1, .5, .9]) {
        final target = index.locateProgression(
          index.progression(chapter, fraction),
        );
        expect(target.chapter, chapter);
        expect(target.progression, closeTo(fraction, 1e-10));
      }
    }
    expect(index.locateProgression(-1), (chapter: 0, progression: 0));
    expect(index.locateProgression(2), (chapter: 2, progression: 1));
    expect(
      FlowPageIndex(
        characterCounts: [],
        charactersPerPage: 200,
      ).locateProgression(.5),
      (chapter: 0, progression: 0),
    );
  });

  test('estimated book pages locate chapters and clamp out of range input', () {
    final index = FlowPageIndex(
      characterCounts: [1000, 0, 2500],
      charactersPerPage: 500,
    );
    expect(index.totalPages, 8);
    expect(index.firstPage(2), 3);
    expect(index.locate(2), (chapter: 1, page: 0));
    expect(index.locate(5), (chapter: 2, page: 2));
    expect(index.locate(-1), (chapter: 0, page: 0));
    expect(index.locate(100), (chapter: 2, page: 4));
    expect(index.isEstimated, isTrue);
  });

  test(
    'actual pagination replaces estimates and updates following offsets',
    () {
      final index = FlowPageIndex(
        characterCounts: [1000, 500],
        charactersPerPage: 500,
      );
      expect(index.update(0, 4), isTrue);
      expect(index.update(0, 4), isFalse);
      expect(index.totalPages, 6);
      expect(index.firstPage(1), 4);
      expect(index.locate(4), (chapter: 1, page: 0));
      expect(index.isEstimated, isTrue);
      index.update(1, 2);
      expect(index.isEstimated, isFalse);
      expect(index.totalPages, 6);
    },
  );

  test('measured long chapters calibrate remaining chapter estimates', () {
    final index = FlowPageIndex(
      characterCounts: [1000, 2000, 100],
      charactersPerPage: 500,
    );
    expect(index.pageCount(1), 4);
    index.update(0, 5);
    expect(index.pageCount(1), 10);
    index.update(2, 1);
    expect(index.pageCount(1), 10);
  });

  test('layout configurations keep their own measured counts', () {
    final phone = FlowPageIndex(
      characterCounts: [1000],
      charactersPerPage: 200,
    );
    phone.update(0, 7);
    final desktop = FlowPageIndex(
      characterCounts: [1000],
      charactersPerPage: 800,
    );
    expect(desktop.totalPages, 2);
    expect(desktop.isEstimated, isTrue);
    expect(phone.totalPages, 7);
    expect(phone.isEstimated, isFalse);
  });
  test(
    'book progression weights chapter content and survives pagination changes',
    () {
      final index = FlowPageIndex(
        characterCounts: [100, 300],
        charactersPerPage: 100,
      );
      expect(index.progression(0, 1), .25);
      expect(index.progression(1, .5), .625);
      index.update(0, 12);
      index.update(1, 2);
      expect(index.progression(1, .5), .625);
      expect(index.progression(1, 1), 1);
      expect(index.progression(-1, -1), 0);
      expect(index.progression(10, 10), 1);
      expect(
        FlowPageIndex(
          characterCounts: [],
          charactersPerPage: 1,
        ).progression(0, 1),
        0,
      );
      expect(
        FlowPageIndex(
          characterCounts: [0, 0],
          charactersPerPage: 1,
        ).progression(0, 1),
        .5,
      );
    },
  );
}
