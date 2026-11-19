import 'package:fbooks/app/providers.dart';
import 'package:fbooks/features/library/presentation/wifi_transfer_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/memory_wifi_transfer.dart';

void main() {
  testWidgets('running reception remains reachable after closing the panel', (
    tester,
  ) async {
    final transfer = MemoryWifiTransfer();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [wifiTransferProvider.overrideWithValue(transfer)],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: WifiTransferButton(onlyWhenRunning: true)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(IconButton), findsNothing);
    await transfer.start((await transfer.addresses()).single);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.wifi_tethering));
    await tester.pumpAndSettle();
    expect(find.text('12345678'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(transfer.state.running, isTrue);
    await tester.tap(find.byIcon(Icons.wifi_tethering));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stop receiving'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.wifi_tethering), findsNothing);
    expect(transfer.state.running, isFalse);
    await tester.pumpWidget(const SizedBox());
    await transfer.close();
  });

  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets('start, address, code, stop and failures at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final transfer = MemoryWifiTransfer();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [wifiTransferProvider.overrideWithValue(transfer)],
          child: MaterialApp(
            theme: ThemeData.dark(),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => const WifiTransferDialog(),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('开启接收'));
      await tester.pumpAndSettle();
      expect(find.text('12345678'), findsOneWidget);
      expect(find.text('http://192.168.1.2:8080'), findsOneWidget);
      expect(
        Theme.of(tester.element(find.byType(WifiTransferDialog))).brightness,
        Brightness.dark,
      );
      await tester.tap(find.text('停止接收'));
      await tester.pumpAndSettle();
      expect(transfer.state.running, isFalse);
      transfer.fail = true;
      await tester.tap(find.text('开启接收'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('wifi-transfer-error')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await transfer.close();
    });
  }
}
