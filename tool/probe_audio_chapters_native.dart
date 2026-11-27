// 专用模拟器：章节解析、原生音频加载／暂停 seek，以及失败后的同实例恢复。
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fbooks/data/audio/just_audio_engine.dart';
import 'package:fbooks/data/audio/mp4_audio_chapter_reader.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'epub_native_probe_paths.dart';

void _check(bool condition, String message) {
  if (!condition) throw StateError(message);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final root = Directory(
    await isolatedNativeEpubProbePath(
      (await getApplicationSupportDirectory()).path,
      'audio-chapters-native-20261127-01',
    ),
  );
  await root.create(recursive: true);
  runApp(
    const MaterialApp(
      home: Scaffold(
        body: Center(child: Text('Isolated audio chapter contract')),
      ),
    ),
  );
  final report = <String, Object?>{
    'pid': pid,
    'platform': Platform.operatingSystem,
    'passed': false,
  };
  final frameworkErrors = <String>[];
  final engineErrors = <Map<String, Object?>>[];
  var expectedLoadFailure = false;
  FlutterError.onError = (details) =>
      frameworkErrors.add(details.exceptionAsString());
  final engine = JustAudioEngine();
  final events = engine.changes.listen((event) {
    if (event.error != null) {
      engineErrors.add({
        'type': event.error.runtimeType.toString(),
        'expectedMissingFile': expectedLoadFailure,
      });
    }
  });
  try {
    final reader = Mp4AudioChapterReader();
    final samples = <Map<String, Object?>>[];
    for (final name in ['ordinary', 'complex', 'fragmented']) {
      final file = File('${root.path}/$name.m4b');
      final digest = (await sha256.bind(file.openRead()).first).toString();
      final chapters = await reader.read(file.uri);
      final expected = name == 'complex' ? [1000, 4000, 8000] : [0, 3000, 7000];
      _check(chapters.length == 3, 'Expected complete three-chapter directory');
      _check(
        List.generate(
          3,
          (i) => chapters[i].start.inMilliseconds == expected[i],
        ).every((value) => value),
        'Native parsed chapter clock differs',
      );
      final duration = await engine.load(file.uri, Duration.zero);
      _check(
        duration > chapters.last.start,
        'Native duration does not include chapters',
      );
      final positions = <int>[];
      for (final chapter in chapters) {
        await engine.seek(chapter.start);
        _check(
          !engine.state.playing,
          'Paused chapter seek unexpectedly played',
        );
        _check(
          engine.state.position.inMilliseconds == chapter.start.inMilliseconds,
          'Native paused seek clock differs',
        );
        positions.add(engine.state.position.inMilliseconds);
      }
      _check(
        (await sha256.bind(file.openRead()).first).toString() == digest,
        'Source bytes changed',
      );
      samples.add({
        'name': name,
        'sha256': digest,
        'durationMs': duration.inMilliseconds,
        'chapterMs': expected,
        'pausedSeekMs': positions,
      });
    }
    report['samples'] = samples;
    var rejected = false;
    try {
      await reader.read(File('${root.path}/broken.m4b').uri);
    } on FormatException {
      rejected = true;
    }
    _check(rejected, 'Broken chapter metadata was not rejected');
    _check(
      (await reader.read(File('${root.path}/ordinary.m4b').uri)).length == 3,
      'Chapter reader failed to recover',
    );
    report['chapterErrorRecovered'] = true;
    var loadRejected = false;
    expectedLoadFailure = true;
    try {
      await engine.load(File('${root.path}/missing.m4b').uri, Duration.zero);
    } catch (error) {
      loadRejected = true;
      report['nativeLoadErrorType'] = error.runtimeType.toString();
    }
    _check(loadRejected, 'Missing native audio file was accepted');
    await engine.load(File('${root.path}/ordinary.m4b').uri, Duration.zero);
    await engine.seek(const Duration(seconds: 3));
    expectedLoadFailure = false;
    _check(
      engine.state.position.inMilliseconds == 3000 && !engine.state.playing,
      'Native engine failed to recover',
    );
    report['nativeLoadErrorRecovered'] = true;
    report['passed'] = true;
  } catch (error, stack) {
    report['error'] = error.toString();
    report['stack'] = stack.toString();
  } finally {
    await events.cancel();
    try {
      await engine.close();
    } catch (error) {
      report['passed'] = false;
      report['closeError'] = error.toString();
    }
    report['frameworkErrors'] = frameworkErrors;
    report['engineErrors'] = engineErrors;
    if (frameworkErrors.isNotEmpty ||
        engineErrors.any((event) => event['expectedMissingFile'] != true)) {
      report['passed'] = false;
      report['error'] ??= 'Unexpected native engine or framework error';
    }
    final staged = File('${root.path}/report.tmp');
    staged.writeAsStringSync(jsonEncode(report));
    staged.renameSync('${root.path}/report.json');
  }
}
