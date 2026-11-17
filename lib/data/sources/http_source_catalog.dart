import 'package:fbooks/application/audiobookshelf/audiobookshelf_client.dart';
import 'package:fbooks/application/sources/opds_catalog_books.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/opds/opds_catalog_client.dart';
import 'package:fbooks/application/opds/opds_credentials_repository.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/data/sources/http_mansou_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

class HttpSourceCatalog implements SourceCatalog {
  HttpSourceCatalog(
    this._mansou,
    this._opds,
    this._credentials,
    this._http, {
    this.audiobookshelf,
  });
  final HttpMansouCatalog _mansou;
  final OpdsCatalogClient _opds;
  final OpdsCredentialsRepository _credentials;
  final http.Client _http;
  final AudiobookshelfClient? audiobookshelf;

  @override
  Future<List<CatalogRemoteSource>> sources(LibrarySource source) =>
      _mansou.sources(source);

  @override
  Stream<CatalogSearchGroup> search(
    CatalogSearchRequest request,
    MansouImportCancellation cancellation,
  ) async* {
    final source = request.source;
    if (source.kind == LibrarySourceKind.audiobookshelf) {
      yield CatalogSearchGroup(
        id: source.id,
        source: source,
        label: source.name,
        books: request.comics
            ? const []
            : await audiobookshelf!.search(
                source,
                request.keyword,
                cancellation,
              ),
      );
      return;
    }
    if (source.kind == LibrarySourceKind.mansou) {
      yield* _mansou.search(request, cancellation);
      return;
    }
    final credentials = await _credentials.load(source.id);
    final root = await _opds.fetch(
      source.endpoint!,
      credentials: credentials,
      abortTrigger: cancellation.whenCancelled,
    );
    cancellation.check();
    final search = root.search;
    if (search == null) {
      yield CatalogSearchGroup(
        id: source.id,
        source: source,
        label: source.name,
        browseOnly: true,
      );
      return;
    }
    var template = search.href;
    if (search.description) {
      final endpoint = Uri.parse(template);
      final request =
          http.AbortableRequest(
              'GET',
              endpoint,
              abortTrigger: cancellation.whenCancelled,
            )
            ..followRedirects = false
            ..headers.addAll({
              if (credentials != null &&
                  endpoint.origin == source.endpoint!.origin)
                'Authorization': credentials.authorizationHeader,
            });
      final response = await http.Response.fromStream(await _http.send(request))
          .timeout(const Duration(seconds: 30));
      cancellation.check();
      if (response.statusCode != 200) {
        throw const FormatException('OpenSearch description failed');
      }
      final document = XmlDocument.parse(response.body);
      final url = document.descendants
          .whereType<XmlElement>()
          .where((node) => node.name.local == 'Url')
          .where(
            (node) =>
                (node.getAttribute('type') ?? '').contains('atom+xml') ||
                (node.getAttribute('type') ?? '').contains('opds+json'),
          )
          .firstOrNull;
      final value = url?.getAttribute('template');
      if (value == null) {
        throw const FormatException('No supported OpenSearch template');
      }
      template = Uri.parse(search.href).resolve(value).toString();
    }
    final endpoint = request.next == null
        ? expandSearchTemplate(template, request.keyword)
        : Uri.parse(request.next!);
    final result = await _opds.fetch(
      endpoint,
      credentials: endpoint.origin == source.endpoint!.origin
          ? credentials
          : null,
      abortTrigger: cancellation.whenCancelled,
    );
    cancellation.check();
    yield CatalogSearchGroup(
      id: source.id,
      source: source,
      label: source.name,
      books: catalogBooks(source, result),
      next: result.next?.toString(),
    );
  }

  @override
  Future<CatalogBook> details(
    CatalogBook book,
    MansouImportCancellation cancellation,
  ) => book.source.kind == LibrarySourceKind.audiobookshelf
      ? audiobookshelf!.details(book, cancellation)
      : book.canReadOnline
      ? _mansou.details(book, cancellation)
      : Future.value(book);
  @override
  Future<List<String>> pages(
    CatalogBook book,
    String chapter,
    MansouImportCancellation cancellation,
  ) => _mansou.pages(book, chapter, cancellation);
  @override
  Future<String> text(
    CatalogBook book,
    String chapter,
    MansouImportCancellation cancellation,
  ) => _mansou.text(book, chapter, cancellation);
  @override
  Future<MansouDownload> download(CatalogBook book) => _mansou.download(book);
  @override
  Future<List<MansouDownload>> existingDownloads(CatalogBook book) =>
      _mansou.existingDownloads(book);
  @override
  Future<CatalogDownloadStatus> downloadStatus(
    CatalogBook book,
    MansouDownload download,
  ) => _mansou.downloadStatus(book, download);
  @override
  Future<void> controlDownload(
    CatalogBook book,
    MansouDownload download,
    String action,
  ) => _mansou.controlDownload(book, download, action);
}

Uri expandSearchTemplate(String template, String keyword) {
  // Uri 会编码模板花括号，仅还原占位符，保留 URL 中其他转义。
  var expanded = template
      .replaceAll(RegExp('%7B', caseSensitive: false), '{')
      .replaceAll(RegExp('%7D', caseSensitive: false), '}');
  final queryTemplate = RegExp(r'\{([?&])([^}]+)\}');
  final hasQueryVariable = queryTemplate
      .allMatches(expanded)
      .any((match) => match.group(2)!.split(',').contains('query'));
  if (!expanded.contains('{searchTerms}') &&
      !expanded.contains('{query}') &&
      !hasQueryVariable) {
    throw const FormatException('Unsupported search template');
  }
  expanded = expanded
      .replaceAllMapped(queryTemplate, (match) {
        final variables = match.group(2)!.split(',');
        return variables.contains('query')
            ? '${match.group(1)}query=${Uri.encodeQueryComponent(keyword)}'
            : '';
      })
      .replaceAll('{query}', Uri.encodeQueryComponent(keyword));
  expanded = expanded
      .replaceAll('{searchTerms}', Uri.encodeQueryComponent(keyword))
      .replaceAll('{count}', '30')
      .replaceAll('{startIndex}', '1')
      .replaceAll('{startPage}', '1')
      .replaceAll('{language}', '*')
      .replaceAll('{inputEncoding}', 'UTF-8')
      .replaceAll('{outputEncoding}', 'UTF-8')
      .replaceAll(RegExp(r'\{[^{}]+\?\}'), '');
  if (expanded.contains('{')) {
    throw const FormatException('Unsupported required search parameter');
  }
  final uri = Uri.parse(expanded);
  if (!['http', 'https'].contains(uri.scheme)) {
    throw const FormatException('Unsupported search URL');
  }
  return uri;
}
