import '../../support/drop_publication_version_tables.dart';

import 'dart:io';

import 'package:drift/native.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_bookmark_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/reading_bookmark.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:flutter_test/flutter_test.dart';

const publication = Publication(
  id: 'book',
  source: LibrarySource(
    id: 'local',
    kind: LibrarySourceKind.local,
    name: 'Local',
  ),
  title: 'Book',
  format: PublicationFormat.text,
);

ReadingBookmark bookmark(String id, ReadingLocator locator) => ReadingBookmark(
  id: id,
  publicationId: 'book',
  name: ' Mark $id ',
  locator: locator,
  createdAt: DateTime(2026),
);

void main() {
  late LocalDatabase database;
  late DriftReadingBookmarkRepository repository;
  test(
    'v7 migration preserves books and progress and adds durable bookmarks',
    () async {
      await database.close();
      final directory = await Directory.systemTemp.createTemp(
        'fbooks-bookmark-migration-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}/library.sqlite');
      final old = LocalDatabase.forTesting(NativeDatabase(file));
      await DriftPublicationRepository(old).save(publication);
      await DriftReadingProgressRepository(old).save(
        ReadingProgress(
          publicationId: 'book',
          locator: const TextOffsetLocator(chapterIndex: 1, offset: 32),
          updatedAt: DateTime(2026),
        ),
      );
      await old.customStatement('DROP TABLE stored_reading_sessions');
      await old.customStatement('DROP TABLE stored_reading_statistics_states');
      await old.customStatement('DROP TABLE stored_backup_restores');
      await old.customStatement('DROP TABLE stored_reading_annotations');
      await old.customStatement('DROP TABLE stored_reading_bookmarks');
      await old.customStatement('DROP TABLE IF EXISTS stored_audio_tracks');
      await old.customStatement(
        'ALTER TABLE stored_publications DROP COLUMN metadata_json',
      );
      await old.customStatement(
        'ALTER TABLE stored_publications DROP COLUMN user_metadata_json',
      );
      await dropPublicationVersionTables(old);
      await old.customStatement(
        'ALTER TABLE stored_library_sources DROP COLUMN plugin_manifest',
      );
      await old.customStatement('PRAGMA user_version = 7');
      await old.close();
      final migrated = LocalDatabase.forTesting(NativeDatabase(file));
      expect(
        (await DriftPublicationRepository(migrated).findById('book'))!.title,
        'Book',
      );
      expect(
        ((await DriftReadingProgressRepository(migrated).load('book'))!.locator
                as TextOffsetLocator)
            .offset,
        32,
      );
      final repository = DriftReadingBookmarkRepository(migrated);
      expect(await repository.list('book'), isEmpty);
      await repository.add(bookmark('first', const PdfPageLocator(4)));
      expect(
        (await migrated.customSelect('PRAGMA user_version').getSingle())
            .data['user_version'],
        18,
      );
      await migrated.close();
      final reopened = LocalDatabase.forTesting(NativeDatabase(file));
      database = reopened;
      final restored = (await DriftReadingBookmarkRepository(
        reopened,
      ).list('book')).single;
      expect(restored.name, 'Mark first');
      expect((restored.locator as PdfPageLocator).pageNumber, 4);
    },
  );

  setUp(() async {
    database = LocalDatabase.forTesting(NativeDatabase.memory());
    repository = DriftReadingBookmarkRepository(database);
    await DriftPublicationRepository(database).save(publication);
  });
  tearDown(() => database.close());

  test('stores multiple format-specific locators and scopes rename and deletion to the book', () async {
    final range = TextRange(
      chapterKey: 'chapter',
      revision: 'r1',
      start: 2,
      end: 5,
    );
    await repository.add(
      bookmark(
        'text',
        TextOffsetLocator(chapterIndex: 1, offset: 0, textRange: range),
      ),
    );
    await repository.add(
      bookmark(
        'comic',
        const ComicPageLocator(
          3,
          documentRevision: 'r1',
          pageFingerprint: 'fingerprint',
        ),
      ),
    );
    await repository.add(bookmark('pdf', const PdfPageLocator(7)));
    expect(await repository.list('book'), hasLength(3));
    await repository.rename('other', 'text', 'wrong');
    await repository.delete('other', 'text');
    await repository.rename('book', 'text', 'Renamed');
    final restored = (await repository.list('book'))
        .firstWhere((b) => b.id == 'text');
    expect(restored.name, 'Renamed');
    expect((restored.locator as TextOffsetLocator).textRange!.start, 2);
    await repository.delete('book', 'text');
    await repository.delete('book', 'text');
    expect(await repository.list('book'), hasLength(2));
  });

  test('failed writes preserve existing bookmarks and allow retry', () async {
    await repository.add(bookmark('existing', const PdfPageLocator(2)));
    await database.customStatement('PRAGMA query_only = ON');
    await expectLater(
      repository.rename('book', 'existing', 'New'),
      throwsA(isA<Exception>()),
    );
    await expectLater(
      repository.delete('book', 'existing'),
      throwsA(isA<Exception>()),
    );
    await expectLater(
      repository.add(bookmark('new', const PdfPageLocator(3))),
      throwsA(isA<Exception>()),
    );
    expect((await repository.list('book')).single.name, 'Mark existing');
    await database.customStatement('PRAGMA query_only = OFF');
    await repository.rename('book', 'existing', 'New');
    expect((await repository.list('book')).single.name, 'New');
  });

  test('rejects blank names and book deletion clears bookmarks', () async {
    await expectLater(
      repository.rename('book', 'missing', ' '),
      throwsArgumentError,
    );
    await repository.add(bookmark('one', const PdfPageLocator(1)));
    await DriftPublicationRepository(database).delete('book');
    expect(await repository.list('book'), isEmpty);
  });
}
