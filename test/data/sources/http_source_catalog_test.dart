import 'dart:convert';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/opds/opds_credentials.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/data/opds/http_opds_catalog_client.dart';
import 'package:fbooks/data/sources/http_mansou_catalog.dart';
import 'package:fbooks/data/sources/http_source_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/mansou_fakes.dart';
import '../../support/opds_fakes.dart';

void main() {
  test('OPDS 2 query templates support basic and advanced variable lists', () {
    for (final template in [
      'https://catalog.test/search{?query}',
      'https://catalog.test/search{?query,title,author}',
    ]) {
      final uri = expandSearchTemplate(template, '书 & a/b');
      expect(uri.queryParameters, {'query': '书 & a/b'});
    }
  });

  final source = LibrarySource(
    id: 'opds',
    kind: LibrarySourceKind.opds,
    name: 'Catalog',
    endpoint: Uri.parse('https://catalog.test/opds'),
  );
  test('discovers OPDS 2 search, encodes keywords, excludes unreadable formats and retains next', () async {
    final credentials = FakeOpdsCredentialsRepository()
      ..values['opds'] = const OpdsCredentials(username: 'u', password: 'p');
    final client = MockClient((request) async {
      expect(
        request.headers['Authorization'],
        credentials.values['opds']!.authorizationHeader,
      );
      if (request.url.path == '/opds') {
        return http.Response(
          jsonEncode({
            'metadata': {'title': 'Catalog'},
            'links': [
              {'rel': 'search', 'href': '/find{?query,title,author}'},
            ],
          }),
          200,
        );
      }
      expect(request.url.queryParameters['query'], '书 & comic');
      return http.Response(
        jsonEncode({
          'metadata': {'title': 'Results'},
          'links': [
            {'rel': 'next', 'href': '?q=next&page=2'},
          ],
          'publications': [
            {
              'metadata': {'title': 'Readable'},
              'links': [
                {
                  'rel': 'http://opds-spec.org/acquisition',
                  'href': '/book.epub',
                  'type': 'application/epub+zip',
                },
              ],
            },
            {
              'metadata': {'title': 'Unsupported'},
              'links': [
                {
                  'rel': 'http://opds-spec.org/acquisition',
                  'href': '/book.cbr',
                },
              ],
            },
          ],
        }),
        200,
      );
    });
    addTearDown(client.close);
    final catalog = HttpSourceCatalog(
      HttpMansouCatalog(client, MemoryMansouTokens()),
      HttpOpdsCatalogClient(client),
      credentials,
      client,
    );
    final groups = await catalog
        .search(
          CatalogSearchRequest(keyword: '书 & comic', source: source),
          MansouImportCancellation(),
        )
        .toList();
    expect(groups.single.books.single.title, 'Readable');
    expect(groups.single.next, 'https://catalog.test/find?q=next&page=2');
  });

  test('OPDS 1 follows OpenSearch description and marks browse-only catalogs', () async {
    var searchable = true;
    final client = MockClient((request) async {
      if (request.url.path == '/opds') {
        return http.Response(
          '''<feed xmlns="http://www.w3.org/2005/Atom"><title>Catalog</title>${searchable ? '<link rel="search" type="application/opensearchdescription+xml" href="/search.xml"/>' : ''}</feed>''',
          200,
        );
      }
      if (request.url.path == '/search.xml') {
        return http.Response(
          '''<OpenSearchDescription xmlns="http://a9.com/-/spec/opensearch/1.1/"><Url type="application/atom+xml" template="/results?q={searchTerms}&amp;page={startPage?}"/></OpenSearchDescription>''',
          200,
        );
      }
      expect(request.url.queryParameters['q'], 'a/b');
      return http.Response(
        '<feed xmlns="http://www.w3.org/2005/Atom"><title>Results</title></feed>',
        200,
      );
    });
    addTearDown(client.close);
    final catalog = HttpSourceCatalog(
      HttpMansouCatalog(client, MemoryMansouTokens()),
      HttpOpdsCatalogClient(client),
      FakeOpdsCredentialsRepository(),
      client,
    );
    final request = CatalogSearchRequest(keyword: 'a/b', source: source);
    expect(
      (await catalog.search(request, MansouImportCancellation()).toList())
          .single
          .browseOnly,
      false,
    );
    searchable = false;
    expect(
      (await catalog.search(request, MansouImportCancellation()).toList())
          .single
          .browseOnly,
      true,
    );
  });

  test('unsupported required OpenSearch fields fail explicitly', () {
    expect(
      () => expandSearchTemplate(
        'https://catalog.test/?q={searchTerms}&x={custom}',
        'book',
      ),
      throwsFormatException,
    );
  });
}
