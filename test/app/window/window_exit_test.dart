import 'dart:async';
import 'dart:ui' show AppExitResponse, AppExitType;

import 'package:fbooks/app/window/window_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:window_manager/window_manager.dart';

class _ExitBinding extends AutomatedTestWidgetsFlutterBinding {
  final exits = <Completer<AppExitResponse>>[];

  @override
  Future<AppExitResponse> exitApplication(
    AppExitType type, [
    int exitCode = 0,
  ]) {
    expect(type, AppExitType.cancelable);
    final response = Completer<AppExitResponse>();
    exits.add(response);
    return response.future;
  }
}

void main() {
  final exits = _ExitBinding().exits;
  testWidgets('只有 Linux 拦截原生关窗，退出请求进行中去重，取消后可再关闭', (tester) async {
    const channel = MethodChannel('window_manager');
    final messenger = tester.binding.defaultBinaryMessenger;
    final previous = windowManager.listeners;
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      for (final listener in windowManager.listeners) {
        if (!previous.contains(listener)) {
          windowManager.removeListener(listener);
        }
      }
    });
    final intercepted = <TargetPlatform>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'setPreventClose' &&
          call.arguments['isPreventClose'] == true) {
        intercepted.add(defaultTargetPlatform);
      }
      return false;
    });

    for (final platform in [
      TargetPlatform.windows,
      TargetPlatform.macOS,
      TargetPlatform.linux,
      TargetPlatform.linux,
    ]) {
      debugDefaultTargetPlatformOverride = platform;
      await initializeDesktopWindow();
    }
    expect(intercepted, [TargetPlatform.linux]);
    void close() {
      for (final listener in windowManager.listeners) {
        listener.onWindowClose();
      }
    }

    close();
    close();
    expect(exits, hasLength(1));
    exits.single.complete(AppExitResponse.cancel);
    await tester.pump();
    close();
    expect(exits, hasLength(2));
    exits.last.complete(AppExitResponse.exit);
    await tester.pump();
    debugDefaultTargetPlatformOverride = null;
  });
}
