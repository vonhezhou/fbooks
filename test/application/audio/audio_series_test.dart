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
