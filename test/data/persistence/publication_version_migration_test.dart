import 'package:drift/native.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:flutter_test/flutter_test.dart';

const versionTables = [
  'stored_annotation_version_bindings',
  'stored_version_progresses',
  'stored_publication_version_heads',
  'stored_publication_versions',
  'stored_publication_version_operations',
];

void main() {
  test('explicit v15 to v16 migration preserves opaque historical records without inventing versions', () async {
    final db = LocalDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await db.customSelect('SELECT 1').get();
    await db.customStatement(
      "INSERT INTO stored_library_sources (id,kind,name,created_at) VALUES ('local','local','Local',0)",
    );
    await db.customStatement(
      "INSERT INTO stored_publications (id,source_id,title,format,created_at,updated_at) VALUES ('book','local','Original','epub',0,0)",
    );
    await db.customStatement(
      'INSERT INTO stored_reading_annotations (id,publication_id,locator_type,locator_value,quote,color,note,created_at,updated_at,anchor_proof) VALUES (?,?,?,?,?,?,?,?,?,?)',
      [
        'old',
        'book',
        'future-locator',
        ' {"opaque":true} ',
        'a part',
        'blue',
        'note',
        11,
        12,
        ' {"version":99} ',
      ],
    );
    final original =
        (await db
                .customSelect('SELECT * FROM stored_reading_annotations')
                .getSingle())
            .data;
    for (final name in versionTables) {
      await db.customStatement('DROP TABLE $name');
    }
    await db.migration.onUpgrade(db.createMigrator(), 15, 16);
    expect(
      (await db
              .customSelect('SELECT * FROM stored_reading_annotations')
              .getSingle())
          .data,
      original,
    );
    for (final name in versionTables) {
      expect(await db.customSelect('SELECT * FROM $name').get(), isEmpty);
    }
    expect(
      await db
          .customSelect('PRAGMA foreign_key_list(stored_publication_versions)')
          .get(),
      hasLength(1),
    );
    expect(
      await db
          .customSelect(
            'PRAGMA foreign_key_list(stored_publication_version_heads)',
          )
          .get(),
      hasLength(2),
    );
    await expectLater(
      db.customStatement(
        "INSERT INTO stored_publication_version_heads (publication_id,version_id,generation) VALUES ('book','nonexistent',1)",
      ),
      throwsA(isA<Exception>()),
    );
    expect(
      await db
          .customSelect('SELECT * FROM stored_publication_version_heads')
          .get(),
      isEmpty,
    );
  });
}
