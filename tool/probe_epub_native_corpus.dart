// 独立原生宿主的单书探针；从固定摘要的公开样本选择，资产放在 fixtures/。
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
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/data/reader/flow_conversion_cache_guard.dart';
import 'package:fbooks/data/reader/local_epub_flow_conversion.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/data/reader/local_flow_conversion_artifacts.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/reading_bookmark.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/cupertino.dart'
    show cupertinoTextSelectionHandleControls;
import 'package:flutter/gestures.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:logging/logging.dart';

import 'epub_native_probe_paths.dart';
import 'epub_native_navigation.dart';
import 'epub_native_footnote.dart';

const _sampleId = String.fromEnvironment(
  'FBOOKS_EPUB_SAMPLE',
  defaultValue: 'moby',
);
const _nativeFootnote = bool.fromEnvironment('FBOOKS_NATIVE_FOOTNOTE');
const _nativeNavigation = bool.fromEnvironment('FBOOKS_NATIVE_NAVIGATION');
const _nativeNoteEdit = bool.fromEnvironment('FBOOKS_NATIVE_NOTE_EDIT');
const _nativeNote =
    bool.fromEnvironment('FBOOKS_NATIVE_NOTE') || _nativeNoteEdit;
const _nativeHandle = bool.fromEnvironment('FBOOKS_NATIVE_HANDLE');
const _legacyRtl = bool.fromEnvironment('FBOOKS_RTL_LEGACY');
const _nativeSelection =
    bool.fromEnvironment('FBOOKS_NATIVE_SELECTION') || _nativeHandle;
const _noteText = 'Native EPUB note 20261123';
const _editedNoteText = 'Edited EPUB note 20261123';
const _noteCancelCycles = int.fromEnvironment(
  'FBOOKS_NOTE_CANCEL_CYCLES',
  defaultValue: 1,
);
const _noteReproOffset = int.fromEnvironment('FBOOKS_NOTE_REPRO_OFFSET');
const _nativeAnnotation =
    bool.fromEnvironment('FBOOKS_NATIVE_ANNOTATION') ||
    _nativeNote ||
    _nativeSelection;
const _nativeTouch =
    bool.fromEnvironment('FBOOKS_NATIVE_TOUCH') ||
    _nativeAnnotation ||
    _nativeNavigation ||
    _nativeFootnote;
const _releaseBenchmark = bool.fromEnvironment('FBOOKS_RELEASE_BENCHMARK');
const _benchmarkRun = String.fromEnvironment('FBOOKS_BENCHMARK_RUN');
const _samples = {
  'rtl': (
    file: 'rtl-selection.epub',
    digest: '7d52fe1da7ab873133a913c65dceae6b251fd09fe11b68ca92f7e1c500f6619c',
    title: 'Synthetic RTL selection acceptance',
    fonts: false,
  ),
  'moby': (
    file: 'moby-dick.epub',
    digest: '81bc079841a38e91a02a7776d04786a2fc311cfd300064e9fc533ce7c54cf7b4',
    title: 'Moby-Dick acceptance',
    fonts: false,
  ),
  'accessible': (
    file: 'accessible_epub_3.epub',
    digest: '67f75b8e3cd1abe4bb143d91d5424191d5af3115c9d26ff029a38e19f8d16feb',
    title: 'Accessible EPUB acceptance',
    fonts: false,
  ),
  'children': (
    file: 'childrens-literature.epub',
    digest: '191d14d07bcaefde647e494256f73d789f265c8edc46c404320641b23c86b76a',
    title: 'Children literature acceptance',
    fonts: false,
  ),
  'wasteland': (
    file: 'wasteland-otf.epub',
    digest: 'd99ea3b847d713a84cfd9cba9cccafb550fcd6af1ca6767b2dade182457deebc',
    title: 'Wasteland OTF acceptance',
    fonts: true,
  ),
  'wasteland-obfuscated': (
    file: 'wasteland-otf-obf.epub',
    digest: 'f941572da9c8c816549f68163fbcb632d6f9857af42aa0a618b86e8c9c3895be',
    title: 'Wasteland obfuscated OTF acceptance',
    fonts: true,
  ),
};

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

// 从实际字形读取样本的触摸目标，避免视口中心落在词间空白；RTL 夹具仅取阿拉伯词。
Offset _nativeWordTarget(Offset center, Rect viewport) {
  Offset? target;
  var distance = double.infinity;
  for (final element in _elements().whereType<RenderObjectElement>()) {
    final paragraph = element.renderObject;
    if (paragraph is! RenderParagraph || !paragraph.hasSize) continue;
    final origin = paragraph.localToGlobal(Offset.zero);
    if (!(origin & paragraph.size).overlaps(viewport)) continue;
    final hit = paragraph
        .getPositionForOffset(paragraph.globalToLocal(center))
        .offset;
    RegExpMatch? nearest;
    var characterDistance = double.infinity;
    for (final word in RegExp(
      _sampleId == 'rtl' ? r'[\u0621-\u064A]{2,}' : r'[A-Za-z]{2,}',
    ).allMatches(paragraph.text.toPlainText())) {
      final delta = hit < word.start
          ? word.start - hit
          : hit > word.end
          ? hit - word.end
          : 0;
      if (delta < characterDistance) {
        characterDistance = delta.toDouble();
        nearest = word;
      }
    }
    if (nearest == null) continue;
    final offset = (nearest.start + nearest.end) ~/ 2;
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: offset, extentOffset: offset + 1),
    );
    if (boxes.isEmpty) continue;
    final candidate = paragraph.localToGlobal(boxes.first.toRect().center);
    final delta = (candidate - center).distanceSquared;
    if (viewport.contains(candidate) && delta < distance) {
      target = candidate;
      distance = delta;
    }
  }
  if (target == null) throw StateError('No visible native word target');
  return target;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _check(
    !_legacyRtl || (_sampleId == 'rtl' && _nativeHandle),
    'Legacy RTL mode requires the synthetic handle fixture',
  );
  final sample = _samples[_sampleId];
  if (sample == null) {
    throw ArgumentError.value(_sampleId, 'FBOOKS_EPUB_SAMPLE');
  }
  runApp(
    const MaterialApp(home: Scaffold(body: Text('EPUB corpus acceptance'))),
  );
  final root = Directory(
    await isolatedNativeEpubProbePath(
      (await getApplicationSupportDirectory()).path,
      _releaseBenchmark
          ? 'epub-$_sampleId-release${_benchmarkRun.isEmpty ? '' : '-$_benchmarkRun'}-20261123'
          : _nativeFootnote
          ? 'epub-$_sampleId-footnote-20261123'
          : _nativeNavigation
          ? 'epub-$_sampleId-navigation-20261123'
          : _noteReproOffset > 0
          ? 'epub-$_sampleId-note-repro-v2-20261123'
          : _nativeHandle
          ? 'epub-$_sampleId${_legacyRtl ? '-legacy' : ''}-handle-20261123'
          : _nativeNoteEdit
          ? 'epub-$_sampleId-note-edit-v3-20261123'
          : _nativeSelection
          ? 'epub-$_sampleId-selection-20261123'
          : _nativeNote
          ? 'epub-$_sampleId-note-20261123'
          : _nativeAnnotation
          ? 'epub-$_sampleId-annotation-v2-20261123'
          : _nativeTouch
          ? 'epub-$_sampleId-touch-20261123'
          : _sampleId == 'moby'
          ? 'epub-moby-native-20261122'
          : 'epub-$_sampleId-native-20261123',
    ),
  );
  await root.create(recursive: true);
  if (_releaseBenchmark && Platform.isAndroid) {
    // 真正 Release 包不可 run-as；仅通过 ADB 转发本机回环端口读取白名单验收报告。
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 18766);
    server.listen((request) async {
      const names = {'report-first.json', 'report-reopen.json', 'failure.txt'};
      final name = request.uri.path.substring(1);
      if (request.method != 'GET' || !names.contains(name)) {
        request.response.statusCode = HttpStatus.notFound;
      } else {
        final file = File('${root.path}/$name');
        if (await file.exists()) {
          request.response.add(await file.readAsBytes());
        } else {
          request.response.statusCode = HttpStatus.notFound;
        }
      }
      await request.response.close();
    });
  }
  final cold = !await File('${root.path}/first-complete').exists();
  final report = <String, Object?>{
    'firstAcceptanceRun': cold,
    'sample': _sampleId,
    'nativeTouch': _nativeTouch,
    'nativeNavigation': _nativeNavigation,
    'nativeFootnote': _nativeFootnote,
    'nativeAnnotation': _nativeAnnotation,
    'nativeNote': _nativeNote,
    'nativeNoteEdit': _nativeNoteEdit,
    'nativeSelection': _nativeSelection,
    'nativeHandle': _nativeHandle,
    'legacyRtl': _legacyRtl,
    'noteCancelCycles': _noteCancelCycles,
    'noteReproOffset': _noteReproOffset,
    'releaseBenchmark': _releaseBenchmark,
    'benchmarkRun': _benchmarkRun,
    'platform': Platform.operatingSystem,
    'debugBuild': kDebugMode,
    'buildMode': kProfileMode
        ? 'profile'
        : (kReleaseMode ? 'release' : 'debug'),
    'pid': pid,
    'baselineRss': ProcessInfo.currentRss,
    'baselinePeakRss': ProcessInfo.maxRss,
  };
  final errors = <String>[];
  final warnings = <String>[];
  final warningSubscription = Logger('reader.conversion').onRecord
      .listen((record) {
        if (record.loggerName == 'reader.conversion' &&
            record.level >= Level.WARNING) {
          warnings.add(record.message);
        }
      });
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
  // 历史整书回收契约与正式分章 UI 缓存独立，避免旧版本维护删除分章产物。
  final chapterCache = Directory('${root.path}/chapter-cache');
  final chapterReader = LocalEpubFlowConversion(
    LocalFlowConversionArtifacts(
      chapterCache,
      write: (_, _) async => throw const FileSystemException(
        'Published chapter artifact must not be rewritten',
      ),
    ),
  );
  final container = ProviderContainer(
    overrides: [
      localDatabaseProvider.overrideWithValue(database),
      if (_legacyRtl)
        flowReadingSessionFactoryProvider.overrideWith(
          (ref) => LocalFlowReadingSessionFactory(
            sourceSnapshots: ref.watch(epubSourceSnapshotsProvider),
          ),
        ),
      flowConversionDirectoryProvider.overrideWith(
        (ref) async => _nativeTouch ? chapterCache : cache,
      ),
      flowPublicationConverterProvider.overrideWith(
        (ref) async => _nativeTouch ? chapterReader : reader,
      ),
    ],
  );
  try {
    final source = File('${root.path}/${sample.file}');
    if (!await source.exists()) {
      final data = await rootBundle.load('fixtures/${sample.file}');
      await source.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    }
    final digest = sha256.convert(await source.readAsBytes()).toString();
    _check(digest == sample.digest, 'Pinned public sample digest');
    final publication = Publication(
      id: _sampleId,
      title: sample.title,
      format: PublicationFormat.epub,
      source: const LibrarySource(
        id: 'acceptance',
        kind: LibrarySourceKind.local,
        name: 'Acceptance',
      ),
      assets: [
        PublicationAsset(
          id: '$_sampleId-asset',
          publicationId: _sampleId,
          kind: PublicationAssetKind.localFile,
          location: source.uri,
        ),
      ],
    );
    final publications = container.read(publicationRepositoryProvider);
    final existing = await publications.findById(_sampleId);
    if (existing == null || existing.assets.single.location != source.uri) {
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
    if (_nativeTouch) {
      // 原生 UI 探针同时预置正式分章缓存；只预置旧整书缓存会让只读工厂回退。
      final chapters =
          await (cold
                  ? LocalEpubFlowConversion(
                      LocalFlowConversionArtifacts(chapterCache),
                    )
                  : chapterReader)
              .convertChapters(publication);
      await chapters.reader.close();
      report['chapterCachePrepared'] = true;
    }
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
    report['compatibilityReason'] = session is FlowCompatibilityReadingSession
        ? (session as FlowCompatibilityReadingSession).compatibilityReason?.name
        : null;
    _check(
      _legacyRtl ||
          (session as FlowCompatibilityReadingSession).compatibilityReason ==
              null,
      'Expected reader path',
    );
    final chapter = await session.loadChapter(largest);
    _check(
      chapter.hasTransitionalHtml == _legacyRtl,
      'Expected chapter representation',
    );
    _check(
      !sample.fonts || chapter.embeddedFonts.isNotEmpty,
      'Expected embedded fonts',
    );
    final fallback = TextPainter(
      text: const TextSpan(
        text: 'The Waste Land 0123456789',
        style: TextStyle(fontSize: 18, fontFamily: 'missing-acceptance-font'),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final fontProbes = <Map<String, Object>>[];
    for (final font in chapter.embeddedFonts) {
      final painter = TextPainter(
        text: TextSpan(
          text: 'The Waste Land 0123456789',
          style: TextStyle(fontSize: 18, fontFamily: font.family),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      fontProbes.add({
        'family': font.family,
        'facesSha256': font.faces
            .map((face) => sha256.convert(face).toString())
            .toList(),
        'width': painter.width,
        'fallbackWidth': fallback.width,
      });
      painter.dispose();
    }
    report['nativeFontProbes'] = fontProbes;
    fallback.dispose();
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
          publicationId: _sampleId,
          name: 'Acceptance',
          locator: locator,
          createdAt: DateTime.utc(2026, 11, 22),
        ),
      );
    } else {
      final bookmarks = await bookmarkRepository.list(_sampleId);
      final bookmark = _nativeNavigation
          ? bookmarks.singleWhere((item) => item.id == 'before-restart')
          : bookmarks.single;
      _check(
        index.validate((bookmark.locator as TextOffsetLocator).textRange!) ==
            TextRangeStatus.resolved,
        'Persisted bookmark range',
      );
    }
    await session.close();
    final progressRepository = container.read(
      readingProgressRepositoryProvider,
    );
    final expectedTouch = File('${root.path}/touch-expected.json');
    ReadingLocator entryLocator = locator;
    if (_nativeTouch && !cold) {
      entryLocator = (await progressRepository.load(_sampleId))!.locator;
      final stored = ReadingLocatorCodec.encode(entryLocator);
      _check(
        stored.value == await expectedTouch.readAsString(),
        'Exact native touch progress survives new process',
      );
      report['persistedTouchLocatorAtEntry'] = jsonDecode(stored.value);
    } else {
      await progressRepository.save(
        ReadingProgress(
          publicationId: _sampleId,
          locator: locator,
          updatedAt: DateTime.utc(2026, 11, 22),
        ),
      );
    }
    await container
        .read(textReadingOverrideRepositoryProvider)
        .save(
          _sampleId,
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
        publicationIds: {_sampleId},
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
      publicationIds: {_sampleId},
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
          publicationIds: {_sampleId},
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
          publicationIds: {_sampleId},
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
            publicationId: _sampleId,
            title: 'EPUB corpus acceptance',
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
          renderer.chapter.hasTransitionalHtml == _legacyRtl,
      'Visible largest chapter',
    );
    final scroll = _elements()
        .whereType<StatefulElement>()
        .map((e) => e.state)
        .whereType<ScrollableState>()
        .where((s) => s.position.maxScrollExtent > 0)
        .first;
    if (_nativeTouch) {
      final initial = ReadingLocatorCodec.encode(renderer.initialPosition);
      _check(
        initial.value == ReadingLocatorCodec.encode(entryLocator).value,
        'Formal renderer receives exact persisted locator',
      );
      report['rendererInitialLocator'] = jsonDecode(initial.value);
      if (cold) {
        final ack = File('${root.path}/touch-done');
        if (await ack.exists()) await ack.delete();
        final context = scroll.context;
        if (!context.mounted) throw StateError('Native touch view unmounted');
        final box = context.findRenderObject()! as RenderBox;
        final origin = box.localToGlobal(Offset.zero);
        final before = scroll.position.pixels;
        await File('${root.path}/touch-request.json').writeAsString(
          jsonEncode({
            'pid': pid,
            'x': origin.dx + box.size.width / 2,
            'fromY': origin.dy + box.size.height * .8,
            'toY': origin.dy + box.size.height * .3,
            'devicePixelRatio': View.of(context).devicePixelRatio,
          }),
          flush: true,
        );
        await _until(() => ack.existsSync(), 'Native swipe acknowledgement');
        if (_noteReproOffset > 0) {
          // 仅用于重建失败现场的诊断初始视口，不作为原生滚动验收结果。
          scroll.position.jumpTo(_noteReproOffset.toDouble());
          report['programmaticReproductionViewport'] = true;
        }
        await _until(
          () =>
              !scroll.position.isScrollingNotifier.value &&
              scroll.position.pixels > before + 100,
          'Native touch scroll moves viewport',
        );
        // 等正式阅读器的防抖写入，不直接调用保存回调或替代位置仓储。
        ReadingProgress? progress;
        String? lastValue;
        double? lastPixels;
        DateTime? stableSince;
        final sampling = Stopwatch()..start();
        final samples = <Map<String, Object?>>[];
        report['nativeProgressSamples'] = samples;
        final deadline = DateTime.now().add(const Duration(seconds: 30));
        do {
          progress = await progressRepository.load(_sampleId);
          final value = progress == null
              ? null
              : ReadingLocatorCodec.encode(progress.locator).value;
          final pixels = scroll.position.pixels;
          final now = DateTime.now();
          // 滚动已停时数据库可能仍是前一次滑动的值；从最后一次写入／视口变化起计稳态。
          if (value != lastValue || pixels != lastPixels) {
            lastValue = value;
            lastPixels = pixels;
            stableSince = now;
            samples.add({
              'elapsedMs': sampling.elapsedMilliseconds,
              'pixels': pixels,
              'locator': value == null ? null : jsonDecode(value),
            });
          }
          if (progress?.locator case TextOffsetLocator(textRange: final range?)
              when range.start > 0 &&
                  !scroll.position.isScrollingNotifier.value &&
                  stableSince != null &&
                  now.difference(stableSince) >=
                      const Duration(milliseconds: 500)) {
            break;
          }
          _check(
            now.isBefore(deadline),
            'Native progress reaches persisted steady state',
          );
          await Future<void>.delayed(const Duration(milliseconds: 25));
        } while (true);
        final saved = ReadingLocatorCodec.encode(progress!.locator);
        await Future<void>.delayed(const Duration(milliseconds: 500));
        _check(
          ReadingLocatorCodec.encode(
                (await progressRepository.load(_sampleId))!.locator,
              ).value ==
              saved.value,
          'Native progress remains stable after scrolling stops',
        );
        await expectedTouch.writeAsString(saved.value);
        report['savedTouchLocator'] = jsonDecode(saved.value);
        report['nativeScrollDelta'] = scroll.position.pixels - before;
      } else {
        await _until(
          () => scroll.position.pixels > 0,
          'Restored native viewport',
        );
        report['restoredScrollPixels'] = scroll.position.pixels;
        report['nativeTouchProgressRestored'] = true;
      }
      if (_nativeAnnotation) {
        final annotations = container.read(readingAnnotationRepositoryProvider);
        final expected = File('${root.path}/annotation-expected.json');
        if (cold) {
          Future<void> requestAnnotation(String phase) async {
            if (_nativeNote) {
              double? previousPixels;
              double? previousInsets;
              DateTime? stableSince;
              await _until(() {
                final pixels = scroll.position.pixels;
                final insets = View.of(scroll.context).viewInsets.bottom;
                final now = DateTime.now();
                if (pixels != previousPixels || insets != previousInsets) {
                  previousPixels = pixels;
                  previousInsets = insets;
                  stableSince = now;
                }
                return insets == 0 &&
                    !scroll.position.isScrollingNotifier.value &&
                    stableSince != null &&
                    now.difference(stableSince!) >=
                        const Duration(milliseconds: 500);
              }, 'Native note viewport settles after keyboard dismissal');
            }
            final ackName = _nativeNote
                ? 'annotation-done-$phase'
                : 'annotation-done';
            final ack = File('${root.path}/$ackName');
            if (await ack.exists()) await ack.delete();
            final context = scroll.context;
            if (!context.mounted) throw StateError('Annotation view unmounted');
            final box = context.findRenderObject()! as RenderBox;
            final viewportCenter = box.localToGlobal(
              box.size.center(Offset.zero),
            );
            final center = _nativeNote || _nativeHandle
                ? _nativeWordTarget(
                    viewportCenter,
                    box.localToGlobal(Offset.zero) & box.size,
                  )
                : viewportCenter;
            final gestureClock = Stopwatch()..start();
            final pointerEvents = <Map<String, Object?>>[];
            final selections = <Map<String, Object?>>[];
            String? lastSelection;
            var lastMoveMs = -100;
            void observePointer(PointerEvent event) {
              final ms = gestureClock.elapsedMilliseconds;
              if (event is PointerMoveEvent && ms - lastMoveMs < 50) return;
              if (event is PointerMoveEvent) lastMoveMs = ms;
              pointerEvents.add({
                'elapsedMs': ms,
                'type': event.runtimeType.toString(),
                'kind': event.kind.name,
                'x': event.position.dx,
                'y': event.position.dy,
              });
            }

            if (_nativeSelection || _nativeNote) {
              if (_nativeNote) {
                report['noteSelectionSamples-$phase'] = selections;
                report['notePointerEvents-$phase'] = pointerEvents;
              }
              report['selectionPointerEvents'] = pointerEvents;
              report['selectionSamples'] = selections;
              GestureBinding.instance.pointerRouter.addGlobalRoute(
                observePointer,
              );
            }
            try {
              await File('${root.path}/annotation-request.json').writeAsString(
                jsonEncode({
                  'pid': pid,
                  'x': center.dx,
                  'y': center.dy,
                  'devicePixelRatio': View.of(context).devicePixelRatio,
                  'phase': phase,
                  if (_nativeSelection)
                    'dragToY': box
                        .localToGlobal(
                          Offset(box.size.width / 2, box.size.height * .65),
                        )
                        .dy,
                  if (_nativeNote)
                    'noteText': phase.startsWith('note-cancel')
                        ? 'Cancelled EPUB note'
                        : phase.startsWith('edit-')
                        ? _editedNoteText
                        : _noteText,
                }),
                flush: true,
              );
              await _until(() {
                if (_nativeSelection || _nativeNote) {
                  final current = <Map<String, Object?>>[];
                  for (final widget
                      in _elements()
                          .map((e) => e.widget)
                          .whereType<SelectionContainer>()) {
                    final content = widget.delegate?.getSelectedContent();
                    if (content == null || content.plainText.isEmpty) continue;
                    final delegate = widget.delegate!;
                    final range = delegate.getSelection();
                    if (_nativeHandle &&
                        widget.child is Listener &&
                        delegate is StaticSelectionContainerDelegate &&
                        delegate.value.startSelectionPoint != null &&
                        delegate.value.endSelectionPoint != null) {
                      final controls = Platform.isIOS
                          ? cupertinoTextSelectionHandleControls
                          : materialTextSelectionHandleControls;
                      Map<String, double> handle(bool start) {
                        final point = start
                            ? delegate.value.startSelectionPoint!
                            : delegate.value.endSelectionPoint!;
                        final type = point.handleType;
                        final anchor = controls.getHandleAnchor(
                          type,
                          point.lineHeight,
                        );
                        final size = controls.getHandleSize(point.lineHeight);
                        final global = MatrixUtils.transformPoint(
                          delegate.getTransformTo(null),
                          point.localPosition,
                        );
                        final center =
                            global - anchor + size.center(Offset.zero);
                        return {'x': center.dx, 'y': center.dy};
                      }

                      File('${root.path}/selection-handles.json')
                          .writeAsStringSync(
                            jsonEncode({
                              'pid': pid,
                              'startOffset': range?.startOffset,
                              'endOffset': range?.endOffset,
                              'characters': content.plainText.length,
                              'start': handle(true),
                              'end': handle(false),
                              'devicePixelRatio': View.of(context)
                                  .devicePixelRatio,
                            }),
                          );
                    }
                    current.add({
                      'characters': content.plainText.length,
                      if (_nativeNote) 'text': content.plainText,
                      'start': range?.startOffset,
                      'end': range?.endOffset,
                    });
                  }
                  final encoded = jsonEncode(current);
                  if (encoded != lastSelection) {
                    lastSelection = encoded;
                    selections.add({
                      'elapsedMs': gestureClock.elapsedMilliseconds,
                      'selections': current,
                    });
                  }
                }
                return ack.existsSync();
              }, 'Native annotation UI: $phase');
            } finally {
              if (_nativeSelection || _nativeNote) {
                GestureBinding.instance.pointerRouter.removeGlobalRoute(
                  observePointer,
                );
              }
            }
            await _until(
              () => !_elements().any((e) => e.widget is AlertDialog),
              'Native note editor closes',
            );
          }

          if (_nativeNote) {
            for (var cycle = 0; cycle < _noteCancelCycles; cycle++) {
              await requestAnnotation(
                _noteCancelCycles == 1 ? 'note-cancel' : 'note-cancel-$cycle',
              );
              _check(
                (await annotations.list(_sampleId)).isEmpty,
                'Cancelled note is not persisted: $cycle',
              );
              await note('native-note-cancelled-$cycle');
            }
            report['nativeNoteCancellation'] = true;
            await note('native-note-cancelled');
            await requestAnnotation('note-save');
            if (_nativeNoteEdit) {
              final original = (await annotations.list(_sampleId)).single;
              String identity(ReadingAnnotation a) => jsonEncode({
                'id': a.id,
                'publicationId': a.publicationId,
                'locator': ReadingLocatorCodec.encode(a.locator).value,
                'quote': a.quote,
                'createdAt': a.createdAt.toIso8601String(),
              });
              _check(
                original.note == _noteText &&
                    original.color == AnnotationColor.blue,
                'Original note exists before editing',
              );
              await requestAnnotation('edit-cancel');
              final cancelled = (await annotations.list(_sampleId)).single;
              _check(
                identity(cancelled) == identity(original) &&
                    cancelled.note == original.note &&
                    cancelled.color == original.color &&
                    cancelled.updatedAt == original.updatedAt,
                'Cancelled edit preserves every persisted annotation field',
              );
              report['nativeNoteEditCancellation'] = true;
              await note('native-note-edit-cancelled');
              await requestAnnotation('edit-save');
              final edited = (await annotations.list(_sampleId)).single;
              _check(
                identity(edited) == identity(original) &&
                    edited.note == _editedNoteText &&
                    edited.color == AnnotationColor.green &&
                    edited.updatedAt.isAfter(original.updatedAt),
                'Saved edit updates same annotation and preserves source identity',
              );
              report['nativeNoteEditSaved'] = true;
              report['noteBeforeEdit'] = {
                'id': original.id,
                'note': original.note,
                'color': original.color.name,
                'createdAt': original.createdAt.toIso8601String(),
                'updatedAt': original.updatedAt.toIso8601String(),
              };
            }
          } else {
            await requestAnnotation('highlight');
          }
        }
        final saved = (await annotations.list(_sampleId)).single;
        if (_nativeNote) {
          _check(
            saved.note == (_nativeNoteEdit ? _editedNoteText : _noteText) &&
                saved.color ==
                    (_nativeNoteEdit
                        ? AnnotationColor.green
                        : AnnotationColor.blue),
            'Native note text and color',
          );
        }
        final range = (saved.locator as TextOffsetLocator).textRange!;
        if (_nativeSelection) {
          if (cold && _nativeHandle) {
            final events =
                report['selectionPointerEvents']! as List<Map<String, Object?>>;
            _check(
              events
                      .where((event) => event['type'] == 'PointerDownEvent')
                      .length >=
                  3,
              'Handle test uses separate long press and endpoint drags',
            );
            report['nativeHandleIndependentPointers'] = true;
          }
          if (cold) {
            final samples =
                report['selectionSamples']! as List<Map<String, Object?>>;
            _check(
              samples.any(
                (sample) =>
                    (sample['selections']! as List<Map<String, Object?>>).any(
                      (selection) =>
                          (selection['characters']! as int) > 0 &&
                          (selection['characters']! as int) < 50,
                    ),
              ),
              'Native long press selects a word before dragging',
            );
          }
          _check(
            range.end - range.start > 50 &&
                saved.quote.trim().split(RegExp(r'\s+')).length >= 3,
            'Native long-press drag expands beyond one word',
          );
        }
        _check(
          index.validate(range) == TextRangeStatus.resolved &&
              index.textFor(range) == saved.quote,
          'Native selection quote matches exact canonical range',
        );
        final identity = jsonEncode({
          'id': saved.id,
          'locator': jsonDecode(
            ReadingLocatorCodec.encode(saved.locator).value,
          ),
          'quoteSha256': sha256.convert(utf8.encode(saved.quote)).toString(),
          'color': saved.color.name,
          'note': saved.note,
          'createdAt': saved.createdAt.toIso8601String(),
          'updatedAt': saved.updatedAt.toIso8601String(),
        });
        if (cold) {
          await expected.writeAsString(identity);
        } else {
          _check(
            identity == await expected.readAsString(),
            'Exact highlight restoration',
          );
        }
        await _until(
          () => _elements()
              .map((e) => e.widget)
              .whereType<FlowChapterRenderer>()
              .where((renderer) => !renderer.previewOnly)
              .any(
                (renderer) => renderer.annotations.any(
                  (a) => a.annotation?.id == saved.id,
                ),
              ),
          'Formal renderer receives persisted highlight',
        );
        if (cold) {
          // 高亮重排会改变像素及段落布局提示；全章规范范围必须不动，重开比较完整最终记录。
          await Future<void>.delayed(const Duration(milliseconds: 500));
          final finalProgress = ReadingLocatorCodec.encode(
            (await progressRepository.load(_sampleId))!.locator,
          );
          final before = Map<String, Object?>.from(
            report['savedTouchLocator']! as Map,
          );
          final after = Map<String, Object?>.from(
            jsonDecode(finalProgress.value) as Map,
          );
          for (final hint in ['offset', 'paragraph', 'character']) {
            before.remove(hint);
            after.remove(hint);
          }
          _check(
            jsonEncode(before) == jsonEncode(after),
            'Highlight preserves exact canonical reading position',
          );
          report['preHighlightProgress'] = report['savedTouchLocator'];
          report['savedTouchLocator'] = jsonDecode(finalProgress.value);
          await expectedTouch.writeAsString(finalProgress.value);
        }
        report['nativeHighlight'] = jsonDecode(identity);
      }
      if (_nativeFootnote) {
        report['nativeFootnoteResult'] = await probeNativeEpubFootnote(
          root: root,
          cold: cold,
          container: container,
          publicationId: _sampleId,
          scroll: scroll,
          chapter: chapter,
          elements: _elements,
        );
        if (cold) {
          final finalProgress = ReadingLocatorCodec.encode(
            (await progressRepository.load(_sampleId))!.locator,
          );
          report['savedTouchLocator'] = jsonDecode(finalProgress.value);
          await expectedTouch.writeAsString(finalProgress.value);
        }
      }
      if (_nativeNavigation) {
        report['nativeNavigationResult'] = await probeNativeEpubNavigation(
          root: root,
          cold: cold,
          container: container,
          publicationId: _sampleId,
          scroll: scroll,
          textIndex: index,
          elements: _elements,
        );
        if (cold) {
          final finalProgress = ReadingLocatorCodec.encode(
            (await progressRepository.load(_sampleId))!.locator,
          );
          report['savedTouchLocator'] = jsonDecode(finalProgress.value);
          await expectedTouch.writeAsString(finalProgress.value);
        }
      }
    } else {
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
    }
    report['renderedRss'] = ProcessInfo.currentRss;
    report['processPeakRss'] = ProcessInfo.maxRss;
    _check(errors.isEmpty, 'No Flutter framework errors');
    _check(
      sha256.convert(await source.readAsBytes()).toString() == digest,
      'Original unchanged',
    );
    report['sourceDigest'] = digest;
    report['frameworkErrors'] = errors;
    report['conversionWarnings'] = warnings;
    _check(
      !warnings.any(
        (warning) => warning.startsWith('Converted font unavailable'),
      ),
      'Native embedded font registration',
    );
    report['passed'] = true;
    await warningSubscription.cancel();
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
    await warningSubscription.cancel();
    report['conversionWarnings'] = warnings;
    report['passed'] = false;
    report['errorType'] = error.runtimeType.toString();
    report['frameworkErrors'] = errors;
    await File('${root.path}/failure.txt').writeAsString('$error\n$stack');
    await note('FAILED');
    if (!Platform.isAndroid) exit(1);
  }
}
