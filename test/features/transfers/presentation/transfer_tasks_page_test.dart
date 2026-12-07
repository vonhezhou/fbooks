import 'dart:io';
import 'dart:ui' as ui;

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/transfers/transfer_tasks.dart';
import 'package:fbooks/features/transfers/presentation/transfer_tasks_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/memory_wifi_transfer.dart';
import '../../../support/source_visual_capture.dart';

void main() {
  setUpAll(loadSourcePreviewFonts);
  for (final width in [390.0, 800.0, 1280.0]) {
    for (final dark in [false, true]) {
      testWidgets(
        'filters, retry, clear and closed-page updates at $width dark=$dark',
        (tester) async {
          tester.view.physicalSize = Size(width, 900);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final service = TransferTasks();
          final wifi = MemoryWifiTransfer();
          addTearDown(service.close);
          addTearDown(wifi.close);
          final download = service.add(
            title: '远程下载的书籍.epub',
            kind: TransferKind.download,
          );
          service.update(download, TransferStage.completed);
          late final String failed;
          failed = service.add(
            title: '需要重试的书籍.txt',
            kind: TransferKind.wifi,
            retry: () async {
              service.update(failed, TransferStage.completed);
            },
            skip: () async {
              service.update(failed, TransferStage.skipped);
            },
          );
          service.update(failed, TransferStage.failed);
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                transferTasksProvider.overrideWithValue(service),
                wifiTransferProvider.overrideWithValue(wifi),
              ],
              child: MaterialApp(
                theme: sourcePreviewTheme(
                  dark ? ThemeData.dark() : ThemeData.light(),
                ),
                locale: const Locale('zh'),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                builder: (context, child) =>
                    RepaintBoundary(key: const Key('capture'), child: child!),
                home: const Scaffold(body: TransferTasksButton()),
              ),
            ),
          );
          await tester.tap(find.byType(IconButton));
          await tester.pumpAndSettle();
          await tester.tap(find.text('下载'));
          await tester.pumpAndSettle();
          expect(find.text('远程下载的书籍.epub'), findsOneWidget);
          expect(find.text('需要重试的书籍.txt'), findsNothing);
          await tester.tap(find.text('Wi-Fi 传书'));
          await tester.pumpAndSettle();
          expect(find.text('远程下载的书籍.epub'), findsNothing);
          expect(find.text('需要重试的书籍.txt'), findsOneWidget);
          await tester.ensureVisible(find.text('重试'));
          await tester.tap(find.text('重试'));
          await tester.pumpAndSettle();
          expect(service[failed]!.stage, TransferStage.completed);
          await tester.tap(find.byTooltip('清除已结束任务'));
          await tester.pumpAndSettle();
          expect(service.tasks, isEmpty);
          await tester.tap(find.byType(BackButton));
          await tester.pumpAndSettle();
          final current = service.add(
            title: '刚开始上传的书籍.pdf',
            kind: TransferKind.wifi,
            totalBytes: 100,
          );
          service.update(
            current,
            TransferStage.transferring,
            receivedBytes: 28,
          );
          await wifi.start((await wifi.addresses()).single);
          await tester.pump();
          expect(find.text('1'), findsOneWidget);
          await tester.tap(find.byType(IconButton));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(find.text('刚开始上传的书籍.pdf'), findsOneWidget);
          expect(find.text('28%'), findsOneWidget);
          expect(find.text('http://192.168.1.2:8080'), findsOneWidget);
          expect(tester.takeException(), isNull);
          // 可选导出 Flutter 渲染图供人工检查，不作为真机视觉验收。
          const captureDirectory = String.fromEnvironment('TRANSFER_CAPTURES');
          if (captureDirectory.isNotEmpty) {
            await tester.runAsync(() async {
              final boundary = tester.renderObject<RenderRepaintBoundary>(
                find.byKey(const Key('capture')),
              );
              final image = await boundary.toImage(pixelRatio: 1);
              final data = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              await Directory(captureDirectory).create(recursive: true);
              await File('$captureDirectory/tasks-${width.toInt()}-$dark.png')
                  .writeAsBytes(data!.buffer.asUint8List());
              image.dispose();
            });
          }
          await tester.pumpWidget(const SizedBox());
          await tester.pump();
        },
      );
    }
  }
}
