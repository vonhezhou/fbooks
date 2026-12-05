import 'package:drift/native.dart';
import 'package:fbooks/data/persistence/drift_library_source_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('editing a source retains its original creation time', () async {
    final database = LocalDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final createdAt = DateTime(2020, 1, 2);
    await database
        .into(database.storedLibrarySources)
        .insert(
          StoredLibrarySourcesCompanion.insert(
            id: 'opds:example',
            kind: LibrarySourceKind.opds.name,
            name: 'Original catalog',
            createdAt: createdAt,
          ),
        );
    final repository = DriftLibrarySourceRepository(database);
    final source = LibrarySource(
      id: 'opds:example',
      kind: LibrarySourceKind.opds,
      name: 'Renamed catalog',
      endpoint: Uri.parse('https://books.example.org/opds'),
    );

    await repository.save(source);

    final stored = await database
        .select(database.storedLibrarySources)
        .getSingle();
    expect(stored.createdAt, createdAt);
    expect(stored.name, source.name);
    expect(stored.endpoint, source.endpoint.toString());
  });

  test('persists an OPDS source endpoint', () async {
    final database = LocalDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = DriftLibrarySourceRepository(database);
    final source = LibrarySource(
      id: 'opds:example',
      kind: LibrarySourceKind.opds,
      name: 'Example catalog',
      endpoint: Uri.parse('https://books.example.org/opds'),
    );

    await repository.save(source);
    final sources = await repository.listSources();

    expect(sources, hasLength(1));
    expect(sources.single.endpoint, source.endpoint);
  });
}
