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
}
