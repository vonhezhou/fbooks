import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/kavita/kavita_progress_sync.dart';
import 'package:fbooks/features/kavita/presentation/kavita_progress_sync_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/kavita_sync_fixture.dart';

void main() {
  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets('$width 宽度预览不写入、取消不写入，确认后才采用远端', (tester) async {
      final f = SyncFixture();
      await f.open();
      await f.local(0);
      addTearDown(f.close);
      f.network.remote = const KavitaRemoteProgress(2, 'server');
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [kavitaProgressSyncProvider.overrideWithValue(f.sync)],
          child: MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: KavitaProgressSyncPage(publicationId: f.publication.id),
          ),
        ),
      );
      expect(f.network.reads, 0);
      expect(f.network.writes, 0);
      await tester.tap(find.text('预览进度'));
      await tester.pumpAndSettle();
      expect(find.text('首次同步，请选择保留哪端位置。'), findsOneWidget);
      expect(find.text('第 3 页，共 3 页'), findsOneWidget);
      await tester.tap(find.text('采用服务器位置'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect((await f.store.load(f.publication.id)).record, isNull);
      await tester.tap(find.text('采用服务器位置'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '采用服务器位置'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('kavita-sync-success')), findsOneWidget);
      expect((await f.store.load(f.publication.id)).record!.localPage, 2);
      expect(f.network.writes, 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
  testWidgets('上传回执丢失展示待核实，重新预览不自动重试', (tester) async {
    final f = SyncFixture();
    await f.open();
    await f.local(1);
    addTearDown(f.close);
    f.network.loseReceipt = true;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [kavitaProgressSyncProvider.overrideWithValue(f.sync)],
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: KavitaProgressSyncPage(publicationId: f.publication.id),
        ),
      ),
    );
    await tester.tap(find.text('预览进度'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('上传本机位置'));
    await tester.pumpAndSettle();
    expect(f.network.writes, 0);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, '上传本机位置'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('kavita-sync-error')), findsOneWidget);
    expect(find.textContaining('上次上传结果尚未确认'), findsOneWidget);
    expect(f.network.writes, 1);
    await tester.tap(find.text('预览进度'));
    await tester.pumpAndSettle();
    expect(find.textContaining('上次上传结果尚未确认'), findsOneWidget);
    expect(f.network.writes, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
