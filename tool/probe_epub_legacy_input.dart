// 独立移动宿主的文件／worker 契约冒烟，不操作系统媒体 UI。
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/epub_source_snapshots.dart';
import 'package:fbooks/data/reader/flow_conversion_cache_guard.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'epub_native_probe_paths.dart';

const _run = String.fromEnvironment('FBOOKS_LEGACY_PROBE_RUN');
const _digest = String.fromEnvironment('FBOOKS_LOCAL_EPUB_SHA256');
void _check(bool value, String reason) {
  if (!value) throw StateError(reason);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _check(RegExp(r'^[a-zA-Z0-9-]+$').hasMatch(_run), 'Explicit run required');
  _check(
    RegExp(r'^[a-f0-9]{64}$').hasMatch(_digest),
    'Explicit sample digest required',
  );
  runApp(
    const MaterialApp(home: Scaffold(body: Text('EPUB legacy input contract'))),
  );
  final root = Directory(
    await isolatedNativeEpubProbePath(
      (await getApplicationSupportDirectory()).path,
      'epub-legacy-input-$_run',
    ),
  );
  _check(!await root.exists(), 'Fresh isolated contract directory required');
  await root.create(recursive: true);
  final inputs = Directory('${root.path}/inputs');
  final source = File('${root.path}/sample.epub');
  final factory = LocalFlowReadingSessionFactory(
    sourceSnapshots: EpubSourceSnapshots(inputs),
    registerFont: (_) async {},
  );
  final readers = <FlowReadingSession>[];
  final errors = <String>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    errors.add(details.exception.runtimeType.toString());
    previous?.call(details);
  };
  final report = <String, Object?>{
    'pid': pid,
    'platform': Platform.operatingSystem,
    'buildMode': kDebugMode ? 'debug' : (kProfileMode ? 'profile' : 'release'),
    'sourceDigest': _digest,
    'scope': 'Native filesystem and real Dart worker contract only; no audio backend, media UI, gesture or hardware performance claim.',
  };
  Publication publication() => Publication(
    id: 'legacy-contract',
    title: 'Contract',
    format: PublicationFormat.epub,
    source: const LibrarySource(
      id: 'local',
      name: 'Local',
      kind: LibrarySourceKind.local,
    ),
    assets: [
      PublicationAsset(
        id: 'asset',
        publicationId: 'legacy-contract',
        kind: PublicationAssetKind.localFile,
        location: source.uri,
      ),
    ],
  );
  Future<List<File>> copies() async => !await inputs.exists()
      ? []
      : await inputs
            .list(recursive: true, followLinks: false)
            .where((e) => e is File && e.path.endsWith('/source.epub'))
            .cast<File>()
            .toList();
  try {
    final fixture = (await rootBundle.load('fixtures/local.epub')).buffer
        .asUint8List();
    _check(
      sha256.convert(fixture).toString() == _digest,
      'Exact fixture required',
    );
    await source.writeAsBytes(fixture, flush: true);
    final first = await factory.open(publication());
    readers.add(first);
    final second = await factory.open(publication());
    readers.add(second);
    _check((await copies()).length == 2, 'Both reader inputs retained');
    _check(
      !await FlowConversionCacheGuard(inputs).maintain(() async {}),
      'Active readers block reclamation',
    );
    await source.writeAsString(
      'Changed after both readers opened',
      flush: true,
    );
    _check(
      !await (first as FlowMediaOverlayReadingSession).isMediaOverlayCurrent(),
      'Revision uses original file',
    );
    final search = (first as FlowSearchReadingSession).loadSearchChapter(0);
    final closeFirst = first.close();
    _check(
      identical(closeFirst, first.close()),
      'Close waiters share completion',
    );
    final text = await search;
    _check(text.text.isNotEmpty, 'Queued request completes before close');
    await closeFirst;
    _check((await copies()).length == 1, 'Only closed reader input removed');
    final chapter = await second.loadChapter(0);
    _check(
      FlowTextIndex(chapter).revision == FlowTextIndex(text).revision,
      'Uncached reader stays on fixed original snapshot',
    );
    _check(
      !await FlowConversionCacheGuard(inputs).maintain(() async {}),
      'Second reader remains protected',
    );
    await source.delete();
    _check(
      (await (second as FlowSearchReadingSession).loadSearchChapter(0)).text ==
          text.text,
      'Unlinked original does not change unread source',
    );
    await second.close();
    _check((await copies()).isEmpty, 'No input remains after worker exit');
    _check(
      await FlowConversionCacheGuard(inputs).maintain(() async {}),
      'Maintenance resumes after close',
    );
    await source.writeAsString('Not an EPUB', flush: true);
    var rejected = false;
    try {
      final unexpected = await factory.open(publication());
      readers.add(unexpected);
    } on FormatException {
      rejected = true;
    }
    _check(
      rejected && (await copies()).isEmpty,
      'Malformed ZIP fails without leaked input',
    );
    await source.writeAsBytes(fixture, flush: true);
    final retry = await factory.open(publication());
    readers.add(retry);
    _check(
      (await retry.loadChapter(0)).text == chapter.text,
      'Failure allows clean retry',
    );
    await retry.close();
    _check((await copies()).isEmpty, 'Retry also releases input');
    _check(
      sha256.convert(await source.readAsBytes()).toString() == _digest,
      'Restored fixture remains unchanged',
    );
    _check(errors.isEmpty, 'No framework errors');
    report.addAll({
      'canonicalCharacters': FlowTextIndex(text).text.length,
      'fixedSnapshotAfterMutationAndUnlink': true,
      'queuedReadDrainedBeforeClose': true,
      'twoReaderLeaseProtection': true,
      'malformedZipRejectedAndRetryPassed': true,
      'inputFilesAfterClose': (await copies()).length,
      'frameworkErrors': errors,
      'passed': true,
    });
  } catch (error, stack) {
    report.addAll({
      'passed': false,
      'errorType': error.runtimeType.toString(),
      'frameworkErrors': errors,
    });
    await File('${root.path}/failure.txt').writeAsString('$error\n$stack');
  } finally {
    for (final reader in readers) {
      try {
        await reader.close();
      } catch (error) {
        report['passed'] = false;
        report['closeErrorType'] = error.runtimeType.toString();
      }
    }
    FlutterError.onError = previous;
  }
  await File('${root.path}/legacy-input-report.json')
      .writeAsString(const JsonEncoder.withIndent('  ').convert(report));
  runApp(const SizedBox());
  await WidgetsBinding.instance.endOfFrame;
  if (!Platform.isAndroid) exit(report['passed'] == true ? 0 : 1);
}
