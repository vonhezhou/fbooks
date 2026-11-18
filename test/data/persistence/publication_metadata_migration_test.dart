import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'v13 migration preserves publications and adds empty source/user metadata',
    () async {
      final db = LocalDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await db.customSelect('SELECT 1').get();
      await db.customStatement(
        'ALTER TABLE stored_publications DROP COLUMN metadata_json',
      );
      await db.customStatement(
        'ALTER TABLE stored_publications DROP COLUMN user_metadata_json',
      );
      await db.customStatement(
        "INSERT INTO stored_library_sources (id,kind,name,created_at) VALUES ('local','local','Local',0)",
      );
      await db.customStatement(
        "INSERT INTO stored_publications (id,source_id,title,format,created_at,updated_at) VALUES ('book','local','Original','text',0,0)",
      );
      await db.migration.onUpgrade(Migrator(db), 13, 14);
      final row = await db
          .customSelect('SELECT * FROM stored_publications')
          .getSingle();
      expect(row.data['title'], 'Original');
      expect(row.data['metadata_json'], '{}');
      expect(row.data['user_metadata_json'], '{}');
    },
  );
}
