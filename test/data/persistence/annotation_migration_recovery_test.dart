import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:fbooks/application/library/annotation_difference_migration.dart';
import 'package:fbooks/application/reader/annotation_resolver.dart';
import 'package:fbooks/data/backup/local_library_backup.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_version_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_annotation_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/publication/publication_version.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/annotation_difference_fixture.dart';
import '../../support/annotation_cfi_recovery_contract.dart';

PublicationVersionOperation _operation(AnnotationDifferencePlan plan) =>
    PublicationVersionOperation(
      id: plan.id,
      publicationId: 'book',
      kind: 'annotation-difference',
      state: 'committed',
      payloadJson: '{}',
      createdAt: DateTime.utc(2026, 12, 11),
    );

void main() {
  late AnnotationDifferenceFixture fixture;
  setUp(() async {
    fixture = AnnotationDifferenceFixture();
    await fixture.init();
  });
  tearDown(() => fixture.close());

  test('独立读连接持有快照时确认失败无残留，释放后新计划完整提交且竞争旧计划失效', () async {
    await fixture.seed();
    final blocked = await fixture.plan();
    final competing = await fixture.plan();
    final stamps = await fixture.stamps();
    final peer = LocalDatabase.forTesting(
      NativeDatabase(File('${fixture.root.path}/library.sqlite')),
    );
    final repository = DriftPublicationVersionRepository(peer);
    final ready = Completer<void>();
    final release = Completer<void>();
    Future<void>? reader;
    try {
      await repository.head('book');
      reader = peer.transaction(() async {
        expect(await repository.bindings('book'), isEmpty);
        ready.complete();
        await release.future;
        expect(await repository.bindings('book'), isEmpty);
      });
      await Future.any([ready.future, reader]);
      expect(ready.isCompleted, isTrue);
      await expectLater(
        fixture.migration.applyUnchanged(blocked),
        throwsA(
          isA<SqliteException>().having((e) => e.resultCode, 'SQLITE_BUSY', 5),
        ),
      );
      expect(await fixture.repository.bindings('book'), isEmpty);
      expect(await fixture.operationCount(blocked.id), 0);
      expect(await fixture.stamps(), stamps);
      release.complete();
      await reader;
      // 竞争已解除；重新分析后正式提交，不重试失败的事务来掩盖锁错误。
      final recovered = await fixture.plan();
      await fixture.migration.applyUnchanged(recovered);
      await expectLater(
        repository.confirmBatch(competing.automatic, _operation(competing)),
        throwsA(isA<PublicationVersionConflict>()),
      );
      final bindings = await repository.bindings('book');
      expect(
        bindings.map((b) => b.id).toSet(),
        recovered.automatic.map((p) => p.binding.id).toSet(),
      );
      expect(await fixture.operationCount(recovered.id), 1);
      expect(await fixture.operationCount(competing.id), 0);
      expect(await fixture.stamps(), stamps);
      expect(await repository.unfinishedOperations(), isEmpty);
    } finally {
      if (!release.isCompleted) release.complete();
      try {
        await reader;
      } finally {
        await peer.close();
      }
    }
  });

  test('日志写入遭数据库拒绝时全部绑定回滚，解除故障后提交并重开仍可严格解析', () async {
    await fixture.seed();
    final plan = await fixture.plan();
    final stamps = await fixture.stamps();
    await fixture.db.customStatement('''
      CREATE TRIGGER ann05_reject_operation
      BEFORE INSERT ON stored_publication_version_operations
      BEGIN SELECT RAISE(ABORT, 'ann05 controlled operation failure'); END
    ''');
    await expectLater(
      fixture.migration.applyUnchanged(plan),
      throwsA(
        isA<SqliteException>().having(
          (e) => e.resultCode,
          'SQLITE_CONSTRAINT',
          19,
        ),
      ),
    );
    expect(await fixture.repository.bindings('book'), isEmpty);
    expect(await fixture.operationCount(plan.id), 0);
    expect(await fixture.stamps(), stamps);
    await fixture.db.customStatement('DROP TRIGGER ann05_reject_operation');
    await fixture.migration.applyUnchanged(plan);
    await fixture.db.close();
    fixture.db = LocalDatabase.forTesting(
      NativeDatabase(File('${fixture.root.path}/library.sqlite')),
    );
    fixture.repository = DriftPublicationVersionRepository(fixture.db);
    fixture.books = DriftPublicationRepository(fixture.db);
    fixture.annotations = DriftReadingAnnotationRepository(fixture.db);
    final bindings = await fixture.repository.bindings('book');
    expect(bindings, hasLength(2));
    expect(await fixture.operationCount(plan.id), 1);
    final target = await fixture.openTarget();
    try {
      for (final binding in bindings) {
        final original = plan.entries
            .singleWhere((p) => p.original.id == binding.annotationId)
            .original;
        final resolution = await AnnotationResolver(
          reader: target,
          codec: differenceCodec,
        ).resolve(binding.project(original));
        expect(resolution.isValid, isTrue);
      }
    } finally {
      await target.close();
    }
    expect(await fixture.repository.unfinishedOperations(), isEmpty);
  });
  test('跨章迁移 CFI 经含书备份、路径重建与新连接后保持原证明及严格范围', () async {
    SharedPreferences.setMockInitialValues({});
    await fixture.seedEpub();
    final plan = await fixture.plan();
    await fixture.migration.applyUnchanged(plan);

    final before = await recoveredAnnotationCfis(fixture.db);
    final migrated = (before['cross'] as Map)['migrationTarget'] as Map;
    expect(migrated['cfis'], hasLength(2));
    expect(migrated['quote'], 'First target\nSecond target');
    final archive = await LocalLibraryBackup(
      fixture.db,
      root: () async => fixture.root,
      temporary: () async => fixture.root,
    ).create(includeBooks: true);
    final file = File('${fixture.root.path}/restored-cfi.sqlite');
    var restored = LocalDatabase.forTesting(NativeDatabase(file));
    try {
      final backup = LocalLibraryBackup(
        restored,
        root: () async => Directory('${fixture.root.path}/restored-cfi-app'),
        temporary: () async => fixture.root,
      );
      await backup.restore((await backup.inspect(archive)).id);
      await restored.close();
      restored = LocalDatabase.forTesting(NativeDatabase(file));
      final after = await recoveredAnnotationCfis(restored);
      expect(jsonEncode(after), jsonEncode(before));
      final originals = await fixture.annotations.list('book');
      final copies = await DriftReadingAnnotationRepository(restored)
          .list('book');
      expect(copies.single.anchorProof, originals.single.anchorProof);
      expect(copies.single.quote, originals.single.quote);
      expect(copies.single.note, originals.single.note);
      final expected = File('${fixture.root.path}/fresh-process-expected.json');
      await expected.writeAsString(
        jsonEncode({
          'cfis': after,
          'annotations': [
            for (final a in copies)
              {
                'id': a.id,
                'quote': a.quote,
                'note': a.note,
                'proof': a.anchorProof,
              },
          ],
        }),
      );
      final process = await Process.run(File('tool/flutter').absolute.path, [
        'test',
        '--no-pub',
        'test/support/annotation_migration_restart_probe.dart',
        '--dart-define=ANN05_DATABASE=${file.path}',
        '--dart-define=ANN05_EXPECTED=${expected.path}',
      ]);
      final logs = await Directory.systemTemp.createTemp(
        'fbooks-ann05-fresh-process-',
      );
      final log = File('${logs.path}/result.log');
      await log.writeAsString('${process.stdout}\n${process.stderr}');
      stdout.writeln('Annotation fresh process log: ${log.path}');
      expect(
        process.exitCode,
        0,
        reason: '${process.stdout}\n${process.stderr}',
      );
    } finally {
      await restored.close();
    }
  });
}
