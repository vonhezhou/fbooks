import '../../support/drop_publication_version_tables.dart';

import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('opening a real v14 database preserves old rows and opaque proof survives a later process reopen', () async {
    final root = await Directory.systemTemp.createTemp(
      'fbooks-annotation-v14-',
    );
    addTearDown(() => root.delete(recursive: true));
    final file = File('${root.path}/library.sqlite');
    var db = LocalDatabase.forTesting(NativeDatabase(file));
    await db.customSelect('SELECT 1').get();
    await db.customStatement(
      'ALTER TABLE stored_reading_annotations DROP COLUMN anchor_proof',
    );
    await db.customStatement(
      "INSERT INTO stored_library_sources (id,kind,name,created_at) VALUES ('local','local','Local',0)",
    );
    await db.customStatement(
      "INSERT INTO stored_publications (id,source_id,title,format,created_at,updated_at) VALUES ('book','local','Original','epub',0,0)",
    );
    await db.customStatement(
      'INSERT INTO stored_reading_annotations (id,publication_id,locator_type,locator_value,quote,color,note,created_at,updated_at) VALUES (?,?,?,?,?,?,?,?,?)',
      [
        'legacy',
        'book',
        'text-range',
        '{"preserved":"locator bytes"}',
        'a part',
        'blue',
        'old note',
        11,
        12,
      ],
    );
    final before =
        (await db
                .customSelect('SELECT * FROM stored_reading_annotations')
                .getSingle())
            .data;
    await dropPublicationVersionTables(db);
    await db.customStatement(
      'ALTER TABLE stored_library_sources DROP COLUMN plugin_manifest',
    );
    await db.customStatement('PRAGMA user_version = 14');
    await db.close();
    db = LocalDatabase.forTesting(NativeDatabase(file));
    expect(
      (await db
              .customSelect('SELECT * FROM stored_reading_annotations')
              .getSingle())
          .data,
      {...before, 'anchor_proof': null},
    );
    expect(
      (await db.customSelect('PRAGMA user_version').getSingle())
          .data['user_version'],
      18,
    );
    const raw = ' {"version":99,"opaque":"原始证据"} ';
    await db.customStatement(
      'INSERT INTO stored_reading_annotations (id,publication_id,locator_type,locator_value,quote,color,note,created_at,updated_at,anchor_proof) VALUES (?,?,?,?,?,?,?,?,?,?)',
      [
        'new',
        'book',
        'text-range',
        '{"preserved":"new range"}',
        'new quote',
        'pink',
        'new note',
        21,
        22,
        raw,
      ],
    );
    await db.close();
    db = LocalDatabase.forTesting(NativeDatabase(file));
    addTearDown(db.close);
    expect(
      (await db
              .customSelect(
                "SELECT anchor_proof FROM stored_reading_annotations WHERE id = 'new'",
              )
              .getSingle())
          .data['anchor_proof'],
      raw,
    );
    expect(
      (await db
              .customSelect(
                "SELECT * FROM stored_reading_annotations WHERE id = 'legacy'",
              )
              .getSingle())
          .data,
      {...before, 'anchor_proof': null},
    );
  });
  test(
    'explicit v14 to v15 adds nullable proof without rewriting legacy data',
    () async {
      final db = LocalDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await db.customSelect('SELECT 1').get();
      await db.customStatement(
        'ALTER TABLE stored_reading_annotations DROP COLUMN anchor_proof',
      );
      await db.customStatement(
        "INSERT INTO stored_library_sources (id,kind,name,created_at) VALUES ('local','local','Local',0)",
      );
      await db.customStatement(
        "INSERT INTO stored_publications (id,source_id,title,format,created_at,updated_at) VALUES ('book','local','Original','epub',0,0)",
      );
      await db.customStatement(
        'INSERT INTO stored_reading_annotations (id,publication_id,locator_type,locator_value,quote,color,note,created_at,updated_at) VALUES (?,?,?,?,?,?,?,?,?)',
        [
          'legacy',
          'book',
          'text-range',
          '{"original":"opaque-range"}',
          'a part\n原文',
          'pink',
          '原笔记',
          11,
          12,
        ],
      );
      final before =
          (await db
                  .customSelect('SELECT * FROM stored_reading_annotations')
                  .getSingle())
              .data;
      await db.migration.onUpgrade(Migrator(db), 14, 15);
      final after =
          (await db
                  .customSelect('SELECT * FROM stored_reading_annotations')
                  .getSingle())
              .data;
      expect(after, {...before, 'anchor_proof': null});
      final columns = await db
          .customSelect('PRAGMA table_info(stored_reading_annotations)')
          .get();
      expect(
        columns
            .where((row) => row.data['name'] == 'anchor_proof')
            .single
            .data['notnull'],
        0,
      );
      expect(
        (await db
                .customSelect('SELECT title FROM stored_publications')
                .getSingle())
            .data['title'],
        'Original',
      );
    },
  );
}
