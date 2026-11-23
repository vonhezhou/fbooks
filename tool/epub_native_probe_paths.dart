import 'dart:io';

import 'package:flutter/services.dart';

import 'epub_probe_paths.dart';

// iOS 的 UUID 容器须由原生 bundle 身份确认，其他平台沿用路径内的包名检查。
Future<String> isolatedNativeEpubProbePath(String support, String name) async {
  final bundleIdentifier = Platform.isIOS
      ? await const MethodChannel('fbooks.acceptance/identity')
            .invokeMethod<String>('bundleIdentifier')
      : null;
  if (Platform.isIOS && bundleIdentifier == null) {
    throw StateError('Native acceptance identity is required');
  }
  return isolatedEpubProbePath(
    support,
    name,
    bundleIdentifier: bundleIdentifier,
  );
}
