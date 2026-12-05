import 'package:fbooks/application/opds/opds_credentials.dart';
import 'package:fbooks/application/opds/opds_source_manager.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/opds_fakes.dart';

void main() {
  late FakeLibrarySourceRepository sources;
  late FakeOpdsCredentialsRepository credentials;
  late FakePublicationRepository publications;
  final source = LibrarySource(
    id: 'opds:https://books.example/opds',
    kind: LibrarySourceKind.opds,
    name: 'books.example',
    endpoint: Uri.parse('https://books.example/opds'),
  );
  const originalCredentials = OpdsCredentials(
    username: 'reader',
    password: 'old',
  );

  setUp(() {
    sources = FakeLibrarySourceRepository();
    credentials = FakeOpdsCredentialsRepository();
    publications = FakePublicationRepository();
  });

  test(
    'URL credential is secured before source id and endpoint are saved',
    () async {
      final endpoint = Uri.parse('https://books.test/api/opds/private-secret');
      final manager = OpdsSourceManager(sources, credentials, publications);
      final saved = await manager.save(
        LibrarySource(
          id: 'opds:$endpoint',
          kind: LibrarySourceKind.opds,
          name: 'Private books',
          endpoint: endpoint,
        ),
        null,
        creating: true,
      );
      expect(saved.id, isNot(contains('private-secret')));
      expect(saved.endpoint.toString(), isNot(contains('private-secret')));
      expect(sources.items.single, same(saved));
      expect(
        credentials.values[saved.id]!.url!.reveal(saved.endpoint!),
        endpoint,
      );
      sources.failSave = true;
      final replacement = Uri.parse(
        'https://books.test/api/opds/rotated-secret',
      );
      await expectLater(
        manager.save(
          LibrarySource(
            id: saved.id,
            kind: saved.kind,
            name: saved.name,
            endpoint: replacement,
          ),
          null,
        ),
        throwsStateError,
      );
      expect(
        credentials.values[saved.id]!.url!.reveal(saved.endpoint!),
        endpoint,
      );
      sources.failSave = false;
      await manager.remove(saved);
      expect(credentials.values, isEmpty);
    },
  );

  test('different URL credentials can share a public endpoint while duplicate accounts are rejected', () async {
    final manager = OpdsSourceManager(sources, credentials, publications);
    Future<LibrarySource> add(String token) {
      final endpoint = Uri.parse('https://books.test/api/opds/$token');
      return manager.save(
        LibrarySource(
          id: 'opds:$endpoint',
          kind: LibrarySourceKind.opds,
          name: 'Books',
          endpoint: endpoint,
        ),
        null,
        creating: true,
      );
    }

    final first = await add('first-private-key');
    final second = await add('second-private-key');
    expect(first.id, isNot(second.id));
    expect(first.endpoint, second.endpoint);
    await expectLater(
      add('first-private-key'),
      throwsA(isA<OpdsCatalogAlreadyExists>()),
    );
    expect(sources.items.length, 2);
  });

  test('duplicate creation keeps existing credentials', () async {
    sources.items.add(source);
    credentials.values[source.id] = originalCredentials;
    final manager = OpdsSourceManager(sources, credentials, publications);
    await expectLater(
      manager.save(source, null, creating: true),
      throwsA(isA<OpdsCatalogAlreadyExists>()),
    );
    expect(credentials.values[source.id], same(originalCredentials));
  });

  test('failed edit restores credentials and retains source', () async {
    sources.items.add(source);
    sources.failSave = true;
    credentials.values[source.id] = originalCredentials;
    final manager = OpdsSourceManager(sources, credentials, publications);
    await expectLater(manager.save(source, null), throwsStateError);
    expect(credentials.values[source.id], same(originalCredentials));
    expect(sources.items.single, same(source));
  });

  test('failed removal restores credentials and can retry', () async {
    sources.items.add(source);
    sources.failDelete = true;
    credentials.values[source.id] = originalCredentials;
    final manager = OpdsSourceManager(sources, credentials, publications);
    await expectLater(manager.remove(source), throwsStateError);
    expect(credentials.values[source.id], same(originalCredentials));
    expect(sources.items.single, same(source));
    sources.failDelete = false;
    await manager.remove(source);
    expect(credentials.values, isEmpty);
    expect(sources.items, isEmpty);
  });
  test('duplicate endpoint with a previously edited id is rejected', () async {
    sources.items.add(
      LibrarySource(
        id: 'original-id',
        kind: LibrarySourceKind.opds,
        name: source.name,
        endpoint: source.endpoint,
      ),
    );
    final manager = OpdsSourceManager(sources, credentials, publications);
    await expectLater(
      manager.save(source, null, creating: true),
      throwsA(isA<OpdsCatalogAlreadyExists>()),
    );
    expect(sources.items.single.id, 'original-id');
  });

  test('secure storage failure leaves database configuration intact', () async {
    sources.items.add(source);
    credentials.values[source.id] = originalCredentials;
    credentials.failWrite = true;
    final manager = OpdsSourceManager(sources, credentials, publications);
    await expectLater(manager.save(source, null), throwsStateError);
    await expectLater(manager.remove(source), throwsStateError);
    expect(sources.items.single, same(source));
    expect(credentials.values[source.id], same(originalCredentials));
  });
  test('rotating URL credential preserves old references and detects duplicate current endpoint', () async {
    final manager = OpdsSourceManager(sources, credentials, publications);
    final firstEndpoint = Uri.parse(
      'https://books.test/api/opds/old-private-key',
    );
    final first = await manager.save(
      LibrarySource(
        id: 'opds:$firstEndpoint',
        kind: LibrarySourceKind.opds,
        name: 'Books',
        endpoint: firstEndpoint,
      ),
      null,
      creating: true,
    );
    final nextEndpoint = Uri.parse(
      'https://books.test/api/opds/new-private-key',
    );
    final next = await manager.save(
      LibrarySource(
        id: first.id,
        kind: first.kind,
        name: first.name,
        endpoint: nextEndpoint,
      ),
      null,
    );
    final vault = credentials.values[next.id]!.url!;
    expect(next.id, first.id);
    expect(vault.reveal(first.endpoint!), firstEndpoint);
    expect(vault.reveal(next.endpoint!), nextEndpoint);
    await expectLater(
      manager.save(
        LibrarySource(
          id: 'opds:$nextEndpoint',
          kind: first.kind,
          name: 'Duplicate',
          endpoint: nextEndpoint,
        ),
        null,
        creating: true,
      ),
      throwsA(isA<OpdsCatalogAlreadyExists>()),
    );
    expect(sources.items, hasLength(1));
  });
}
