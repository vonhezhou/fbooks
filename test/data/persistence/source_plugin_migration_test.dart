import 'package:drift/native.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('v17 新增可空插件定义而不改已有来源和书籍', () async {
    final db = LocalDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await db.customStatement(
      "INSERT INTO stored_library_sources(id,kind,name,created_at) VALUES('s','opds','Library',0)",
    );
    await db.customStatement(
      "INSERT INTO stored_publications(id,source_id,title,format,created_at,updated_at) VALUES('b','s','Book','epub',0,0)",
    );
    final before =
        (await db.customSelect('SELECT * FROM stored_publications').getSingle())
            .data;
    await db.customStatement(
      'ALTER TABLE stored_library_sources DROP COLUMN plugin_manifest',
    );
    await db.migration.onUpgrade(db.createMigrator(), 17, 18);
    expect(
      (await db.customSelect('SELECT * FROM stored_publications').getSingle())
          .data,
      before,
    );
    expect(
      (await db
              .customSelect(
                'SELECT plugin_manifest FROM stored_library_sources',
              )
              .getSingle())
          .data['plugin_manifest'],
      isNull,
    );
  });
}
