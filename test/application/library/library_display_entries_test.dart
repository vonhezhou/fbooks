import 'package:fbooks/application/library/library_display_entries.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:flutter_test/flutter_test.dart';

Publication _book(
  String id, {
  bool audio = false,
  String? series = 'Saga',
  String? number,
  String sourceId = 'local',
}) => Publication(
  id: id,
  source: LibrarySource(
    id: sourceId,
    kind: LibrarySourceKind.local,
    name: sourceId,
  ),
  title: id,
  format: audio ? PublicationFormat.audio : PublicationFormat.epub,
  series: series,
  seriesNumber: number,
);

void main() {
  test(
    'audio is always grouped while ordinary books follow the view preference',
    () {
      final books = [
        _book('audio1', audio: true),
        _book('audio2', audio: true),
        _book('ebook1'),
        _book('ebook2'),
        _book('singleAudio', audio: true, series: null),
      ];
      final flat = libraryDisplayEntries(books);
      expect(flat, hasLength(4));
      expect(flat.where((e) => e.isGroup).single.books.map((b) => b.id), [
        'audio1',
        'audio2',
      ]);
      final grouped = libraryDisplayEntries(books, groupBooksBySeries: true);
      expect(grouped, hasLength(3));
      expect(grouped.where((e) => e.isGroup), hasLength(2));
      expect(grouped.where((e) => e.isGroup).map((e) => e.isAudio), [
        true,
        false,
      ]);
      expect(grouped.map((e) => e.key).toSet(), hasLength(3));
    },
  );
  test('standalone and single-member series books have direct entries without a placeholder group', () {
    final entries = libraryDisplayEntries([
      _book('a', audio: true),
      _book('b', audio: true, series: null),
      _book('c', series: 'Other'),
    ], groupBooksBySeries: true);
    expect(entries.every((entry) => !entry.isGroup), isTrue);
    expect(entries.map((entry) => entry.title), ['a', 'b', 'c']);
  });
  test('equal series names from separate sources retain distinct groups', () {
    final entries = libraryDisplayEntries([
      _book('a', audio: true),
      _book('b', audio: true),
      _book('c', audio: true, sourceId: 'other'),
      _book('d', audio: true, sourceId: 'other'),
    ]);
    expect(entries, hasLength(2));
    expect(entries.first.books.map((b) => b.source.id).toSet(), {'local'});
    expect(entries.last.books.map((b) => b.source.id).toSet(), {'other'});
  });
  test('members follow numeric volume order while the input and publication identities remain intact', () {
    final ten = _book('ten', audio: true, number: '10');
    final two = _book('two', audio: true, number: '2');
    final half = _book('half', audio: true, number: '2.5');
    final books = [ten, two, half];
    final entries = libraryDisplayEntries(books);
    expect(entries.single.books, [two, half, ten]);
    expect(books, [ten, two, half]);
    expect(identical(entries.single.books.last, ten), isTrue);
  });
  test('grouping only the filtered scope cannot bring excluded books back into view', () {
    final books = [
      _book('match1', audio: true),
      _book('match2', audio: true),
      _book('excluded', audio: true),
    ];
    final filtered = libraryDisplayEntries(
      books.where((b) => b.id.startsWith('match')).toList(),
    );
    expect(filtered.single.books.map((b) => b.id), ['match1', 'match2']);
    expect(libraryDisplayEntries([books.first]).single.isGroup, isFalse);
  });
}
