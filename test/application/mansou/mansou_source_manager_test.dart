import 'package:fbooks/application/mansou/mansou_source_manager.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/mansou_fakes.dart';
import '../../support/opds_fakes.dart';

void main() {
  late FakeLibrarySourceRepository sources;
  late MemoryMansouTokens tokens;
  late MemoryMansouPublications publications;
  late MansouSourceManager manager;
  setUp(() {
    sources = FakeLibrarySourceRepository();
    tokens = MemoryMansouTokens();
    publications = MemoryMansouPublications();
    manager = MansouSourceManager(sources, tokens, publications);
  });
  tearDown(() => publications.close());

  test(
    'normalizes server configuration and stores token independently',
    () async {
      final source = await manager.save(
        'https://server.example/api/v1',
        ' secret ',
      );
      expect(source.kind, LibrarySourceKind.mansou);
      expect(source.endpoint.toString(), 'https://server.example/');
      expect(tokens.values[source.id], 'secret');
      expect(source.endpoint.toString(), isNot(contains('secret')));
      final updated = await manager.save(
        'https://updated.example/',
        '',
        previous: source,
      );
      expect(updated.id, source.id);
      expect(tokens.values, isEmpty);
      await manager.remove(updated);
      expect(sources.items, isEmpty);
    },
  );

  test('duplicate configuration retains original token', () async {
    final source = await manager.save('https://server.example/', 'secret');
    await expectLater(
      manager.save('https://server.example/api/v1', ''),
      throwsA(isA<MansouSourceAlreadyExists>()),
    );
    expect(tokens.values[source.id], 'secret');
  });

  test('database failures restore tokens on edit and removal', () async {
    final source = await manager.save('https://server.example/', 'secret');
    sources.failSave = true;
    await expectLater(
      manager.save('https://changed.example/', 'changed', previous: source),
      throwsStateError,
    );
    expect(tokens.values[source.id], 'secret');
    sources.failDelete = true;
    await expectLater(manager.remove(source), throwsStateError);
    expect(tokens.values[source.id], 'secret');
    expect(sources.items.single.endpoint, source.endpoint);
  });

  test('secure storage failure keeps source configuration intact', () async {
    final source = await manager.save('https://server.example/', 'secret');
    tokens.failWrite = true;
    await expectLater(manager.remove(source), throwsStateError);
    expect(sources.items, hasLength(1));
    expect(tokens.values[source.id], 'secret');
  });

  test(
    'downloaded books protect their source configuration from removal',
    () async {
      final source = await manager.save('https://server.example/', 'secret');
      publications.items.add(
        Publication(
          id: 'book',
          source: source,
          title: 'Book',
          format: PublicationFormat.text,
        ),
      );
      await expectLater(
        manager.remove(source),
        throwsA(isA<MansouSourceHasPublications>()),
      );
      expect(sources.items, hasLength(1));
      expect(tokens.values[source.id], 'secret');
    },
  );
}
