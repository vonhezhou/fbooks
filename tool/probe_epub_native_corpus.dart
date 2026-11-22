// 独立原生宿主的单书探针；需将公开样本打包为 fixtures/moby-dick.epub。
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/reader/flow_conversion_cache_guard.dart';
import 'package:fbooks/data/reader/local_epub_flow_conversion.dart';
import 'package:fbooks/data/reader/local_flow_conversion_artifacts.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/reading_bookmark.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import 'epub_probe_paths.dart';

void _check(bool condition, String message) {
  if (!condition) throw StateError(message);
}

Future<void> _until(bool Function() ready, String operation) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (!ready()) {
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('Acceptance deadline: $operation');
    }
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
}

List<Element> _elements() {
  final result = <Element>[];
  void visit(Element element) {
    result.add(element);
    element.visitChildElements(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildElements(visit);
  return result;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const MaterialApp(home: Scaffold(body: Text('EPUB corpus acceptance'))),
  );
  final root = Directory(
    isolatedEpubProbePath(
      (await getApplicationSupportDirectory()).path,
      'epub-moby-native-20261122',
    ),
  );
  await root.create(recursive: true);
  final cold = !await File('${root.path}/first-complete').exists();
  final report = <String, Object?>{
    'firstAcceptanceRun': cold,
    'platform': Platform.operatingSystem,
    'debugBuild': true,
    'baselineRss': ProcessInfo.currentRss,
    'baselinePeakRss': ProcessInfo.maxRss,
  };
  final errors = <String>[];
  FlutterError.onError = (details) {
    errors.add(details.exceptionAsString());
  };
  Future<void> note(String name) async {
    await File('${root.path}/report-${cold ? 'first' : 'reopen'}.json')
        .writeAsString(const JsonEncoder.withIndent('  ').convert(report));
    debugPrint('EPUB_CORPUS $name');
  }

  final database = LocalDatabase.forTesting(
    NativeDatabase(File('${root.path}/library.sqlite')),
  );
  final cache = Directory('${root.path}/cache');
  final store = LocalFlowConversionArtifacts(cache);
  final reader = LocalEpubFlowConversion(
    LocalFlowConversionArtifacts(
      cache,
      write: (_, _) async => throw const FileSystemException(
        'Published artifact must not be rewritten',
      ),
    ),
  );
  final container = ProviderContainer(
    overrides: [
      localDatabaseProvider.overrideWithValue(database),
      flowConversionDirectoryProvider.overrideWith((ref) async => cache),
      flowPublicationConverterProvider.overrideWith((ref) async => reader),
    ],
  );
  try {
    final source = File('${root.path}/moby-dick.epub');
    if (!await source.exists()) {
      final data = await rootBundle.load('fixtures/moby-dick.epub');
      await source.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    }
    final digest = sha256.convert(await source.readAsBytes()).toString();
    _check(
      digest ==
          '81bc079841a38e91a02a7776d04786a2fc311cfd300064e9fc533ce7c54cf7b4',
      'Pinned public sample digest',
    );
    final publication = Publication(
      id: 'moby',
      title: 'Moby-Dick acceptance',
      format: PublicationFormat.epub,
      source: const LibrarySource(
        id: 'acceptance',
        kind: LibrarySourceKind.local,
        name: 'Acceptance',
      ),
      assets: [
        PublicationAsset(
          id: 'moby-asset',
          publicationId: 'moby',
          kind: PublicationAssetKind.localFile,
          location: source.uri,
        ),
      ],
    );
    final publications = container.read(publicationRepositoryProvider);
    if (await publications.findById('moby') == null) {
      await publications.save(publication);
    }
    await container.read(flowConversionArtifactsProvider.future);
    report['hadPublishedArtifactAtEntry'] =
        await cache.exists() &&
        await cache
            .list(recursive: true)
            .any(
              (entry) => entry is File && path.basename(entry.path) == 'head',
            );
    final clock = Stopwatch()..start();
    final artifact = await (cold ? LocalEpubFlowConversion(store) : reader)
        .convert(publication);
    report['prepareMs'] = clock.elapsedMilliseconds;
    report['preparedRss'] = ProcessInfo.currentRss;
    report['preparedPeakRss'] = ProcessInfo.maxRss;
    report['chapters'] = artifact.book.document.chapters.length;
    final lengths = artifact.book.document.chapters
        .map((c) => FlowTextIndex(c).text.length)
        .toList();
    report['canonicalCharacters'] = lengths.fold<int>(0, (a, b) => a + b);
    final largest = lengths.indexOf(lengths.reduce((a, b) => a > b ? a : b));
    report['largestChapter'] = largest;
    report['largestChapterCharacters'] = lengths[largest];
    _check(artifact.unavailableResources.isEmpty, 'No unavailable resources');
    await note('prepared');
    clock.reset();
    final session = await container
        .read(flowReadingSessionFactoryProvider)
        .open(publication);
    report['formalOpenMs'] = clock.elapsedMilliseconds;
    _check(
      (session as FlowCompatibilityReadingSession).compatibilityReason == null,
      'Formal semantic path',
    );
    final chapter = await session.loadChapter(largest);
    _check(!chapter.hasTransitionalHtml, 'Largest chapter uses semantic tree');
    final index = FlowTextIndex(chapter);
    final locator = TextOffsetLocator(
      chapterIndex: largest,
      chapterId: chapter.sourceKey,
      offset: 0,
      textRange: index.range(0, 5),
    );
    final bookmarkRepository = container.read(
      readingBookmarkRepositoryProvider,
    );
    if (cold) {
      await bookmarkRepository.add(
        ReadingBookmark(
          id: 'before-restart',
          publicationId: 'moby',
          name: 'Acceptance',
          locator: locator,
          createdAt: DateTime.utc(2026, 11, 22),
        ),
      );
    } else {
      final bookmark = (await bookmarkRepository.list('moby')).single;
      _check(
        index.validate((bookmark.locator as TextOffsetLocator).textRange!) ==
            TextRangeStatus.resolved,
        'Persisted bookmark range',
      );
    }
    await session.close();
    await container
        .read(readingProgressRepositoryProvider)
        .save(
          ReadingProgress(
            publicationId: 'moby',
            locator: locator,
            updatedAt: DateTime.utc(2026, 11, 22),
          ),
        );
    await container
        .read(textReadingOverrideRepositoryProvider)
        .save(
          'moby',
          const TextReadingPreferences(mode: TextReadingMode.scroll),
        );
    await note('formal-open');

    final keyDirectories = await cache
        .list()
        .where(
          (e) =>
              e is Directory &&
              RegExp(r'^[a-f0-9]{64}$').hasMatch(path.basename(e.path)),
        )
        .cast<Directory>()
        .toList();
    final stage = await keyDirectories.single.createTemp('.stage-');
    final release = Completer<void>();
    final entered = Completer<void>();
    final lease = FlowConversionCacheGuard(cache).use(() async {
      entered.complete();
      await release.future;
    });
    await entered.future;
    _check(
      !await store.prune(
        publicationIds: {'moby'},
        converterVersion: LocalEpubFlowConversion.converterVersion,
        profileVersion: LocalEpubFlowConversion.profileVersion,
        now: DateTime.now().add(const Duration(days: 30)),
      ),
      'In-flight lease prevents native cleanup',
    );
    release.complete();
    await lease;
    _check(await stage.exists(), 'Active stage preserved');
    await store.prune(
      publicationIds: {'moby'},
      converterVersion: LocalEpubFlowConversion.converterVersion,
      profileVersion: LocalEpubFlowConversion.profileVersion,
      now: DateTime.now().add(const Duration(days: 30)),
    );
    _check(
      !await stage.exists() && await store.load(artifact.key) != null,
      'Inactive stage removed and head retained',
    );
    report['sameIsolateLeaseAndRecovery'] = true;
    await note('local-lock-contract');

    const external = bool.fromEnvironment(
      'FBOOKS_EXTERNAL_LEASE',
      defaultValue: false,
    );
    if (external) {
      for (final name in [
        'external-ready',
        'external-release',
        'external-done',
      ]) {
        final marker = File('${root.path}/$name');
        if (await marker.exists()) await marker.delete();
      }
      await File('${root.path}/external-request').writeAsString(cache.path);
      await note('awaiting-external-lease');
      await _until(
        () => File('${root.path}/external-ready').existsSync(),
        'External process lease',
      );
      _check(
        !await store.prune(
          publicationIds: {'moby'},
          converterVersion: LocalEpubFlowConversion.converterVersion,
          profileVersion: LocalEpubFlowConversion.profileVersion,
        ),
        'External lock blocks cleanup',
      );
      _check(
        await store.load(artifact.key) != null,
        'Reader remains available during external lease',
      );
      await File('${root.path}/external-release').writeAsString('release');
      await _until(
        () => File('${root.path}/external-done').existsSync(),
        'External process release',
      );
      _check(
        await store.prune(
          publicationIds: {'moby'},
          converterVersion: LocalEpubFlowConversion.converterVersion,
          profileVersion: LocalEpubFlowConversion.profileVersion,
        ),
        'Cleanup resumes after external release',
      );
      report['externalProcessLeaseAndRelease'] = true;
      await note('external-lock-contract');
    }
    clock.reset();
    runApp(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildFbooksTheme(Brightness.light),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const FlowReaderPage(
            publicationId: 'moby',
            title: 'Moby-Dick acceptance',
          ),
        ),
      ),
    );
    await _until(
      () => _elements().any(
        (e) =>
            e.widget is FlowChapterRenderer &&
            !(e.widget as FlowChapterRenderer).previewOnly,
      ),
      'Reader layout',
    );
    WidgetsBinding.instance.scheduleFrame();
    await WidgetsBinding.instance.endOfFrame;
    report['readerReadyMs'] = clock.elapsedMilliseconds;
    final renderer = _elements()
        .map((e) => e.widget)
        .whereType<FlowChapterRenderer>()
        .firstWhere((w) => !w.previewOnly);
    _check(
      renderer.chapter.index == largest &&
          !renderer.chapter.hasTransitionalHtml,
      'Visible largest chapter',
    );
    final scroll = _elements()
        .whereType<StatefulElement>()
        .map((e) => e.state)
        .whereType<ScrollableState>()
        .where((s) => s.position.maxScrollExtent > 0)
        .first;
    final durations = <int>[];
    for (var i = 1; i <= 20; i++) {
      final frame = Stopwatch()..start();
      scroll.position.jumpTo(scroll.position.maxScrollExtent * i / 20);
      WidgetsBinding.instance.scheduleFrame();
      await WidgetsBinding.instance.endOfFrame;
      durations.add(frame.elapsedMicroseconds);
    }
    durations.sort();
    report['scrollFrameMedianUs'] = durations[durations.length ~/ 2];
    report['scrollFrameMaxUs'] = durations.last;
    report['renderedRss'] = ProcessInfo.currentRss;
    report['processPeakRss'] = ProcessInfo.maxRss;
    _check(errors.isEmpty, 'No Flutter framework errors');
    _check(
      sha256.convert(await source.readAsBytes()).toString() == digest,
      'Original unchanged',
    );
    report['sourceDigest'] = digest;
    report['frameworkErrors'] = errors;
    report['passed'] = true;
    await File('${root.path}/first-complete').writeAsString('complete');
    await note('COMPLETE');
    runApp(const SizedBox());
    WidgetsBinding.instance.scheduleFrame();
    await WidgetsBinding.instance.endOfFrame;
    container.dispose();
    await database.close();
    // Android 后台保留报告，宿主通过 force-stop 后重启验证新进程。
    if (!Platform.isAndroid) exit(0);
  } catch (error, stack) {
    report['passed'] = false;
    report['errorType'] = error.runtimeType.toString();
    report['frameworkErrors'] = errors;
    await File('${root.path}/failure.txt').writeAsString('$error\n$stack');
    await note('FAILED');
    if (!Platform.isAndroid) exit(1);
  }
}
