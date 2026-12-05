import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/probe_system_open_native.dart';

void main() {
  const identity = 'com.github.vonhezhou.fbooks.systemOpenAcceptance';

  Future<void> sendReady() async {
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
          'fbooks.acceptance/identity',
          const StandardMethodCodec().encodeMethodCall(
            const MethodCall('ready', identity),
          ),
          (_) {},
        );
  }

  testWidgets('service prewarm does not spend the foreground ready deadline', (
    tester,
  ) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.detached);
    var completed = false;
    final result = waitForAndroidAcceptanceHost().then((value) {
      completed = true;
      return value;
    });
    await tester.pump(const Duration(seconds: 11));
    expect(completed, isFalse);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await sendReady();
    expect(await result, identity);
  });

  testWidgets('ready before foreground is retained without starting the app', (
    tester,
  ) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.detached);
    var completed = false;
    final result = waitForAndroidAcceptanceHost().then((value) {
      completed = true;
      return value;
    });
    await sendReady();
    await tester.pump(const Duration(seconds: 11));
    expect(completed, isFalse);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(await result, identity);
  });

  testWidgets(
    'foreground without native ready still fails within ten seconds',
    (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final result = waitForAndroidAcceptanceHost();
      final failure = expectLater(result, throwsA(isA<TimeoutException>()));
      await tester.pump();
      await tester.pump(const Duration(seconds: 10));
      await failure;
    },
  );
}
