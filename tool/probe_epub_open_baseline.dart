// 真文件／正式书库端到端单轮入口；真机 Release 和环境记录齐备后才能纳入基线。
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:fbooks/app/fbooks_app.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/data/reader/flow_document_codec.dart';
import 'package:fbooks/data/reader/local_epub_flow_conversion.dart';
import 'package:fbooks/data/reader/local_flow_conversion_artifacts.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/domain/reading/flow_conversion_artifact.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:logging/logging.dart';

import 'epub_native_probe_paths.dart';
import 'epub_open_performance_recorder.dart';
import 'epub_open_probe_host.dart';

const _sample = String.fromEnvironment(
  'FBOOKS_OPEN_SAMPLE',
  defaultValue: 'moby',
);
const _id = 'epub-open-$_sample';
final _digest = switch (_sample) {
  'moby' => '81bc079841a38e91a02a7776d04786a2fc311cfd300064e9fc533ce7c54cf7b4',
  'children' =>
    '191d14d07bcaefde647e494256f73d789f265c8edc46c404320641b23c86b76a',
  'local' => 'a31973b35b706fc1cbcf752e2d5e4f4afb46f385b313628d33be8f584cc4b8f0',
  'windows' =>
    'ebad50880d61d5b5ffef694044ecc9256c0bcf439844ba9c5ba6cf33a42564f9',
  'images' =>
    '7b98dff356241bf307e46fdaf3f5167accba5ed015fe560dcfdd57b464a3b540',
  'images-paged' =>
    '0b3175b9a5790f4d51ba455f235745b4a13946b95f6d56fabf091c975ad04ddd',
  'complex' =>
    '5bbec4dde4851d4a3993c0b54e275e917bd16ca825cfed5486304a62c3a52334',
  _ => throw ArgumentError('Unsupported baseline fixture: $_sample'),
};
final _fileName = switch (_sample) {
  'moby' => 'moby-dick.epub',
  'children' => 'childrens-literature.epub',
  'local' => 'local.epub',
  'windows' => 'million-paragraphs.epub',
  'complex' => 'complex-reading.epub',
  'images' => 'complex-reading-images.epub',
  'images-paged' => 'complex-reading-images-paged.epub',
  _ => throw ArgumentError('Unsupported baseline fixture: $_sample'),
};
const _run = String.fromEnvironment(
  'FBOOKS_OPEN_RUN',
  defaultValue: '20261125-smoke',
);
const _freshDirectory = bool.fromEnvironment('FBOOKS_OPEN_FRESH_DIRECTORY');
// 来自独立主机真实文件契约；测量进程不为取得此位置预开正文。
final _source = switch (_sample) {
  'moby' => TextRange(
    chapterKey: 'epub:preface_001.xhtml#',
    revision: '424-167e7128-fb38708a',
    start: 20,
    end: 20,
  ),
  'children' => TextRange(
    chapterKey: 'epub:nav.xhtml#',
    revision: '913-9528c448-ec664360',
    start: 20,
    end: 20,
  ),
  'local' => TextRange(
    chapterKey: 'epub:chapter5.html#',
    revision: '381-469b63e0-87413cc2',
    start: 20,
    end: 20,
  ),
  'windows' => TextRange(
    chapterKey: 'epub:chapter.xhtml#',
    revision: '1599690-46aa3ca3-a5ff2325',
    start: 20,
    end: 20,
  ),
  'images' => TextRange(
    chapterKey: 'epub:chapter.xhtml#',
    revision: '182148-a710746f-7e9bafa5',
    start: 20,
    end: 20,
  ),
  'images-paged' => TextRange(
    chapterKey: 'epub:chapter.xhtml#',
    revision: '182148-cb040033-4838aae5',
    start: 20,
    end: 20,
  ),
  'complex' => TextRange(
    chapterKey: 'epub:chapter.xhtml#',
    revision: '182148-a710746f-7e9bafa5',
    start: 20,
    end: 20,
  ),
  _ => throw ArgumentError('Unsupported baseline fixture: $_sample'),
};
final _locator = TextOffsetLocator(
  chapterIndex: switch (_sample) {
    'moby' => 3,
    'children' => 1,
    'local' => 5,
    'windows' => 0,
    'complex' => 0,
    'images' => 0,
    'images-paged' => 0,
    _ => throw ArgumentError('Unsupported baseline fixture: $_sample'),
  },
  offset: 0,
  textRange: _source,
);

final class _Observer extends ProviderObserver {
  int starts = 0;
  bool ready = false;
  bool compatibilityExposed = false;
  String? compatibilityReason;
  int? chapterCount;
  var completed = Completer<void>();
  final failures = <String>[];
  final events = <Map<String, Object?>>[];
  EpubOpenPerformanceRecorder? recorder;
  void resetCycle() {
    starts = 0;
    ready = false;
    compatibilityExposed = false;
    compatibilityReason = null;
    chapterCount = null;
    completed = Completer<void>();
    failures.clear();
    events.clear();
  }

  void _record(String phase) =>
      events.add({'phase': phase, 'atUs': recorder?.monotonicUs});
  @override
  void didAddProvider(ProviderObserverContext context, Object? value) {
    if (context.provider == flowPublicationConverterProvider) {
      _record('converterProviderCreated');
    }
    if (context.provider == flowConversionArtifactsProvider) {
      _record('artifactRepositoryProviderCreated');
    }
    if (context.provider == flowReadingSessionFactoryProvider) {
      _record('factoryProviderCreated');
    }
    if (context.provider == flowReadingSessionProvider(_id)) {
      starts++;
      _record('targetReadingProviderCreated');
      ready = value is AsyncData<FlowReadingSession>;
    }
    // 书籍详情的内容数查询也会打开正文工厂，不能暗中预热后再测封面。
    if (context.provider == publicationContentInfoProvider(_id)) {
      starts++;
      _record('targetContentInfoProviderCreated');
    }
  }

  @override
  void didUpdateProvider(
    ProviderObserverContext context,
    Object? previousValue,
    Object? newValue,
  ) {
    if (context.provider == flowPublicationConverterProvider) {
      _record('converterProviderUpdated:${newValue.runtimeType}');
    }
    if (context.provider == flowConversionArtifactsProvider) {
      _record('artifactRepositoryProviderUpdated:${newValue.runtimeType}');
    }
    if (context.provider == flowReadingSessionProvider(_id)) {
      ready = newValue is AsyncData<FlowReadingSession>;
      if (ready) {
        final session = (newValue as AsyncData<FlowReadingSession>).value;
        chapterCount = session.document.chapters.length;
        compatibilityExposed = session is FlowCompatibilityReadingSession;
        if (session is FlowCompatibilityReadingSession) {
          compatibilityReason = (session as FlowCompatibilityReadingSession)
              .compatibilityReason
              ?.name;
        }
        _record('targetReadingProviderData');
        if (!completed.isCompleted) completed.complete();
      }
    }
  }

  @override
  void providerDidFail(
    ProviderObserverContext context,
    Object error,
    StackTrace stackTrace,
  ) {
    failures.add(
      '${context.provider.name ?? context.provider.runtimeType}: $error',
    );
  }
}

// 只读诊断；不读取正文内容，不把目录存在当作已发布缓存。
Map<String, Object?> _cacheState(Directory root) {
  final paths = <String>[];
  if (!root.existsSync()) return {'fileCount': 0, 'chapterFiles': []};
  var truncated = false;
  for (final entity in root.listSync(recursive: true, followLinks: false)) {
    if (entity is! File) continue;
    paths.add(entity.path.substring(root.path.length));
    if (paths.length >= 8192) {
      truncated = true;
      break;
    }
  }
  paths.sort();
  final chapters = paths.where((p) => p.contains('/chapters/')).toList();
  return {
    'fileCount': paths.length,
    'truncated': truncated,
    'publishedHeads': paths.where((p) => p.endsWith('/head')).toList(),
    'chapterFileCount': chapters.length,
    'firstChapterFiles': chapters.take(4).toList(),
    'lastChapterFiles': chapters.reversed.take(4).toList(),
    'otherFiles': paths
        .where((p) => !p.contains('/chapters/') && !p.contains('/resources/'))
        .take(12)
        .toList(),
  };
}

typedef EpubOpenBaselineContext = ({
  Directory root,
  File source,
  String sourceDigest,
  String runDirectory,
  bool longChapter,
  LocalDatabase database,
  String publicationId,
  TextOffsetLocator locator,
  List<String> errors,
});

Future<void> main() => runEpubOpenBaseline(
  repeatCount: const int.fromEnvironment('FBOOKS_OPEN_REPEAT_COUNT'),
);

/// 后续阅读量具只在真实点击和正文raster验收成功后接管，不触发程序化阅读。
Future<void> runEpubOpenBaseline({
  bool longChapter = false,
  int repeatCount = 0,
  TextReadingMode? readingMode,
  int complexReadingStart = 52435,
  Future<void> Function(EpubOpenBaselineContext context)? afterOpen,
}) async {
  if (complexReadingStart < 0 || complexReadingStart >= 182148) {
    throw ArgumentError.value(complexReadingStart, 'complexReadingStart');
  }
  WidgetsFlutterBinding.ensureInitialized();
  await awaitEpubProbeViewport();
  // 独立主机契约已验证原件摘要与这些位置；量具进程不为定位预读正文。
  final initialLocator = !longChapter
      ? _locator
      : switch (_sample) {
          'moby' => TextOffsetLocator(
            chapterIndex: 59,
            offset: 0,
            textRange: TextRange(
              chapterKey: 'epub:chapter_054.xhtml#',
              revision: '36915-fff0784-6e2e3dd4',
              start: 20,
              end: 20,
            ),
          ),
          'local' => TextOffsetLocator(
            chapterIndex: 19,
            offset: 0,
            textRange: TextRange(
              chapterKey: 'epub:chapter19.html#',
              revision: '20330-191befab-3ebfa5f7',
              start: 20,
              end: 20,
            ),
          ),
          'windows' => TextOffsetLocator(
            chapterIndex: 0,
            offset: 0,
            textRange: TextRange(
              chapterKey: 'epub:chapter.xhtml#',
              revision: '1599690-46aa3ca3-a5ff2325',
              // 第二窗末尾前200字符；首次跨界应淘汰首窗并加载新尾窗。
              start: 63726,
              end: 63726,
            ),
          ),
          'images' || 'images-paged' => TextOffsetLocator(
            chapterIndex: 0,
            offset: 0,
            textRange: TextRange(
              chapterKey: 'epub:chapter.xhtml#',
              revision: _sample == 'images-paged'
                  ? '182148-cb040033-4838aae5'
                  : '182148-a710746f-7e9bafa5',
              start: complexReadingStart,
              end: complexReadingStart,
            ),
          ),
          'complex' => TextOffsetLocator(
            chapterIndex: 0,
            offset: 0,
            // 默认第十组首个表格单元格；各冻结场景须预先核对所选规范位置。
            textRange: TextRange(
              chapterKey: 'epub:chapter.xhtml#',
              revision: '182148-a710746f-7e9bafa5',
              start: complexReadingStart,
              end: complexReadingStart,
            ),
          ),
          _ => throw ArgumentError('No pinned long chapter for $_sample'),
        };
  Future<Map<String, Object?>?> iosHardwareState() async => Platform.isIOS
      ? await const MethodChannel('fbooks.acceptance/identity')
            .invokeMapMethod<String, Object?>('performanceState')
      : null;
  var hardwareBefore = await iosHardwareState();
  // 首转重复组使用同一APK，每个进程保留自己的独立目录，不删除或重置既有产物。
  if (repeatCount < 0 || repeatCount > 20) {
    throw ArgumentError.value(repeatCount, 'repeatCount');
  }
  final runDirectory = _freshDirectory
      ? '$_run-$pid-${DateTime.now().microsecondsSinceEpoch}'
      : _run;
  final root = await Directory(
    await isolatedNativeEpubProbePath(
      (await getApplicationSupportDirectory()).path,
      'epub-open-$_sample-$runDirectory',
    ),
  ).create(recursive: true);
  final source = File('${root.path}/$_fileName');
  if (!source.existsSync()) {
    final data = await rootBundle.load('fixtures/$_fileName');
    await source.writeAsBytes(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  }
  if ((await sha256.bind(source.openRead()).first).toString() != _digest) {
    throw StateError(
      'Baseline source digest differs from independent locator fixture',
    );
  }
  final cache = Directory('${root.path}/cache');
  final fingerprint = LocalFlowConversionArtifacts.directoryNameForKey(
    FlowConversionKey(
      publicationId: _id,
      assetId: 'moby-source',
      sourceDigest: _digest,
      converterVersion: LocalEpubFlowConversion.chapterConverterVersion,
      profileVersion: LocalEpubFlowConversion.profileVersion,
      documentVersion: FlowDocumentCodec.version,
    ),
  );
  final expectedHead = '${cache.path}/$fingerprint/head';
  // 只认当前版本键的发布头，旧版本目录不能使首转误归为缓存重开。
  var beforeHeads =
      FileSystemEntity.typeSync(expectedHead, followLinks: false) ==
          FileSystemEntityType.file
      ? ['/$fingerprint/head']
      : <String>[];
  final database = LocalDatabase.forTesting(
    NativeDatabase(File('${root.path}/library.sqlite')),
  );
  final publications = DriftPublicationRepository(database);
  if (await publications.findById(_id) == null) {
    await publications.save(
      Publication(
        id: _id,
        source: const LibrarySource(
          id: 'local',
          kind: LibrarySourceKind.local,
          name: 'Local',
        ),
        title: '$_sample baseline',
        format: PublicationFormat.epub,
        assets: [
          PublicationAsset(
            id: 'moby-source',
            publicationId: _id,
            kind: PublicationAssetKind.localFile,
            location: source.uri,
          ),
        ],
      ),
    );
    await DriftReadingProgressRepository(database).save(
      ReadingProgress(
        publicationId: _id,
        locator: initialLocator,
        updatedAt: DateTime.now(),
      ),
    );
  }
  final progress = await DriftReadingProgressRepository(database).load(_id);
  final storedPublication = await publications.findById(_id);
  final sourceLocationMatches =
      storedPublication?.assets.single.location == source.uri;
  final loadedLocator = progress?.locator;
  final savedBeforeCycles = loadedLocator;
  if (savedBeforeCycles is! TextOffsetLocator ||
      savedBeforeCycles.textRange == null ||
      savedBeforeCycles.textRange!.chapterKey !=
          initialLocator.textRange!.chapterKey ||
      savedBeforeCycles.textRange!.revision !=
          initialLocator.textRange!.revision) {
    throw StateError(
      'Saved locator incompatible with independent source fixture',
    );
  }
  TextOffsetLocator saved = savedBeforeCycles;
  final observer = _Observer();
  final errors = <String>[];
  FlutterError.onError = (details) => errors.add(details.exceptionAsString());
  var recorder = EpubOpenPerformanceRecorder(
    publicationId: _id,
    expectedSource: saved.textRange!,
    readerWorkStarts: () => observer.starts,
    root: () => WidgetsBinding.instance.rootElement,
    hasReadingSession: () => observer.ready,
  );
  observer.recorder = recorder;
  final stageLogs = <Map<String, Object?>>[];
  var logObserverUs = 0;
  hierarchicalLoggingEnabled = true;
  final logger = Logger('reader.conversion')
    ..level = const bool.fromEnvironment('FBOOKS_OPEN_DETAIL_TRACE')
        ? Level.FINEST
        : Level.FINER;
  final subscription = logger.onRecord.listen((record) {
    final started = recorder.monotonicUs;
    stageLogs.add({'atUs': started, 'message': record.message});
    logObserverUs += recorder.monotonicUs - started;
  });
  final legacyLogger = Logger('reader.flow')..level = Level.FINE;
  final legacySubscription = legacyLogger.onRecord.listen((record) {
    stageLogs.add({'atUs': recorder.monotonicUs, 'message': record.message});
  });
  var cycleNumber = 0;
  int? libraryIdleRss;
  void write(String name, Map<String, Object?> value) {
    final file = File('${root.path}/$name.tmp');
    file.writeAsStringSync(
      jsonEncode({
        'pid': pid, 'instrumentationOnly': false,
        'cycleNumber': cycleNumber, 'sameProcessRepeat': repeatCount > 0,
        'expectedRepeatCount': repeatCount,
        'libraryIdleRssBytes': libraryIdleRss,
        'reportObservedRssBytes': ProcessInfo.currentRss,
        // 由外部采集器核对物理设备、热状态及完整环境，入口不自行宣告硬件资格。
        'eligibleForHardwareBaseline': false,
        'buildMode': kReleaseMode
            ? 'release'
            : (kProfileMode ? 'profile' : 'debug'),
        'sampleSha256': _digest, 'sourceBytes': source.lengthSync(),
        'runDirectory': runDirectory, 'freshDirectory': _freshDirectory,
        'longChapter': longChapter,
        'iosHardwareBefore': hardwareBefore,
        'sourceLocationMatchesPublication': sourceLocationMatches,
        'savedLocator': ReadingLocatorCodec.encode(saved).value,
        'conversionHeadsBeforeTap': beforeHeads,
        'expectedConversionFingerprint': fingerprint,
        'cacheStateAtReport': _cacheState(cache),
        'cacheStateObserved': beforeHeads.isEmpty
            ? 'noPublishedArtifactWithSavedLocator'
            : 'publishedArtifactPresent',
        'sourceUnchanged':
            sha256.convert(source.readAsBytesSync()).toString() == _digest,
        'providerEvents': observer.events,
        'stageLogs': stageLogs, 'stageLogObserverWorkUs': logObserverUs,
        'providerFailures': observer.failures,
        'compatibilityExposed': observer.compatibilityExposed,
        'compatibilityReason': observer.compatibilityReason,
        'chapterCount': observer.chapterCount, ...value,
      }),
    );
    file.renameSync('${root.path}/$name');
  }

  // 两端 Release 只开放枚举文件的只读回环通道，不提供写入或触发阅读接口。
  if (Platform.isAndroid || Platform.isIOS) {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 18767);
    server.listen((request) async {
      try {
        if (request.method != 'GET' ||
            !{
              '/ready.json',
              '/report.json',
              '/diagnostic.json',
              '/environment-after.json',
              '/reading-ready.json',
              '/reading-state.json',
              '/reading-report.json',
              for (var i = 1; i <= repeatCount; i++) ...[
                '/repeat-$i-ready.json',
                '/repeat-$i-report.json',
                '/repeat-$i-environment-after.json',
              ],
            }.contains(request.uri.path)) {
          request.response.statusCode = HttpStatus.notFound;
        } else {
          final file = File('${root.path}${request.uri.path}');
          if (file.existsSync()) {
            request.response.add(await file.readAsBytes());
          } else {
            request.response.statusCode = HttpStatus.notFound;
          }
        }
      } finally {
        await request.response.close();
      }
    });
  }
  final input = EpubOpenProbeInput();
  final app = ProviderScope(
    observers: [observer],
    overrides: [
      localDatabaseProvider.overrideWithValue(database),
      flowConversionDirectoryProvider.overrideWith((ref) async => cache),
      if (readingMode != null)
        effectiveTextReadingPreferencesProvider(_id).overrideWith((ref) async {
          final preferences = await ref.watch(
            textReadingPreferencesProvider.future,
          );
          return preferences.copyWith(mode: readingMode);
        }),
    ],
    child: const FbooksApp(),
  );
  for (cycleNumber = 0; cycleNumber <= repeatCount; cycleNumber++) {
    if (cycleNumber > 0) {
      observer.resetCycle();
      stageLogs.clear();
      logObserverUs = 0;
      recorder = EpubOpenPerformanceRecorder(
        publicationId: _id,
        expectedSource: saved.textRange!,
        readerWorkStarts: () => observer.starts,
        root: () => WidgetsBinding.instance.rootElement,
        hasReadingSession: () => observer.ready,
      );
      observer.recorder = recorder;
    }
    void cycleWrite(String name, Map<String, Object?> value) =>
        write(cycleNumber == 0 ? name : 'repeat-$cycleNumber-$name', value);
    await runEpubOpenProbe(
      input: input,
      app: cycleNumber == 0 ? app : null,
      recorder: recorder,
      locator: saved,
      write: cycleWrite,
      errors: errors,
      throwOnError: repeatCount > 0,
      beforeArm: repeatCount == 0
          ? null
          : () async {
              // 只有封面实际可命中后才读取最新进度；不触发阅读工厂或清理缓存。
              final latest = await DriftReadingProgressRepository(database)
                  .load(_id);
              final locator = latest?.locator;
              final range = locator is TextOffsetLocator
                  ? locator.textRange
                  : null;
              final expected = initialLocator.textRange!;
              if (locator is! TextOffsetLocator ||
                  range == null ||
                  locator.chapterIndex != initialLocator.chapterIndex ||
                  range.chapterKey != expected.chapterKey ||
                  range.revision != expected.revision ||
                  range.start != expected.start ||
                  range.end != expected.end) {
                throw StateError('Repeat changed the canonical saved position');
              }
              saved = locator;
              hardwareBefore = await iosHardwareState();
              beforeHeads = File(expectedHead).existsSync()
                  ? ['/$fingerprint/head']
                  : <String>[];
              libraryIdleRss = ProcessInfo.currentRss;
            },
    );
    if (Platform.isIOS) {
      cycleWrite('environment-after.json', {
        'iosHardwareAfter': await iosHardwareState(),
      });
    }
    // 失败轮保留报告并停止，不等待主机重发点击来覆盖失败。
    if (repeatCount > 0) await recorder.completed;
  }
  cycleNumber = repeatCount;

  // 30 秒测量结果已封存。诊断继续等待只用于查明慢阶段，不升级为通过样本。
  if (!observer.ready) {
    Object? diagnosticError;
    try {
      await observer.completed.future.timeout(const Duration(seconds: 90));
    } catch (error) {
      diagnosticError = error;
    }
    write('diagnostic.json', {
      'diagnosticOnly': true,
      'measurementDeadlineSeconds': 30,
      'lateSessionReady': observer.ready,
      'diagnosticError': diagnosticError?.toString(),
      'atUs': recorder.monotonicUs,
    });
  }
  await subscription.cancel();
  await legacySubscription.cancel();
  if (afterOpen != null) {
    await recorder.completed;
    await afterOpen((
      root: root,
      source: source,
      sourceDigest: _digest,
      runDirectory: runDirectory,
      longChapter: longChapter,
      database: database,
      publicationId: _id,
      locator: saved,
      errors: errors,
    ));
  }
}
