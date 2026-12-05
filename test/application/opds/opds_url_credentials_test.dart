import 'package:fbooks/application/opds/opds_url_credentials.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fbooks/data/sources/http_opds_source_catalog.dart';

void main() {
  test('Kavita path credential stays out of stable URLs and round trips', () {
    final endpoint = Uri.parse(
      'https://books.test/prefix/api/opds/private-secret',
    );
    final credentials = OpdsUrlCredentials.fromEndpoint(endpoint)!;
    final safe = credentials.conceal(endpoint);
    expect(safe.toString(), isNot(contains('private-secret')));
    expect(credentials.reveal(safe), endpoint);
    expect(credentials.conceal(safe), safe);
    final next = endpoint.replace(path: '${endpoint.path}/recent');
    expect(credentials.reveal(credentials.conceal(next)), next);
  });

  test('query credentials preserve encoding, repeats and ordinary values', () {
    final endpoint = Uri.parse(
      'https://books.test/feed?apiKey=a%2Bb%2F%26&token=second&tag=one&tag=two',
    );
    final credentials = OpdsUrlCredentials.fromEndpoint(endpoint)!;
    final safe = credentials.conceal(endpoint);
    expect(
      safe.queryParameters['apiKey'],
      startsWith(OpdsUrlCredentials.marker),
    );
    expect(safe.queryParametersAll['tag'], ['one', 'two']);
    expect(
      credentials.reveal(safe).queryParametersAll,
      endpoint.queryParametersAll,
    );
    expect(credentials.conceal(safe), safe);
  });

  test('short credentials do not rewrite host, path words or placeholders', () {
    final endpoint = Uri.parse('https://a.test/catalog?token=a');
    final credentials = OpdsUrlCredentials.fromEndpoint(endpoint)!;
    final safe = credentials.conceal(endpoint);
    expect(safe.host, 'a.test');
    expect(safe.path, '/catalog');
    expect(credentials.conceal(safe), safe);
    expect(credentials.reveal(safe), endpoint);
  });

  test(
    'URI templates and unrelated signed query bytes survive concealment',
    () {
      final endpoint = Uri.parse('https://books.test/api/opds/private-secret');
      final credentials = OpdsUrlCredentials.fromEndpoint(endpoint)!;
      for (final suffix in [
        '/search{?query,title}',
        '/search?q={searchTerms}&sig=a%2fb+z',
      ]) {
        final uri = Uri.parse('$endpoint$suffix');
        final safe = credentials.conceal(uri);
        expect(credentials.reveal(safe), uri);
        final expanded = expandSearchTemplate(safe.toString(), 'book & page');
        expect(expanded.queryParameters.values, contains('book & page'));
      }
    },
  );

  test('credential and placeholder links cannot cross origins', () {
    final endpoint = Uri.parse('https://books.test/api/opds/private-secret');
    final credentials = OpdsUrlCredentials.fromEndpoint(endpoint)!;
    for (final uri in [endpoint, credentials.conceal(endpoint)]) {
      final external = uri.replace(host: 'other.test');
      expect(() => credentials.reveal(external), throwsFormatException);
    }
    expect(
      () => credentials.conceal(endpoint.replace(host: 'other.test')),
      throwsFormatException,
    );
    final public = Uri.parse('https://other.test/public.epub');
    expect(credentials.reveal(public), public);
    expect(credentials.conceal(public), public);
  });
  test(
    'migration preserves existing aliases and historical host credentials',
    () {
      final oldRoot = Uri.parse('https://old.test/api/opds/old-private-key');
      final currentRoot = Uri.parse(
        'https://new.test/api/opds/new-private-key',
      );
      final original = OpdsUrlCredentials.fromEndpoint(oldRoot)!;
      final oldSafe = original.conceal(oldRoot);
      final merged = OpdsUrlCredentials.merge(currentRoot.origin, [
        original,
        OpdsUrlCredentials.fromEndpoint(currentRoot)!,
      ]);
      final restored = OpdsUrlCredentials.fromJson(merged.toJson());
      expect(restored.reveal(oldSafe), oldRoot);
      expect(restored.reveal(restored.conceal(currentRoot)), currentRoot);
      expect(
        () => restored.reveal(oldRoot.replace(host: 'unrelated.test')),
        throwsFormatException,
      );
      expect(
        () => restored.conceal(oldRoot.replace(host: 'new.test')),
        throwsFormatException,
      );
    },
  );

  test(
    'same-host key rotation retains the old alias and allocates another slot',
    () {
      final oldRoot = Uri.parse('https://books.test/api/opds/old-private-key');
      final nextRoot = Uri.parse('https://books.test/api/opds/new-private-key');
      final original = OpdsUrlCredentials.fromEndpoint(oldRoot)!;
      final merged = OpdsUrlCredentials.merge(oldRoot.origin, [
        original,
        OpdsUrlCredentials.fromEndpoint(nextRoot)!,
      ]);
      expect(merged.conceal(oldRoot), original.conceal(oldRoot));
      expect(merged.conceal(nextRoot), isNot(original.conceal(oldRoot)));
      expect(merged.reveal(merged.conceal(nextRoot)), nextRoot);
    },
  );
  test(
    'scoping and merging preserve generic and scoped aliases after rotation',
    () {
      const namespace = '12345678-1234-1234-1234-123456789abc';
      final original = OpdsUrlCredentials.fromEndpoint(
        Uri.parse('https://books.test/api/opds/first-key'),
      )!.scoped(namespace);
      final rotated = OpdsUrlCredentials.merge(original.origin, [
        original,
        OpdsUrlCredentials.fromEndpoint(
          Uri.parse('https://books.test/api/opds/second-key'),
        )!,
      ]);
      final scoped = rotated.scoped(namespace, preserving: rotated);
      final combined = OpdsUrlCredentials.merge(scoped.origin, [
        scoped,
        original,
      ]);
      for (final entry in scoped.secrets.entries) {
        final safe = Uri.parse('${scoped.origin}/api/opds/${entry.key}');
        expect(combined.reveal(safe).pathSegments.last, entry.value);
      }
      final collection = combined
          .scoped(namespace)
          .conceal(Uri.parse('https://books.test/api/opds/second-key/cover'));
      expect(OpdsUrlCredentials.scopeOf(collection), namespace);
      expect(combined.reveal(collection).pathSegments[2], 'second-key');
    },
  );
}
