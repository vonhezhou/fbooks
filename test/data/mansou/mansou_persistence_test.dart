import 'package:drift/native.dart';
import 'package:fbooks/data/mansou/secure_mansou_token_repository.dart';
import 'package:fbooks/data/persistence/drift_library_source_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('secure token can be replaced and cleared', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final repository = SecureMansouTokenRepository();
    await repository.save('server', 'private-token');
    expect(await repository.load('server'), 'private-token');
    expect(await repository.load('another-server'), isNull);
    await repository.save('server', null);
    expect(await repository.load('server'), isNull);
  });

  test(
    'Mansou sources and task identities round-trip through the existing schema',
    () async {
      final database = LocalDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final sources = DriftLibrarySourceRepository(database);
      final publications = DriftPublicationRepository(database);
      final source = LibrarySource(
        id: 'server',
        kind: LibrarySourceKind.mansou,
        name: 'Mansou',
        endpoint: Uri.parse('https://server.example/'),
      );
      final identity = Uri.parse('mansou://downloads/server/novel/task');
      await sources.save(source);
      await publications.save(
        Publication(
          id: 'book',
          source: source,
          title: 'Book',
          format: PublicationFormat.epub,
          assets: [
            PublicationAsset(
              id: 'origin',
              publicationId: 'book',
              kind: PublicationAssetKind.importedSource,
              location: identity,
            ),
          ],
        ),
      );
      expect(
        (await sources.listSources()).single.kind,
        LibrarySourceKind.mansou,
      );
      final found = await publications.findByAssetLocation(identity);
      expect(found?.source.kind, LibrarySourceKind.mansou);
      expect(found?.source.endpoint, source.endpoint);
    },
  );
}
