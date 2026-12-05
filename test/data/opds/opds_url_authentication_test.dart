import 'dart:convert';

import 'package:fbooks/application/opds/opds_credentials.dart';
import 'package:fbooks/application/opds/opds_url_credentials.dart';
import 'package:fbooks/data/opds/http_opds_catalog_client.dart';
import 'package:fbooks/data/opds/http_remote_asset_fetcher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final raw = Uri.parse('https://books.test/api/opds/private-secret');
  final url = OpdsUrlCredentials.fromEndpoint(raw)!;
  final safe = url.conceal(raw);
  final credentials = OpdsCredentials(url: url);

  test('catalog restores request but conceals navigation, search, next, cover and acquisition', () async {
    final transport = MockClient((request) async {
      expect(request.url, raw);
      expect(request.headers.containsKey('authorization'), isFalse);
      return http.Response(
        jsonEncode({
          'metadata': {'title': 'Books'},
          'navigation': [
            {'title': 'Recent', 'href': '$raw/recent'},
          ],
          'links': [
            {'rel': 'next', 'href': '$raw?page=2'},
            {'rel': 'search', 'href': '$raw?query={searchTerms}'},
          ],
          'publications': [
            {
              'metadata': {'title': 'Book'},
              'images': [
                {'href': '$raw/cover'},
              ],
              'links': [
                {
                  'rel': 'http://opds-spec.org/acquisition',
                  'href': '$raw/book.epub',
                },
              ],
            },
          ],
        }),
        200,
      );
    });
    final catalog = await HttpOpdsCatalogClient(transport)
        .fetch(safe, credentials: credentials);
    final book = catalog.publications.single;
    for (final value in [
      catalog.navigation.single.href,
      catalog.next,
      catalog.search!.href,
      book.coverUri,
      book.acquisitions.single.href,
    ]) {
      expect(value.toString(), isNot(contains('private-secret')));
      expect(value.toString(), contains(OpdsUrlCredentials.marker));
    }
  });

  test('redirect cannot send URL credential to another origin', () async {
    var calls = 0;
    final client = HttpOpdsCatalogClient(
      MockClient((request) async {
        calls++;
        return http.Response(
          '',
          302,
          headers: {'location': raw.replace(host: 'other.test').toString()},
        );
      }),
    );
    await expectLater(
      client.fetch(safe, credentials: credentials),
      throwsA(
        isA<http.ClientException>().having(
          (e) => e.toString(),
          'safe error',
          isNot(contains('private-secret')),
        ),
      ),
    );
    expect(calls, 1);
  });

  test('download restores request and returns safe effective URI', () async {
    final fetcher = HttpRemoteAssetFetcher(
      MockClient((request) async {
        expect(request.url, Uri.parse('$raw/book.epub'));
        return http.Response('book', 200);
      }),
    );
    final result = await fetcher.fetch(
      Uri.parse('$safe/book.epub'),
      credentials: credentials,
    );
    expect(result.effectiveUri.toString(), isNot(contains('private-secret')));
    expect(
      utf8.decode(await result.bytes.expand((chunk) => chunk).toList()),
      'book',
    );
  });

  test(
    'transport exceptions cannot expose reconstructed credential URL',
    () async {
      final transport = MockClient(
        (request) async =>
            throw http.ClientException('private-secret', request.url),
      );
      final matcher = throwsA(
        isA<http.ClientException>().having(
          (e) => e.toString(),
          'safe error',
          isNot(contains('private-secret')),
        ),
      );
      await expectLater(
        HttpOpdsCatalogClient(transport).fetch(safe, credentials: credentials),
        matcher,
      );
      await expectLater(
        HttpRemoteAssetFetcher(transport).fetch(safe, credentials: credentials),
        matcher,
      );
    },
  );
  test('raw authenticated input is concealed before error and effective URL escape transport', () async {
    final failing = MockClient(
      (request) async =>
          throw http.ClientException('transport failed', request.url),
    );
    final safeFailure = throwsA(
      isA<http.ClientException>().having(
        (error) => error.toString(),
        'credential-free error',
        isNot(contains('private-secret')),
      ),
    );
    await expectLater(
      HttpOpdsCatalogClient(failing).fetch(raw, credentials: credentials),
      safeFailure,
    );
    await expectLater(
      HttpRemoteAssetFetcher(failing).fetch(raw, credentials: credentials),
      safeFailure,
    );
    final successful = MockClient(
      (request) async => http.Response('book', 200),
    );
    final response = await HttpRemoteAssetFetcher(successful)
        .fetch(Uri.parse('$raw/book.epub'), credentials: credentials);
    expect(response.effectiveUri.toString(), isNot(contains('private-secret')));
    await response.bytes.drain<void>();
  });
}
