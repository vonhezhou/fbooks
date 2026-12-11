import 'package:drift/native.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('v16 到 v17 显式迁移保留位置并建立同步外键及删除级联', () async {
    final db = LocalDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await db.customSelect('SELECT 1').get();
    await db.customStatement(
      "INSERT INTO stored_library_sources (id,kind,name,created_at) VALUES ('s','kavita','Kavita',0)",
    );
    await db.customStatement(
      "INSERT INTO stored_publications (id,source_id,title,format,created_at,updated_at) VALUES ('b','s','Book','comicArchive',0,0)",
    );
    await db.customStatement(
      "INSERT INTO stored_reading_progresses (publication_id,locator_type,locator_value,updated_at) VALUES ('b','comic-page','1',0)",
    );
    final before =
        (await db
                .customSelect('SELECT * FROM stored_reading_progresses')
                .getSingle())
            .data;
    await db.customStatement('DROP TABLE stored_kavita_syncs');
    await db.migration.onUpgrade(db.createMigrator(), 16, 17);
    expect(
      (await db
              .customSelect('SELECT * FROM stored_reading_progresses')
              .getSingle())
          .data,
      before,
    );
    expect(
      await db.customSelect('SELECT * FROM stored_kavita_syncs').get(),
      isEmpty,
    );
    expect(
      await db
          .customSelect('PRAGMA foreign_key_list(stored_kavita_syncs)')
          .get(),
      hasLength(1),
    );
    await expectLater(
      db.customStatement(
        "INSERT INTO stored_kavita_syncs VALUES ('missing','{}')",
      ),
      throwsA(isA<Exception>()),
    );
    await db.customStatement(
      "INSERT INTO stored_kavita_syncs VALUES ('b','{}')",
    );
    await db.customStatement(
      "DELETE FROM stored_reading_progresses WHERE publication_id='b'",
    );
    await db.customStatement("DELETE FROM stored_publications WHERE id='b'");
    expect(
      await db.customSelect('SELECT * FROM stored_kavita_syncs').get(),
      isEmpty,
    );
  });
}
