import 'package:fbooks/application/library/publication_series.dart';
import 'package:fbooks/domain/publication/publication.dart';

/// 书库的展示入口；聚合不创建或合并出版物，不改变任何阅读时钟。
class LibraryDisplayEntry {
  const LibraryDisplayEntry({required this.books, this.series});
  final List<Publication> books;
  final PublicationSeries? series;
  bool get isGroup => series != null;
  bool get isAudio => books.first.format == PublicationFormat.audio;
  String get title => series?.name ?? books.single.title;
  String get key => isGroup
      ? '${isAudio ? 'audio' : 'books'}:${series!.key}'
      : books.single.id;
}

/// 在已经筛选和排序的书籍范围内聚合，入口位置沿用首个成员的位置。
/// 组内使用卷序；单成员直接展示，避免额外的空层级。
List<LibraryDisplayEntry> libraryDisplayEntries(
  List<Publication> books, {
  bool groupBooksBySeries = false,
  bool groupAudioBySeries = true,
}) {
  final groups = <String, PublicationSeries>{};
  for (final audio in [false, true]) {
    if (!(audio ? groupAudioBySeries : groupBooksBySeries)) continue;
    for (final series in groupPublicationSeries(
      books.where((book) => (book.format == PublicationFormat.audio) == audio),
    )) {
      if (series.name == null || series.books.length < 2) continue;
      for (final book in series.books) {
        groups[book.id] = series;
      }
    }
  }
  final seen = <PublicationSeries>{};
  return [
    for (final book in books)
      if (groups[book.id] case final series?) ...[
        if (seen.add(series))
          LibraryDisplayEntry(
            books: List.unmodifiable(series.books),
            series: series,
          ),
      ] else
        LibraryDisplayEntry(books: [book]),
  ];
}
