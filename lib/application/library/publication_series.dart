import 'package:fbooks/domain/publication/publication.dart';

class PublicationSeries {
  const PublicationSeries({
    required this.key,
    required this.name,
    required this.books,
  });
  final String key;
  final String? name;
  final List<Publication> books;
}

// 系列按明确元数据与来源分组；格式不决定作品的系列关系。
List<PublicationSeries> groupPublicationSeries(
  Iterable<Publication> publications,
) {
  final groups = <String, List<Publication>>{};
  for (final book in publications) {
    final name = book.series?.trim();
    final key = name == null || name.isEmpty
        ? ''
        : Uri(pathSegments: [book.source.id, name.toLowerCase()]).toString();
    (groups[key] ??= []).add(book);
  }
  final result = [
    for (final entry in groups.entries)
      PublicationSeries(
        key: entry.key,
        name: entry.key.isEmpty ? null : entry.value.first.series!.trim(),
        books: entry.value..sort(compareSeriesBooks),
      ),
  ];
  result.sort(
    (a, b) => a.name == null
        ? (b.name == null ? 0 : 1)
        : b.name == null
        ? -1
        : a.name!.toLowerCase().compareTo(b.name!.toLowerCase()),
  );
  return result;
}

int compareSeriesBooks(Publication left, Publication right) {
  final a = left.seriesNumber?.trim();
  final b = right.seriesNumber?.trim();
  if (a == null || a.isEmpty) {
    if (b != null && b.isNotEmpty) return 1;
  } else if (b == null || b.isEmpty) {
    return -1;
  } else {
    final x = num.tryParse(a);
    final y = num.tryParse(b);
    final comparison = x != null && y != null ? x.compareTo(y) : a.compareTo(b);
    if (comparison != 0) return comparison;
  }
  final title = left.title.toLowerCase().compareTo(right.title.toLowerCase());
  return title != 0 ? title : left.id.compareTo(right.id);
}
