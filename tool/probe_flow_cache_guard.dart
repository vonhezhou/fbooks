import 'dart:convert';
import 'dart:io';

import 'package:fbooks/data/reader/local_flow_conversion_artifacts.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../test/support/converted_flow_fixture.dart';
import 'epub_native_probe_paths.dart';

// 仅在独立验收包运行；外部持锁进程按 request／ready／release／done 握手。
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final support = await getApplicationSupportDirectory();
  final root = Directory(
    await isolatedNativeEpubProbePath(support.path, 'epub-cache-lock-20261123'),
  );
  await root.create(recursive: true);
  final report = <String, Object>{'platform': Platform.operatingSystem};
  void check(bool value, String name) {
    if (!value) throw StateError(name);
    report[name] = true;
  }

  Future<void> until(File marker) async {
    final deadline = DateTime.now().add(const Duration(seconds: 30));
    while (!await marker.exists()) {
      if (DateTime.now().isAfter(deadline)) {
        throw StateError('Handshake timeout');
      }
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
  }

  try {
    final cache = await Directory('${root.path}/cache').create();
    final store = LocalFlowConversionArtifacts(cache);
    final artifact = await convertedFlowFixture();
    await store.publish(artifact);
    final key =
        (await cache
                .list()
                .where(
                  (entry) =>
                      entry is Directory &&
                      !path.basename(entry.path).startsWith('.'),
                )
                .toList())
            .single;
    Future<bool> prune() => store.prune(
      publicationIds: {'book'},
      converterVersion: 'test-1',
      profileVersion: 1,
      now: DateTime.now().add(const Duration(days: 30)),
    );

    for (final mode in ['gate', 'external']) {
      final stage = await Directory('${key.path}/.stage-Abc123').create();
      await File('${stage.path}/document.json').writeAsString('active');
      await File('${root.path}/$mode-request').writeAsString(cache.path);
      await until(File('${root.path}/$mode-ready'));
      try {
        check(
          !await prune().timeout(const Duration(seconds: 5)),
          '$mode-skips',
        );
        check(await stage.exists(), '$mode-preserves-stage');
        check(await File('${key.path}/head').exists(), '$mode-preserves-head');
        if (mode == 'external') {
          check(await store.load(artifact.key) != null, 'lease-allows-reader');
        }
      } finally {
        await File('${root.path}/$mode-release').writeAsString('release');
      }
      await until(File('${root.path}/$mode-done'));
      check(await prune() && !await stage.exists(), '$mode-recovers');
      check(await store.load(artifact.key) != null, '$mode-head-readable');
    }
    final marker = await File('${cache.path}/.lease-Unknown1')
        .writeAsString('unknown');
    check(!await prune(), 'unknown-marker-skips');
    await marker.delete();
    check(await prune(), 'unknown-marker-recovers');
    check(await store.load(artifact.key) != null, 'final-head-readable');
    report['passed'] = true;
  } catch (error, stack) {
    report['passed'] = false;
    report['error'] = '$error';
    report['stack'] = '$stack';
  }
  await File('${root.path}/report.json')
      .writeAsString(jsonEncode(report), flush: true);
  runApp(const SizedBox.shrink());
}
