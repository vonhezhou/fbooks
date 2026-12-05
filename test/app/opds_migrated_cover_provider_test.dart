import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/opds/opds_credentials.dart';
import 'package:fbooks/application/opds/opds_url_credentials.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/opds_fakes.dart';

class _Credentials extends FakeOpdsCredentialsRepository {
  final loaded = <String>[];
  @override
  Future<OpdsCredentials?> load(String sourceId) async {
    loaded.add(sourceId);
    return super.load(sourceId);
  }
}

void main() {
  const ids = [
    '11111111-1111-4111-8111-111111111111',
    '22222222-2222-4222-8222-222222222222',
  ];
  test('collection cover resolves the correct account and preserves historical-host authorization boundaries', () async {
    final credentials = _Credentials();
    final sources = <LibrarySource>[];
    final urls = <Uri>[];
    for (var i = 0; i < 2; i++) {
      final raw = Uri.parse('https://old.test/api/opds/private-key-$i/cover');
      final vault = OpdsUrlCredentials.merge('https://new.test', [
        OpdsUrlCredentials.fromEndpoint(raw)!,
      ]).scoped(ids[i]);
      final source = LibrarySource(
        id: 'opds:migrated:${ids[i]}',
        kind: LibrarySourceKind.opds,
        name: 'Source $i',
        endpoint: Uri.parse('https://new.test/catalog/$i'),
      );
      sources.add(source);
      urls.add(vault.conceal(raw));
      credentials.values[source.id] = OpdsCredentials(
        username: 'reader-$i',
        password: 'basic-$i',
        url: vault,
      );
    }
    var requests = 0;
    final transport = MockClient((request) async {
      requests++;
      expect(
        request.url,
        Uri.parse('https://old.test/api/opds/private-key-0/cover'),
      );
      expect(request.headers.containsKey('authorization'), isFalse);
      return http.Response.bytes([1, 2, 3], 200);
    });
    final container = ProviderContainer(
      overrides: [
        librarySourcesProvider.overrideWith((ref) async => sources),
        opdsCredentialsRepositoryProvider.overrideWithValue(credentials),
        opdsHttpClientProvider.overrideWithValue(transport),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(transport.close);
    final provider = opdsCollectionCoverBytesProvider(urls.first);
    final subscription = container.listen(provider, (_, _) {});
    addTearDown(subscription.close);
    expect(await container.read(provider.future), [1, 2, 3]);
    expect(requests, 1);
    expect(credentials.loaded, [sources.first.id]);
  });

  test('a cover mixing source namespaces cannot choose or access an account', () async {
    final credentials = _Credentials();
    var requests = 0;
    final transport = MockClient((_) async {
      requests++;
      return http.Response('', 200);
    });
    final container = ProviderContainer(
      overrides: [
        librarySourcesProvider.overrideWith((ref) async => []),
        opdsCredentialsRepositoryProvider.overrideWithValue(credentials),
        opdsHttpClientProvider.overrideWithValue(transport),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(transport.close);
    final url = Uri.parse(
      'https://old.test/cover?token=${OpdsUrlCredentials.marker}${ids[0]}_0__&other=${OpdsUrlCredentials.marker}${ids[1]}_0__',
    );
    final provider = opdsCollectionCoverBytesProvider(url);
    final subscription = container.listen(provider, (_, _) {});
    addTearDown(subscription.close);
    await expectLater(container.read(provider.future), throwsFormatException);
    expect(requests, 0);
    expect(credentials.loaded, isEmpty);
  });
}
