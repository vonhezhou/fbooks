import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:fbooks/data/persistence/drift_reading_annotation_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:flutter_test/flutter_test.dart';

import 'annotation_cfi_recovery_contract.dart';

// 由恢复契约测试在独立 Flutter test 进程中显式运行，不属于默认测试入口。
void main() {
  test('新进程重建阅读缓存后保留恢复库的原证据与跨章 CFI', () async {
    const dbPath = String.fromEnvironment('ANN05_DATABASE');
    const expectedPath = String.fromEnvironment('ANN05_EXPECTED');
    expect(dbPath, isNotEmpty);
    expect(expectedPath, isNotEmpty);
    final expected = jsonDecode(await File(expectedPath).readAsString()) as Map;
    final db = LocalDatabase.forTesting(NativeDatabase(File(dbPath)));
    try {
      expect(await recoveredAnnotationCfis(db), expected['cfis']);
      final annotations = await DriftReadingAnnotationRepository(db)
          .list('book');
      expect([
        for (final a in annotations)
          {
            'id': a.id,
            'quote': a.quote,
            'note': a.note,
            'proof': a.anchorProof,
          },
      ], expected['annotations']);
    } finally {
      await db.close();
    }
  });
}
