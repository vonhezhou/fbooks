import 'dart:convert';
import 'dart:io';
import 'dart:async';

import 'package:drift/native.dart';
import 'package:fbooks/app/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/reader/annotation_difference_source.dart';
import 'package:fbooks/data/backup/local_library_backup.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_version_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_annotation_repository.dart';
import 'package:fbooks/application/library/annotation_difference_migration.dart';
import 'package:fbooks/application/library/publication_versions.dart';
import 'package:fbooks/application/reader/annotation_resolver.dart';
import 'package:fbooks/domain/publication/publication_version.dart';
import 'package:fbooks/domain/reading/content_difference.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/annotation_difference_fixture.dart';

void main() {
  late AnnotationDifferenceFixture fixture;
  setUp(() async {
    fixture = AnnotationDifferenceFixture();
    await fixture.init();
  });
  tearDown(() => fixture.close());

  test('真实 TXT 与 SQLite：共享章节映射、独立批量绑定及来源记录', () async {
    await fixture.seed();
    final stamps = await fixture.stamps();
    final plan = await fixture.plan();
    expect(plan.automatic, hasLength(2));
    expect(plan.computedChapters, 1);
    expect(await fixture.repository.bindings('book'), isEmpty);
    await fixture.migration.applyUnchanged(plan);
    expect(await fixture.stamps(), stamps);
    final bindings = await fixture.repository.bindings('book');
    expect(bindings, hasLength(2));
    final target = await fixture.openTarget();
    try {
      final originals = await fixture.annotations.list('book');
      for (final binding in bindings) {
        final original = originals.singleWhere(
          (a) => a.id == binding.annotationId,
        );
        expect(
          (await AnnotationResolver(
            reader: target,
            codec: differenceCodec,
          ).resolve(binding.project(original))).isValid,
          isTrue,
        );
        expect(binding.quote, original.quote);
      }
    } finally {
      await target.close();
    }
    final rows = await fixture.db
        .select(fixture.db.storedPublicationVersionOperations)
        .get();
    final operation = rows.singleWhere((row) => row.id == plan.id);
    final payload = jsonDecode(operation.payloadJson) as Map;
    expect(payload['algorithm'], AnnotationDifferenceMigration.algorithm);
    expect(payload['sourceSha256'], plan.sourceVersion.sha256);
    expect((payload['mappings'] as List), hasLength(2));
    expect(await fixture.repository.unfinishedOperations(), isEmpty);
  });

  test('原批注在预览后改变，整批回滚并保留用户编辑', () async {
    await fixture.seed();
    final plan = await fixture.plan();
    final second = plan.entries.last.original;
    await fixture.annotations.save(
      second.edit(
        color: second.color,
        note: 'Edited while preview was open',
        updatedAt: DateTime.utc(2026, 12, 10, 12),
      ),
    );
    await expectLater(
      fixture.migration.applyUnchanged(plan),
      throwsA(isA<PublicationVersionConflict>()),
    );
    expect(await fixture.repository.bindings('book'), isEmpty);
    expect(
      (await fixture.annotations.list('book'))
          .singleWhere((a) => a.id == second.id)
          .note,
      'Edited while preview was open',
    );
    expect(await fixture.operationCount(plan.id), 0);
  });

  test('事务内取消回滚已经插入的第一条绑定与操作日志', () async {
    await fixture.seed();
    final plan = await fixture.plan();
    var checks = 0;
    await expectLater(
      fixture.repository.confirmBatch(
        plan.automatic,
        PublicationVersionOperation(
          id: plan.id,
          publicationId: 'book',
          kind: 'annotation-difference',
          state: 'committed',
          payloadJson: '{}',
          createdAt: DateTime.now(),
        ),
        checkCancelled: () {
          if (++checks == 2) throw const ContentDifferenceCancelled();
        },
      ),
      throwsA(isA<ContentDifferenceCancelled>()),
    );
    expect(await fixture.repository.bindings('book'), isEmpty);
    expect(await fixture.operationCount(plan.id), 0);
  });

  test('分析取消不写数据并释放两个原件租约', () async {
    await fixture.seed();
    var cancelled = false;
    await expectLater(
      fixture.migration.prepare(
        publicationId: 'book',
        sourceVersionId: fixture.oldVersion.id,
        isCancelled: () => cancelled,
        onProgress: (_, _) => cancelled = true,
      ),
      throwsA(isA<ContentDifferenceCancelled>()),
    );
    expect(await fixture.repository.bindings('book'), isEmpty);
    final a = await fixture.files.acquireFor(fixture.oldVersion.location!);
    final b = await fixture.files.acquireFor(
      (await fixture.current()).location!,
    );
    await a.release();
    await b.release();
  });

  test('目标原件被修改，提交前拒绝且无部分绑定', () async {
    await fixture.seed();
    final plan = await fixture.plan();
    await File.fromUri(plan.targetVersion.location!)
        .writeAsString('Corrupted replacement');
    await expectLater(
      fixture.migration.applyUnchanged(plan),
      throwsA(isA<PublicationVersionConflict>()),
    );
    expect(await fixture.repository.bindings('book'), isEmpty);
  });

  test('切回同一版本仍改变代次，旧计划失效且不可重复提交', () async {
    await fixture.seed();
    final plan = await fixture.plan();
    await fixture.service.select(
      'book',
      fixture.oldVersion.id,
      plan.generation,
    );
    await fixture.service.select(
      'book',
      plan.targetVersion.id,
      plan.generation + 1,
    );
    await expectLater(
      fixture.migration.applyUnchanged(plan),
      throwsA(isA<PublicationVersionConflict>()),
    );
    final currentPlan = await fixture.plan();
    await fixture.migration.applyUnchanged(currentPlan);
    await expectLater(
      fixture.migration.applyUnchanged(currentPlan),
      throwsA(isA<PublicationVersionConflict>()),
    );
    expect(await fixture.repository.bindings('book'), hasLength(2));
  });

  test('修改和重复歧义不自动绑定；原件已清理明确无法定位', () async {
    await fixture.seed(
      updated: 'First changed phrase.\nSecond target phrase.\nSecond target phrase.\n',
    );
    final plan = await fixture.plan();
    expect(plan.automatic, isEmpty);
    expect(
      plan.entries.every(
        (e) => e.state == AnnotationDifferenceState.needsConfirmation,
      ),
      isTrue,
    );
    await fixture.service.clearOriginal(
      'book',
      fixture.oldVersion.id,
      plan.generation,
    );
    final afterCleanup = await fixture.plan();
    expect(
      afterCleanup.entries.every(
        (e) => e.reason == AnnotationDifferenceReason.originalUnavailable,
      ),
      isTrue,
    );
    expect(await fixture.repository.bindings('book'), isEmpty);
  });

  test('旧记录缺证明不由当前原件补造身份', () async {
    await fixture.seed(unproven: true);
    final plan = await fixture.plan();
    expect(
      plan.entries.every(
        (e) => e.reason == AnnotationDifferenceReason.originalUnverified,
      ),
      isTrue,
    );
    expect(plan.automatic, isEmpty);
    expect(
      (await fixture.annotations.list('book'))
          .every((a) => a.anchorProof == null),
      isTrue,
    );
  });

  test('同一段内新增重复句也不能用字符最长匹配消歧', () async {
    await fixture.seed(
      originalText: 'First target phrase. Second target phrase.',
      updated:
          'First changed phrase. Second target phrase. Second target phrase.',
    );
    final plan = await fixture.plan();
    expect(plan.automatic, isEmpty);
    expect(plan.entries.every((e) => e.targetContext != null), isTrue);
  });

  test('自动迁移撤销保留历史，再次分析不覆盖用户撤销决定', () async {
    await fixture.seed();
    final plan = await fixture.plan();
    final stamps = await fixture.stamps();
    await fixture.migration.applyUnchanged(plan);
    await fixture.migration.undoUnchanged(plan);
    final bindings = await fixture.repository.bindings('book');
    expect(bindings.every((b) => b.revokedAt != null), isTrue);
    expect(await fixture.stamps(), stamps);
    final again = await fixture.plan();
    expect(again.automatic, isEmpty);
    expect(
      again.entries.every(
        (e) => e.reason == AnnotationDifferenceReason.previousDecision,
      ),
      isTrue,
    );
  });

  test('批量撤销中一条已被新确认取代，不能撤销其他条目', () async {
    await fixture.seed();
    final plan = await fixture.plan();
    await fixture.migration.applyUnchanged(plan);
    final last = plan.entries.last;
    final target = await fixture.openTarget();
    try {
      final preview = await AnnotationVersionMigration(fixture.repository)
          .preview(
            original: last.original,
            target: last.preview!.binding.locator,
            resolver: AnnotationResolver(
              reader: target,
              codec: differenceCodec,
            ),
          );
      await fixture.repository.confirm(preview);
    } finally {
      await target.close();
    }
    await expectLater(
      fixture.migration.undoUnchanged(plan),
      throwsA(isA<PublicationVersionConflict>()),
    );
    final bindings = await fixture.repository.bindings('book');
    expect(bindings, hasLength(3));
    expect(bindings.every((b) => b.revokedAt == null), isTrue);
  });

  test('500 条受控批注：300 自动恢复、200 待确认且无误挂', () async {
    await fixture.seedMany(500);
    final baseline = ProcessInfo.currentRss;
    var sampledPeak = baseline;
    final timer = Timer.periodic(const Duration(milliseconds: 10), (_) {
      final rss = ProcessInfo.currentRss;
      if (rss > sampledPeak) sampledPeak = rss;
    });
    try {
      final watch = Stopwatch()..start();
      final plan = await fixture.plan();
      final preparationMs = watch.elapsedMilliseconds;
      expect(plan.automatic, hasLength(300));
      expect(plan.computedChapters, 1);
      expect(
        plan.entries.where(
          (e) => e.state == AnnotationDifferenceState.needsConfirmation,
        ),
        hasLength(200),
      );
      watch.reset();
      await fixture.migration.applyUnchanged(plan);
      final commitMs = watch.elapsedMilliseconds;
      final bindings = await fixture.repository.bindings('book');
      expect(bindings, hasLength(300));
      final target = await fixture.openTarget();
      var misplaced = 0;
      try {
        for (final binding in bindings) {
          final number = int.parse(binding.annotationId);
          if (number % 5 > 2 ||
              binding.quote !=
                  'stable target evidence ${number.toString().padLeft(4, '0')}' ||
              await target.readQuote(binding.locator) != binding.quote) {
            misplaced++;
          }
        }
      } finally {
        await target.close();
      }
      expect(misplaced, 0);
      final metrics = {
        'count': 500,
        'restored': 300,
        'pendingConfirmation': 200,
        'unlocatable': 0,
        'misplaced': misplaced,
        'computedChapters': plan.computedChapters,
        'prepareMs': preparationMs,
        'commitMs': commitMs,
        'baselineRssBytes': baseline,
        'sampledPeakRssBytes': sampledPeak,
        'rssSampleIntervalMs': 10,
        'scope': 'Host Flutter test process; real TXT fixed inputs and SQLite; sampled RSS, not OS lifetime peak',
      };
      final metricsDirectory = await Directory.systemTemp.createTemp(
        'fbooks-annotation-batch-metrics-',
      );
      final metricsFile = File('${metricsDirectory.path}/metrics.json');
      await metricsFile.writeAsString(jsonEncode(metrics));
      stdout.writeln('Annotation batch metrics: ${metricsFile.path}');
      // 保留实测值，不能将本机样本比例外推到真实书籍。
      // 验收数值已写独立 JSON，避免把运行日志当作唯一依据。
    } finally {
      timer.cancel();
    }
  });

  test('真实 EPUB 新增前言与章节改名后，跨章批注验证全部分段', () async {
    await fixture.seedEpub();
    final before = await fixture.stamps();
    final plan = await fixture.plan();
    expect(plan.automatic, hasLength(1));
    expect(plan.computedChapters, 2);
    final target =
        plan.automatic.single.binding.locator as TextMultiChapterLocator;
    expect(target.ranges.map((r) => r.chapterIndex), [1, 2]);
    await fixture.migration.applyUnchanged(plan);
    expect(await fixture.stamps(), before);
  });

  test('跨章批注任一分段修改不提交部分结果', () async {
    await fixture.seedEpub(changeSecond: true);
    final plan = await fixture.plan();
    expect(plan.automatic, isEmpty);
    expect(
      plan.entries.single.state,
      AnnotationDifferenceState.needsConfirmation,
    );
    expect(await fixture.repository.bindings('book'), isEmpty);
  });

  test('章节重排使跨章选文顺序反转时，必须重新选择确认', () async {
    await fixture.seedEpub(reverse: true);
    final plan = await fixture.plan();
    expect(plan.automatic, isEmpty);
    expect(
      plan.entries.single.reason,
      AnnotationDifferenceReason.rangeOrderChanged,
    );
  });

  for (final includeBooks in [true, false]) {
    test('批量迁移、撤销与依据在备份恢复和新数据库进程句柄后保持：$includeBooks', () async {
      SharedPreferences.setMockInitialValues({});
      await fixture.seed();
      final plan = await fixture.plan();
      await fixture.migration.applyUnchanged(plan);
      await fixture.repository.revoke(
        plan.automatic.first.binding.id,
        expectedGeneration: plan.generation,
      );
      final before = await fixture.repository.bindings('book');
      final sourceOperation = await (fixture.db.select(
        fixture.db.storedPublicationVersionOperations,
      )..where((o) => o.id.equals(plan.id))).getSingle();
      final archive = await LocalLibraryBackup(
        fixture.db,
        root: () async => fixture.root,
        temporary: () async => fixture.root,
      ).create(includeBooks: includeBooks);
      final dbFile = File('${fixture.root.path}/restored.sqlite');
      var restored = LocalDatabase.forTesting(NativeDatabase(dbFile));
      try {
        final importer = LocalLibraryBackup(
          restored,
          root: () async => Directory('${fixture.root.path}/restored-app'),
          temporary: () async => fixture.root,
        );
        final inspected = await importer.inspect(archive);
        await importer.restore(inspected.id);
        await importer.recover();
        await restored.close();
        restored = LocalDatabase.forTesting(NativeDatabase(dbFile));
        final repository = DriftPublicationVersionRepository(restored);
        final bindings = await repository.bindings('book');
        expect(bindings, hasLength(2));
        for (final binding in bindings) {
          final old = before.singleWhere((b) => b.id == binding.id);
          expect(binding.originalJson, old.originalJson);
          expect(binding.anchorProof, old.anchorProof);
          expect(binding.quote, old.quote);
          expect(
            binding.revokedAt?.millisecondsSinceEpoch,
            old.revokedAt?.millisecondsSinceEpoch,
          );
        }
        final operation = await (restored.select(
          restored.storedPublicationVersionOperations,
        )..where((o) => o.id.equals(plan.id))).getSingle();
        expect(operation.payloadJson, sourceOperation.payloadJson);
        expect(operation.state, 'archived');
        expect(await repository.unfinishedOperations(), isEmpty);
        final versions = await repository.list('book');
        expect(
          versions.every((v) => (v.location != null) == includeBooks),
          isTrue,
        );
        if (includeBooks) {
          final publication = (await DriftPublicationRepository(restored)
              .findById('book'))!;
          final version = versions.singleWhere(
            (v) => v.id == plan.targetVersion.id,
          );
          final source = await fixture.sources.open(publication, version);
          try {
            final binding = bindings.singleWhere((b) => b.revokedAt == null);
            final original = (await DriftReadingAnnotationRepository(
              restored,
            ).list('book')).singleWhere((a) => a.id == binding.annotationId);
            expect(
              (await AnnotationResolver(
                reader: source,
                codec: differenceCodec,
              ).resolve(binding.project(original))).isValid,
              isTrue,
            );
          } finally {
            await source.close();
          }
        }
      } finally {
        await restored.close();
      }
    });
  }

  test('正式 Provider 接线：手动修改目标后第三版自动迁移仍保留最初引文', () async {
    await fixture.seed(
      updated: 'First revised passage.\nSecond target phrase.\n',
    );
    final stamps = await fixture.stamps();
    final container = ProviderContainer(
      overrides: [
        localDatabaseProvider.overrideWithValue(fixture.db),
        publicationRepositoryProvider.overrideWithValue(fixture.books),
        publicationVersionRepositoryProvider.overrideWithValue(
          fixture.repository,
        ),
        readingAnnotationRepositoryProvider.overrideWithValue(
          fixture.annotations,
        ),
        publicationVersionsProvider.overrideWithValue(fixture.service),
        annotationDifferenceSourceFactoryProvider.overrideWithValue(
          fixture.sources.open,
        ),
      ],
    );
    addTearDown(container.dispose);
    final migration = container.read(annotationDifferenceMigrationProvider);
    final secondPlan = await migration.prepare(
      publicationId: 'book',
      sourceVersionId: fixture.oldVersion.id,
    );
    expect(secondPlan.automatic, hasLength(1));
    await migration.applyUnchanged(secondPlan);
    final source = await fixture.openTarget();
    final original = (await fixture.annotations.list('book'))
        .singleWhere((a) => a.id == 'a');
    try {
      final chapter = await source.chapter(0);
      final start = chapter.text.indexOf('First revised');
      final target = (await source.locator(
        ContentSelection(0, start, start + 13),
      ))!;
      final preview = await AnnotationVersionMigration(fixture.repository)
          .preview(
            original: original,
            target: target,
            resolver: AnnotationResolver(
              reader: source,
              codec: differenceCodec,
            ),
          );
      await fixture.repository.confirm(preview);
    } finally {
      await source.close();
    }
    final secondVersion = await fixture.current();
    final third = await File('${fixture.root.path}/third.txt').writeAsString(
      'Third preface.\nFirst revised passage.\nSecond target phrase.\n',
    );
    await fixture.service.add(
      publicationId: 'book',
      input: LocalPublicationCandidate(
        fileName: 'third.txt',
        location: third.uri,
      ),
    );
    final thirdPlan = await migration.prepare(
      publicationId: 'book',
      sourceVersionId: secondVersion.id,
    );
    expect(thirdPlan.automatic, hasLength(2));
    final moved = thirdPlan.entries.singleWhere((e) => e.original.id == 'a');
    expect(moved.original.quote, 'First target');
    expect(moved.sourceQuote, 'First revised');
    expect(moved.preview!.binding.quote, 'First revised');
    expect(
      differenceCodec.decode(moved.sourceProof!)!.source.sha256,
      secondVersion.sha256,
    );
    await migration.applyUnchanged(thirdPlan);
    expect(await fixture.stamps(), stamps);
    await fixture.service.clearOriginal(
      'book',
      fixture.oldVersion.id,
      thirdPlan.generation,
    );
    await fixture.service.clearOriginal(
      'book',
      secondVersion.id,
      thirdPlan.generation,
    );
    final target = await fixture.openTarget();
    try {
      final resolution = await AnnotationResolver(
        reader: target,
        codec: differenceCodec,
        bindingLookup: container.read(annotationVersionBindingLookupProvider),
      ).resolve(original);
      expect(resolution.isValid, isTrue);
      expect(resolution.targetQuote, 'First revised');
      expect(await fixture.repository.bindings('book'), hasLength(4));
    } finally {
      await target.close();
    }
  });
}
