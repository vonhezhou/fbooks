import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';

class AudiobookshelfLibrary {
  const AudiobookshelfLibrary({required this.id, required this.name});
  final String id;
  final String name;
}

class AudiobookshelfPage {
  const AudiobookshelfPage(this.books, {this.next});
  final List<CatalogBook> books;
  final int? next;
}

abstract interface class AudiobookshelfClient {
  Future<List<AudiobookshelfLibrary>> libraries(
    LibrarySource source,
    MansouImportCancellation cancellation,
  );
  Future<AudiobookshelfPage> browse(
    LibrarySource source,
    String libraryId,
    MansouImportCancellation cancellation, {
    int page = 0,
  });
  Future<List<CatalogBook>> search(
    LibrarySource source,
    String keyword,
    MansouImportCancellation cancellation,
  );
  Future<CatalogBook> details(
    CatalogBook book,
    MansouImportCancellation cancellation,
  );
}

abstract interface class AudiobookshelfImporter {
  Future<Publication> acquire(
    CatalogBook book,
    MansouImportCancellation cancellation, {
    void Function(double fraction)? onProgress,
  });
}

Uri normalizeAudiobookshelfEndpoint(String value) {
  final uri = Uri.tryParse(value.trim());
  if (uri == null ||
      !['http', 'https'].contains(uri.scheme) ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment) {
    throw const FormatException('Invalid Audiobookshelf URL');
  }
  var path = uri.path.replaceAll(RegExp(r'/+$'), '');
  if (path.endsWith('/api')) path = path.substring(0, path.length - 4);
  return uri.replace(path: '$path/');
}
