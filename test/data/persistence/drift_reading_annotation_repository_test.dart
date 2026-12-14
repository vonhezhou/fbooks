import '../../support/drop_publication_version_tables.dart';

import 'dart:io';

import 'package:drift/native.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_annotation_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_bookmark_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_bookmark.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter_test/flutter_test.dart';

const book = Publication(
  id: 'book',
  source: LibrarySource(
    id: 'local',
    kind: LibrarySourceKind.local,
    name: 'Local',
  ),
  title: 'Book',
  format: PublicationFormat.epub,
);
ReadingAnnotation annotation({
  String id = 'mark',
  String publicationId = 'book',
  int start = 2,
  String? anchorProof,
}) => ReadingAnnotation(
  id: id,
  publicationId: publicationId,
  locator: TextOffsetLocator(
    chapterIndex: 1,
    offset: 0,
    textRange: TextRange(
      chapterKey: 'chapter',
      revision: 'r1',
      start: start,
      end: start + 3,
    ),
  ),
  quote: '原文\n片段',
  color: AnnotationColor.yellow,
  note: '',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  anchorProof: anchorProof,
);

void main() {
  test('v8 migration preserves publications and bookmarks and adds persistent annotations', () async {
    final directory = await Directory.systemTemp.createTemp(
      'fbooks-annotation-migration-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/library.sqlite');
    final old = LocalDatabase.forTesting(NativeDatabase(file));
    await DriftPublicationRepository(old).save(book);
    await DriftReadingBookmarkRepository(old).add(
      ReadingBookmark(
        id: 'bookmark',
        publicationId: 'book',
        name: 'Original',
        locator: const PdfPageLocator(3),
        createdAt: DateTime(2026),
      ),
    );
    await old.customStatement('DROP TABLE stored_reading_sessions');
    await old.customStatement('DROP TABLE stored_reading_statistics_states');
    await old.customStatement('DROP TABLE stored_backup_restores');
    await old.customStatement('DROP TABLE stored_reading_annotations');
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
    await old.customStatement('PRAGMA user_version = 8');
    await old.close();
    final database = LocalDatabase.forTesting(NativeDatabase(file));
    expect(
      (await DriftPublicationRepository(database).findById('book'))!.title,
      'Book',
    );
    expect(
      (await DriftReadingBookmarkRepository(database).list('book')).single.name,
      'Original',
    );
    final repository = DriftReadingAnnotationRepository(database);
    expect(await repository.list('book'), isEmpty);
    await repository.save(annotation());
    expect(
      (await database.customSelect('PRAGMA user_version').getSingle())
          .data['user_version'],
      18,
    );
    await database.close();
    final reopened = LocalDatabase.forTesting(NativeDatabase(file));
    addTearDown(reopened.close);
    final restored = (await DriftReadingAnnotationRepository(
      reopened,
    ).list('book')).single;
    expect(restored.quote, '原文\n片段');
    expect((restored.locator as TextOffsetLocator).textRange!.start, 2);
  });

  group('annotation repository', () {
    late LocalDatabase database;
    late DriftReadingAnnotationRepository repository;
    setUp(() async {
      database = LocalDatabase.forTesting(NativeDatabase.memory());
      repository = DriftReadingAnnotationRepository(database);
      await DriftPublicationRepository(database).save(book);
    });
    tearDown(() => database.close());

    test('one cross-chapter annotation stays one row through retry edit and deletion and cannot move its second range', () async {
      final time = DateTime.utc(2026, 11, 25);
      ReadingAnnotation note({int secondEnd = 6}) => ReadingAnnotation(
        id: 'one-multi',
        publicationId: book.id,
        locator: TextMultiChapterLocator([
          TextOffsetLocator(
            chapterIndex: 0,
            offset: 0,
            textRange: TextRange(
              chapterKey: 'a',
              revision: 'ra',
              start: 4,
              end: 8,
            ),
          ),
          TextOffsetLocator(
            chapterIndex: 1,
            offset: 0,
            textRange: TextRange(
              chapterKey: 'b',
              revision: 'rb',
              start: 0,
              end: secondEnd,
            ),
          ),
        ]),
        quote: 'Next\nSecond',
        color: AnnotationColor.yellow,
        note: '',
        createdAt: time,
        updatedAt: time,
      );
      final original = note();
      await repository.save(original);
      await repository.save(original);
      await repository.save(
        original.edit(
          color: AnnotationColor.blue,
          note: 'One edited note',
          updatedAt: time.add(const Duration(hours: 1)),
        ),
      );
      await expectLater(
        repository.save(note(secondEnd: 7)),
        throwsArgumentError,
      );
      final restored = (await repository.list(book.id)).single;
      expect(restored.id, original.id);
      expect(restored.quote, original.quote);
      expect(restored.note, 'One edited note');
      expect(restored.color, AnnotationColor.blue);
      expect(restored.createdAt.toUtc(), original.createdAt.toUtc());
      expect(
        (restored.locator as TextMultiChapterLocator)
            .ranges
            .last
            .textRange!
            .end,
        6,
      );
      await repository.delete(book.id, restored.id);
      expect(await repository.list(book.id), isEmpty);
    });

    test(
      'PDF ranges retain one multi-page annotation through edits and retries',
      () async {
        final now = DateTime(2026);
        final original = ReadingAnnotation(
          id: 'pdf-range',
          publicationId: book.id,
          locator: PdfPageLocator(
            2,
            textRanges: [
              PdfTextRange(pageNumber: 2, revision: 'page2', start: 3, end: 15),
              PdfTextRange(pageNumber: 3, revision: 'page3', start: 0, end: 9),
            ],
          ),
          quote: 'PDF text',
          color: AnnotationColor.yellow,
          note: '',
          createdAt: now,
          updatedAt: now,
        );
        await repository.save(original);
        await repository.save(original);
        await repository.save(
          original.edit(
            color: AnnotationColor.pink,
            note: 'PDF note',
            updatedAt: DateTime(2026, 11),
          ),
        );
        final restored = (await repository.list(book.id)).single;
        final locator = restored.locator as PdfPageLocator;
        expect(locator.textRanges.map((r) => r.pageNumber), [2, 3]);
        expect(locator.textRanges.first.start, 3);
        expect(restored.note, 'PDF note');
        expect(restored.color, AnnotationColor.pink);
        await repository.delete(book.id, restored.id);
        expect(await repository.list(book.id), isEmpty);
      },
    );

    test('save retries are idempotent and edits preserve the source and creation time', () async {
      final original = annotation();
      await repository.save(original);
      await repository.save(original);
      expect(await repository.list('book'), hasLength(1));
      await repository.save(
        original.edit(
          color: AnnotationColor.blue,
          note: 'A note\nSecond line',
          updatedAt: DateTime(2026, 11),
        ),
      );
      final restored = (await repository.list('book')).single;
      expect(restored.color, AnnotationColor.blue);
      expect(restored.note, 'A note\nSecond line');
      expect(restored.createdAt, original.createdAt);
      expect((restored.locator as TextOffsetLocator).textRange!.start, 2);
    });

    test('opaque proof survives edits and cannot be added, replaced or removed on an existing annotation', () async {
      const raw = ' {"version":99,"payload":"原始未知证据"} ';
      final original = annotation(anchorProof: raw);
      await repository.save(original);
      await repository.save(
        original.edit(
          color: AnnotationColor.green,
          note: 'new note',
          updatedAt: DateTime.utc(2027),
        ),
      );
      var restored = (await repository.list('book')).single;
      expect(restored.anchorProof, raw);
      for (final replacement in [null, '{"version":100}']) {
        await expectLater(
          repository.save(annotation(anchorProof: replacement)),
          throwsArgumentError,
        );
      }
      restored = (await repository.list('book')).single;
      expect(restored.anchorProof, raw);
      expect(restored.note, 'new note');
      await repository.delete('book', restored.id);
      await repository.save(annotation());
      await expectLater(
        repository.save(annotation(anchorProof: raw)),
        throwsArgumentError,
      );
      expect((await repository.list('book')).single.anchorProof, isNull);
    });

    test('editing legacy JSON retains original locator bytes and unknown fields', () async {
      await repository.save(annotation());
      final row = await database
          .customSelect('SELECT locator_value FROM stored_reading_annotations')
          .getSingle();
      final raw =
          ' ${row.data['locator_value'].toString().replaceFirst('{', '{"futureField":"retained",')} ';
      await database.customStatement(
        'UPDATE stored_reading_annotations SET locator_value = ?',
        [raw],
      );
      final loaded = (await repository.list('book')).single;
      await repository.save(
        loaded.edit(
          color: AnnotationColor.blue,
          note: 'edited',
          updatedAt: DateTime.utc(2027),
        ),
      );
      final restored = await database
          .customSelect(
            'SELECT locator_value,note FROM stored_reading_annotations',
          )
          .getSingle();
      expect(restored.data['locator_value'], raw);
      expect(restored.data['note'], 'edited');
      await expectLater(
        repository.save(annotation(start: 9)),
        throwsArgumentError,
      );
    });

    test(
      'updates cannot move a range or cross publication boundaries',
      () async {
        await repository.save(annotation());
        await expectLater(
          repository.save(annotation(start: 5)),
          throwsArgumentError,
        );
        await expectLater(
          repository.save(annotation(publicationId: 'other')),
          throwsArgumentError,
        );
        await repository.delete('other', 'mark');
        expect(await repository.list('book'), hasLength(1));
      },
    );

    test(
      'SQLite write failures keep old data and allow retry and deletion',
      () async {
        await repository.save(annotation());
        final edited = annotation().edit(
          color: AnnotationColor.pink,
          note: 'Keep me',
          updatedAt: DateTime(2026, 11),
        );
        await database.customStatement('PRAGMA query_only = ON');
        await expectLater(repository.save(edited), throwsA(isA<Exception>()));
        await expectLater(
          repository.delete('book', 'mark'),
          throwsA(isA<Exception>()),
        );
        expect((await repository.list('book')).single.note, '');
        await database.customStatement('PRAGMA query_only = OFF');
        await repository.save(edited);
        expect((await repository.list('book')).single.note, 'Keep me');
        await repository.delete('book', 'mark');
        await repository.delete('book', 'mark');
        expect(await repository.list('book'), isEmpty);
      },
    );

    test(
      'publication deletion clears its annotations in the same transaction',
      () async {
        await repository.save(annotation());
        await DriftPublicationRepository(database).delete('book');
        expect(await repository.list('book'), isEmpty);
      },
    );
  });
}
