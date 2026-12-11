import 'package:fbooks/domain/publication/publication.dart';

import 'dart:typed_data';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';

class KavitaLibrary {
  const KavitaLibrary({required this.id, required this.name});
  final String id;
  final String name;
}

class KavitaPage {
  const KavitaPage(this.books, {this.next});
  final List<CatalogBook> books;
  final int? next;
}

class KavitaDownload {
  const KavitaDownload({required this.bytes, this.contentLength});
  final Stream<Uint8List> bytes;
  final int? contentLength;
}

abstract interface class KavitaImporter {
  Future<Publication> acquire(
    CatalogBook book,
    MansouImportCancellation cancellation, {
    void Function(double)? onProgress,
  });
}

abstract interface class KavitaClient {
  Future<Uint8List> readPage(
    CatalogBook book,
    int pageIndex,
    MansouImportCancellation cancellation,
  );
  Future<KavitaDownload> download(
    CatalogBook book,
    MansouImportCancellation cancellation,
  );
  Future<Uint8List> cover(
    LibrarySource source,
    Uri location,
    MansouImportCancellation cancellation,
  );
  Future<List<KavitaLibrary>> libraries(
    LibrarySource source,
    MansouImportCancellation cancellation,
  );
  Future<KavitaPage> browse(
    LibrarySource source,
    String libraryId,
    MansouImportCancellation cancellation, {
    int page = 1,
  });
  Future<KavitaPage> search(
    LibrarySource source,
    String keyword,
    MansouImportCancellation cancellation, {
    int page = 1,
  });
  Future<CatalogBook> details(
    CatalogBook book,
    MansouImportCancellation cancellation,
  );
}

Uri normalizeKavitaEndpoint(String value) {
  // Uri 解析会先消解点路径，必须在解析前拒绝原始越界写法。
  if (RegExp(
    r'/(?:\.|%2e){1,2}(?:/|$)',
    caseSensitive: false,
  ).hasMatch(value.trim())) {
    throw const FormatException('Invalid Kavita path');
  }
  final uri = Uri.tryParse(value.trim());
  if (uri == null ||
      !['http', 'https'].contains(uri.scheme) ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment ||
      uri.pathSegments.any(
        (s) => s == '.' || s == '..' || s.contains('/') || s.contains('\\'),
      )) {
    throw const FormatException('Invalid Kavita URL');
  }
  var path = uri.path.replaceAll(RegExp(r'/+$'), '');
  if (path.endsWith('/api')) path = path.substring(0, path.length - 4);
  return uri.replace(path: '$path/');
}

class KavitaRequestException implements Exception {
  const KavitaRequestException(this.statusCode);
  final int statusCode;
  @override
  String toString() => 'Kavita request failed (HTTP $statusCode)';
}

class KavitaConnectionException implements Exception {
  const KavitaConnectionException();
  @override
  String toString() => 'Kavita connection failed';
}

class KavitaOriginalChanged implements Exception {
  const KavitaOriginalChanged();
  @override
  String toString() =>
      'Kavita original changed; explicit version update required';
}
