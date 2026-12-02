import 'dart:async';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/backup/library_backup.dart';
import 'package:fbooks/domain/settings/app_settings.dart';
import 'package:fbooks/features/settings/presentation/backup_settings.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const plan = BackupRestorePlan(
  id: 'plan',
  summary: BackupSummary(
    publications: 2,
    annotations: 3,
    bookmarks: 4,
    files: 1,
    missingFiles: 0,
    bytes: 30,
  ),
);

class FakeBackup implements LibraryBackup {
  bool? includeBooks;
  int restored = 0;
  int discarded = 0;
  int exportsDiscarded = 0;
  int recovered = 0;
  bool failRestore = false;
  Completer<Uri>? gate;
  @override
  Future<Uri> create({required bool includeBooks}) async {
    this.includeBooks = includeBooks;
    return gate == null ? Uri.file('/tmp/backup.zip') : gate!.future;
  }

  @override
  Future<BackupRestorePlan> inspect(Uri archive) async => plan;
  @override
  Future<BackupRestoreResult> restore(String planId) async {
    if (failRestore) throw StateError('write failure');
    restored++;
    return const BackupRestoreResult(
      addedBooks: 2,
      keptBooks: 0,
      settingsPending: false,
    );
  }

  @override
  Future<void> recover() async {
    recovered++;
  }

  @override
  Future<void> discardPlan(String planId) async {
    discarded++;
  }

  @override
  Future<void> discardExport(Uri archive) async {
    exportsDiscarded++;
  }
}

class FakeExchange implements BackupFileExchange {
  Uri? picked = Uri.file('/tmp/backup.zip');
  BackupExportOutcome outcome = BackupExportOutcome.cancelled;
  @override
  Future<Uri?> pick() async => picked;
  @override
  Future<BackupExportOutcome> export(
    Uri archive, {
    required double x,
    required double y,
    required double width,
    required double height,
  }) async => outcome;
}

void main() {
  late FakeBackup backup;
  late FakeExchange exchange;
  setUp(() {
    backup = FakeBackup();
    exchange = FakeExchange();
  });
  Future<void> open(WidgetTester tester, {bool pending = false}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          libraryBackupProvider.overrideWithValue(backup),
          backupFileExchangeProvider.overrideWithValue(exchange),
          pendingBackupRestoresProvider.overrideWith(
            (ref) => Stream.value(pending ? 1 : 0),
          ),
          appSettingsProvider.overrideWith((ref) async => const AppSettings()),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: BackupSettingsTile()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ListTile));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String key) async {
    final finder = find.byKey(Key(key));
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'cancel export cleans temporary archive without a saved message',
    (tester) async {
      await open(tester);
      await tap(tester, 'backup-include-files');
      await tap(tester, 'backup-export');
      expect(backup.includeBooks, false);
      expect(backup.exportsDiscarded, 1);
      expect(find.text('Backup saved to the selected folder.'), findsNothing);
      exchange.picked = null;
      await tap(tester, 'backup-import');
      expect(find.byKey(const Key('backup-apply')), findsNothing);
    },
  );
  testWidgets('preview requires confirmation and failed restore can retry', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, 'backup-import');
    expect(backup.restored, 0);
    expect(find.byKey(const Key('backup-apply')), findsOneWidget);
    backup.failRestore = true;
    await tap(tester, 'backup-apply');
    expect(find.textContaining('write failure'), findsOneWidget);
    expect(find.text('Restoring…'), findsNothing);
    backup.failRestore = false;
    await tap(tester, 'backup-apply');
    expect(backup.restored, 1);
    expect(find.byKey(const Key('backup-apply')), findsNothing);
  });
  testWidgets('busy operation disables closing and repeated actions', (
    tester,
  ) async {
    backup.gate = Completer<Uri>();
    await open(tester);
    await tester.tap(find.byKey(const Key('backup-export')));
    await tester.pump();
    expect(
      tester
          .widget<OutlinedButton>(find.byKey(const Key('backup-import')))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.close))
          .onPressed,
      isNull,
    );
    final context = tester.element(find.byType(BackupSettingsDialog));
    await Navigator.of(context).maybePop();
    await tester.pump();
    expect(find.byType(BackupSettingsDialog), findsOneWidget);
    backup.gate!.complete(Uri.file('/tmp/backup.zip'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.byType(BackupSettingsDialog), findsNothing);
  });
  testWidgets('closing a preview discards its prepared files', (tester) async {
    await open(tester);
    await tap(tester, 'backup-import');
    await tester.ensureVisible(find.byIcon(Icons.close));
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(backup.discarded, 1);
  });
  testWidgets('pending work exposes recovery retry', (tester) async {
    await open(tester, pending: true);
    await tap(tester, 'backup-retry');
    expect(backup.recovered, 1);
  });
  for (final size in [
    const Size(390, 700),
    const Size(800, 1000),
    const Size(1280, 820),
  ]) {
    testWidgets('preview fits $size', (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await open(tester);
      await tap(tester, 'backup-import');
      await tester.ensureVisible(find.byKey(const Key('backup-apply')));
      expect(tester.takeException(), isNull);
    });
  }
}
