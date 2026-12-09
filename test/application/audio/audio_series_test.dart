import 'package:fbooks/application/library/publication_series.dart';
import 'package:fbooks/application/audio/audio_import_plan.dart';
import 'package:fbooks/application/audio/audio_series.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:flutter_test/flutter_test.dart';

Publication book(
  String id, {
  String? series = 'Series',
  String? number,
  String source = 'local',
  PublicationFormat format = PublicationFormat.audio,
}) => Publication(
  id: id,
  title: id,
  format: format,
  series: series,
  seriesNumber: number,
  source: LibrarySource(
    id: source,
    kind: LibrarySourceKind.local,
    name: source,
  ),
);
void main() {
  test('general series includes electronic and audio editions without merging books', () {
    final groups = groupPublicationSeries([
      book('ebook-2', number: '2', format: PublicationFormat.epub),
      book('audio-1', number: '1'),
      book('ebook-1', number: '1', format: PublicationFormat.pdf),
      book('other-source', source: 'remote'),
    ]);
    expect(groups, hasLength(2));
    final local = groups.singleWhere((g) => g.books.length == 3);
    expect(local.books.map((b) => b.id), ['audio-1', 'ebook-1', 'ebook-2']);
  });
  test(
    'numeric file ordering handles long numbers and does not infer identity',
    () {
      final names = ['Book 10.mp3', 'Book 2.mp3', 'Book 01.mp3'];
      names.sort(compareAudioFileNames);
      expect(names, ['Book 01.mp3', 'Book 2.mp3', 'Book 10.mp3']);
      expect(
        compareAudioFileNames(
          'x99999999999999999999999999',
          'x100000000000000000000000000',
        ),
        lessThan(0),
      );
    },
  );

  test('explicit series group preserves source boundaries and numeric volume order', () {
    final groups = groupAudioSeries([
      book('ten', number: '10'),
      book('two', number: '2'),
      book('half', number: '2.5'),
      book('unknown'),
      book('other', source: 'other'),
      book('standalone', series: null),
      book('ebook', format: PublicationFormat.epub),
    ]);
    expect(groups, hasLength(3));
    final local = groups.singleWhere((g) => g.books.any((b) => b.id == 'ten'));
    expect(local.books.map((b) => b.id), ['two', 'half', 'ten', 'unknown']);
    expect(groups.last.name, isNull);
    expect(groups.last.books.single.id, 'standalone');
  });
}
