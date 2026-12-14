import 'package:drift/native.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late LocalDatabase database;

  setUp(() {
    database = LocalDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() => database.close());

  test('persists and restores a comic reading position', () async {
    const publication = Publication(
      id: 'comic-1',
      source: LibrarySource(
        id: 'local-library',
        kind: LibrarySourceKind.local,
        name: 'Local library',
      ),
      title: 'Sample comic',
      format: PublicationFormat.comicArchive,
    );
    await DriftPublicationRepository(database).save(publication);
    final repository = DriftReadingProgressRepository(database);

    await repository.save(
      ReadingProgress(
        publicationId: publication.id,
        locator: const ComicPageLocator(
          12,
          documentRevision: 'revision',
          pageFingerprint: 'zip-crc32-v1:123:456',
        ),
        progression: 0.65,
        updatedAt: DateTime(2026, 8, 26),
      ),
    );
    final restored = await repository.load(publication.id);

    expect(restored, isNotNull);
    expect(restored!.locator, isA<ComicPageLocator>());
    expect((restored.locator as ComicPageLocator).pageIndex, 12);
    expect((restored.locator as ComicPageLocator).documentRevision, 'revision');
    expect(
      (restored.locator as ComicPageLocator).pageFingerprint,
      'zip-crc32-v1:123:456',
    );
    expect(restored.progression, 0.65);
  });

  test('persists and restores a text chapter locator', () async {
    const publication = Publication(
      id: 'text-1',
      source: LibrarySource(
        id: 'local-library',
        kind: LibrarySourceKind.local,
        name: 'Local library',
      ),
      title: 'Sample text',
      format: PublicationFormat.epub,
    );
    await DriftPublicationRepository(database).save(publication);
    final repository = DriftReadingProgressRepository(database);

    await repository.save(
      ReadingProgress(
        publicationId: publication.id,
        locator: const TextOffsetLocator(chapterIndex: 4, offset: 0),
        updatedAt: DateTime(2026, 8, 26),
      ),
    );
    final restored = await repository.load(publication.id);

    expect(restored!.locator, isA<TextOffsetLocator>());
    expect((restored.locator as TextOffsetLocator).chapterIndex, 4);
    expect(restored.progression, isNull);
  });
  test('stores a nonempty text range without schema changes', () async {
    final repository = DriftReadingProgressRepository(database);
    await repository.save(
      ReadingProgress(
        publicationId: 'range-book',
        locator: TextOffsetLocator(
          chapterIndex: 1,
          offset: 80,
          textRange: TextRange(
            chapterKey: 'epub:chapter.xhtml#',
            revision: 'r1',
            start: 8,
            end: 20,
          ),
        ),
        updatedAt: DateTime(2026),
      ),
    );
    final restored =
        (await repository.load('range-book'))!.locator as TextOffsetLocator;
    expect(restored.textRange!.chapterKey, 'epub:chapter.xhtml#');
    expect((restored.textRange!.start, restored.textRange!.end), (8, 20));
    expect(
      (await database.customSelect('PRAGMA user_version').getSingle())
          .data['user_version'],
      18,
    );
  });
  test(
    'v6 migration retains old reading positions and adds nullable progression',
    () async {
      await database.close();
      final migrated = database = LocalDatabase.forTesting(
        NativeDatabase.memory(
          setup: (raw) {
            raw.execute(
              'CREATE TABLE stored_reading_progresses (publication_id TEXT NOT NULL PRIMARY KEY, locator_type TEXT NOT NULL, locator_value TEXT NOT NULL, updated_at INTEGER NOT NULL)',
            );
            raw.execute(
              "INSERT INTO stored_reading_progresses VALUES ('legacy', 'text-offset', '4:200:8:12', 0)",
            );
            raw.execute(
              'CREATE TABLE stored_publications (id TEXT PRIMARY KEY)',
            );
            raw.execute(
              'CREATE TABLE stored_library_sources (id TEXT PRIMARY KEY, kind TEXT NOT NULL, name TEXT NOT NULL, endpoint TEXT, created_at INTEGER NOT NULL)',
            );
            raw.execute('PRAGMA user_version = 6');
          },
        ),
      );
      await migrated.customSelect('SELECT 1').get();
      expect(
        (await migrated.customSelect('PRAGMA user_version').getSingle())
            .data['user_version'],
        18,
      );
      final repository = DriftReadingProgressRepository(migrated);
      final progress = (await repository.load('legacy'))!;
      expect(progress.progression, isNull);
      final position = progress.locator as TextOffsetLocator;
      expect(
        (
          position.chapterIndex,
          position.offset,
          position.paragraphIndex,
          position.characterOffset,
        ),
        (4, 200, 8, 12),
      );
      await repository.save(
        ReadingProgress(
          publicationId: 'legacy',
          locator: position,
          updatedAt: DateTime(2026),
          progression: .4,
        ),
      );
      expect((await repository.load('legacy'))!.progression, .4);
    },
  );
}
