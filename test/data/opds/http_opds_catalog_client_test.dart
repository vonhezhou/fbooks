import 'package:fbooks/data/opds/http_opds_catalog_client.dart';
import 'package:fbooks/application/opds/opds_credentials.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'preserves OPDS 2 grouped metadata, single author and image links',
    () async {
      final client = HttpOpdsCatalogClient(
        MockClient(
          (_) async => http.Response('''{
      "metadata":{"title":"Catalog"},"groups":[{"publications":[{
        "metadata":{"title":"Book","author":"Ada","published":"2026-01-02","subject":["fiction"]},
        "links":[{"rel":["http://opds-spec.org/acquisition"],"href":"book.epub","type":"application/epub+zip"}],
        "images":[{"href":"cover.jpg","type":"image/jpeg"}]
      }]}]
    }''', 200),
        ),
      );
      final result = await client.fetch(
        Uri.parse('https://catalog.test/opds/'),
      );
      expect(result.publications.single.authors, ['Ada']);
      expect(
        result.publications.single.coverUri,
        Uri.parse('https://catalog.test/opds/cover.jpg'),
      );
      expect(result.publications.single.acquisitions, hasLength(1));
      expect(result.publications.single.tags, ['fiction']);
    },
  );

  test('redirects resolve links from final URL and keep credentials on original origin', () async {
    final client = HttpOpdsCatalogClient(
      MockClient((request) async {
        if (request.url.host == 'catalog.test') {
          expect(request.headers['Authorization'], isNotNull);
          return http.Response(
            '',
            302,
            headers: {'location': 'https://cdn.test/books/'},
          );
        }
        expect(request.headers['Authorization'], isNull);
        return http.Response(
          '{"metadata":{"title":"Catalog"},"navigation":[{"title":"Next","href":"next"}]}',
          200,
        );
      }),
    );
    final result = await client.fetch(
      Uri.parse('https://catalog.test/opds'),
      credentials: const OpdsCredentials(username: 'u', password: 'p'),
    );
    expect(
      result.navigation.single.href,
      Uri.parse('https://cdn.test/books/next'),
    );
  });

  test('parses an OPDS 2 JSON catalog and resolves relative URLs', () async {
    final client = HttpOpdsCatalogClient(
      MockClient(
        (request) async => http.Response('''{
          "metadata": {"title": "Library"},
          "navigation": [{"title": "Fiction", "href": "fiction.json"}],
          "publications": [{
            "metadata": {"title": "Book", "author": [{"name": "Ada"}], "description": "A readable book.", "published": "2024-05-06", "subject": ["Fiction", {"name": "Gardens"}]},
            "links": [
              {"rel": "http://opds-spec.org/acquisition", "href": "book.epub"},
              {"rel": "thumbnail", "href": "covers/book.jpg"}
            ]
          }]
        }''', 200),
      ),
    );

    final catalog = await client.fetch(
      Uri.parse('https://books.example.org/opds/root.json'),
    );

    expect(catalog.title, 'Library');
    expect(
      catalog.navigation.single.href,
      Uri.parse('https://books.example.org/opds/fiction.json'),
    );
    expect(catalog.publications.single.authors, ['Ada']);
    expect(catalog.publications.single.description, 'A readable book.');
    expect(catalog.publications.single.publishedAt, DateTime(2024, 5, 6));
    expect(catalog.publications.single.tags, ['Fiction', 'Gardens']);
    expect(
      catalog.publications.single.coverUri,
      Uri.parse('https://books.example.org/opds/covers/book.jpg'),
    );
    expect(
      catalog.publications.single.acquisitions.map(
        (acquisition) => acquisition.href,
      ),
      [Uri.parse('https://books.example.org/opds/book.epub')],
    );
  });

  test('parses an OPDS 1 Atom acquisition feed', () async {
    final client = HttpOpdsCatalogClient(
      MockClient(
        (request) async => http.Response('''<?xml version="1.0"?>
          <feed xmlns="http://www.w3.org/2005/Atom">
            <title>Library</title>
            <entry>
              <title>Book</title>
              <author><name>Ada</name></author>
              <summary>A classic.</summary>
              <link rel="http://opds-spec.org/acquisition" href="book.epub" />
              <link rel="http://opds-spec.org/image/thumbnail" href="covers/book.jpg" />
            </entry>
          </feed>''', 200),
      ),
    );

    final catalog = await client.fetch(
      Uri.parse('https://books.example.org/opds/root.xml'),
    );

    expect(catalog.title, 'Library');
    expect(catalog.publications.single.title, 'Book');
    expect(catalog.publications.single.authors, ['Ada']);
    expect(catalog.publications.single.description, 'A classic.');
    expect(
      catalog.publications.single.coverUri,
      Uri.parse('https://books.example.org/opds/covers/book.jpg'),
    );
  });

  test('sends Basic credentials when a catalog requires them', () async {
    final client = HttpOpdsCatalogClient(
      MockClient((request) async {
        expect(request.headers['authorization'], 'Basic YWRhOnNlY3JldA==');
        return http.Response('{"metadata": {"title": "Library"}}', 200);
      }),
    );

    await client.fetch(
      Uri.parse('https://books.example.org/opds/root.json'),
      credentials: const OpdsCredentials(username: 'ada', password: 'secret'),
    );
  });
}
