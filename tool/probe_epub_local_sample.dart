// 用户本地 EPUB 的隔离验收入口；书籍仅注册在临时宿主，不写入仓库。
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
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/converted_flow_book.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/domain/reading/reading_bookmark.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import 'epub_native_probe_paths.dart';
import 'epub_probe_reports.dart';

const _releaseBenchmark = bool.fromEnvironment(
  'FBOOKS_LOCAL_RELEASE_BENCHMARK',
);
const _windowBoundary = bool.fromEnvironment('FBOOKS_WINDOW_BOUNDARY_PROBE');
const _digest = String.fromEnvironment('FBOOKS_LOCAL_EPUB_SHA256');
const _reason = String.fromEnvironment('FBOOKS_EXPECT_COMPATIBILITY');
const _id = 'local-epub-acceptance';
const _controlledScroll = bool.fromEnvironment(
  'FBOOKS_LOCAL_CONTROLLED_SCROLL',
);
// 人工操作使用独立回执协议，不共用自动化输入的截止时间。
const _manualScroll = bool.fromEnvironment('FBOOKS_LOCAL_MANUAL_SCROLL');
const _run = String.fromEnvironment(
  'FBOOKS_LOCAL_PROBE_RUN',
  defaultValue: '20261123',
);
void _check(bool value, String label) {
  if (!value) throw StateError(label);
}

Future<void> _until(bool Function() ready, String label) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (!ready()) {
    _check(DateTime.now().isBefore(deadline), label);
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
}

List<Element> _elements() {
  final result = <Element>[];
  void visit(Element e) {
    result.add(e);
    e.visitChildElements(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildElements(visit);
  return result;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _check(
    !_manualScroll || !_controlledScroll,
    'Manual scroll must use native touch transport',
  );
  _check(
    RegExp(r'^[a-f0-9]{64}$').hasMatch(_digest),
    'Explicit local sample digest required',
  );
  _check(
    !_releaseBenchmark || (kReleaseMode && _controlledScroll && !_manualScroll),
    'Release benchmark requires Release mode and controlled scrolling',
  );
  runApp(
    const MaterialApp(home: Scaffold(body: Text('Local EPUB acceptance'))),
  );
  final root = Directory(
    await isolatedNativeEpubProbePath(
      (await getApplicationSupportDirectory()).path,
      'epub-local-${_digest.substring(0, 12)}-$_run',
    ),
  );
  await root.create(recursive: true);
  if (_releaseBenchmark && Platform.isAndroid) {
    await serveEpubProbeReports(root);
  }
  final cold = !File('${root.path}/first-complete').existsSync();
  final report = <String, Object?>{
    'releaseBenchmark': _releaseBenchmark,
    'pid': pid,
    'platform': Platform.operatingSystem,
    'buildMode': kDebugMode ? 'debug' : (kProfileMode ? 'profile' : 'release'),
    'cold': cold,
    'sourceDigest': _digest,
    'expectedCompatibilityReason': _reason,
  };
  final errors = <String>[];
  FlutterError.onError = (details) => errors.add(details.exceptionAsString());
  final database = LocalDatabase.forTesting(
    NativeDatabase(File('${root.path}/library.sqlite')),
  );
  final container = ProviderContainer(
    overrides: [
      localDatabaseProvider.overrideWithValue(database),
      flowConversionDirectoryProvider.overrideWith(
        (ref) async => Directory('${root.path}/cache'),
      ),
    ],
  );
  try {
    final source = File('${root.path}/local.epub');
    if (!source.existsSync()) {
      final data = await rootBundle.load('fixtures/local.epub');
      await source.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    }
    _check(
      sha256.convert(await source.readAsBytes()).toString() == _digest,
      'Pinned local source',
    );
    report['sourceBytes'] = await source.length();
    final publication = Publication(
      id: _id,
      title: 'Local EPUB acceptance',
      format: PublicationFormat.epub,
      source: const LibrarySource(
        id: 'acceptance',
        kind: LibrarySourceKind.local,
        name: 'Acceptance',
      ),
      assets: [
        PublicationAsset(
          id: 'local-source',
          publicationId: _id,
          kind: PublicationAssetKind.localFile,
          location: source.uri,
        ),
      ],
    );
    await container.read(publicationRepositoryProvider).save(publication);
    final prepareClock = Stopwatch()..start();
    final session = await container
        .read(flowReadingSessionFactoryProvider)
        .open(publication);
    final reason =
        (session as FlowCompatibilityReadingSession)
            .compatibilityReason
            ?.name ??
        '';
    _check(reason == _reason, 'Exact expected formal compatibility selection');
    report['compatibilityReason'] = reason.isEmpty ? null : reason;
    report['chapters'] = session.document.chapters.length;
    report['prepareMs'] = prepareClock.elapsedMilliseconds;
    report['rssAfterPrepareBytes'] = ProcessInfo.currentRss;
    report['scrollTransport'] = _controlledScroll
        ? 'flutter-scroll-position'
        : (_manualScroll ? 'manual-native-touch' : 'native-touch');
    if (reason.isEmpty) {
      final lightweight = session.document.chapters.every(
        (chapter) =>
            chapter.text.isEmpty &&
            chapter.blocks.isEmpty &&
            chapter.embeddedFonts.isEmpty,
      );
      _check(
        lightweight,
        'Formal index excludes chapter body trees and resources',
      );
      report['chapterIndexIsLightweight'] = lightweight;
    }
    _check(
      session is FlowSearchReadingSession,
      'Local sample exposes search chapters',
    );
    var largest = 0;
    var largestLength = 0;
    var total = 0;
    for (var i = 0; i < session.document.chapters.length; i++) {
      final chapter = await (session as FlowSearchReadingSession)
          .loadSearchChapter(i);
      final length = FlowTextIndex(chapter).text.length;
      total += length;
      if (length > largestLength) {
        largest = i;
        largestLength = length;
      }
    }
    final chapter = await session.loadChapter(largest);
    final index = FlowTextIndex(chapter);
    final windows = session is FlowChapterWindowReader
        ? (session as FlowChapterWindowReader).chapterWindows(largest)
        : null;
    if (_windowBoundary) {
      _check(
        windows != null && windows.ends.length > 4,
        'Large chapter has windows',
      );
    }
    report['chapterWindowCount'] = windows?.ends.length;
    final initialCanonical = _windowBoundary ? windows!.ends[1] - 200 : 0;
    report.addAll({
      'canonicalCharacters': total,
      'largestChapter': largest,
      'largestChapterCharacters': largestLength,
      'selectedUsesHtml': chapter.hasTransitionalHtml,
    });
    await session.close();
    final progress = container.read(readingProgressRepositoryProvider);
    final bookmarks = container.read(readingBookmarkRepositoryProvider);
    final expectedFile = File('${root.path}/progress-expected.json');
    final locator = TextOffsetLocator(
      chapterIndex: largest,
      chapterId: chapter.sourceKey,
      offset: 0,
      textRange: index.range(initialCanonical, initialCanonical + 5),
    );
    if (cold) {
      await bookmarks.add(
        ReadingBookmark(
          id: 'local-original',
          publicationId: _id,
          name: 'Original',
          locator: locator,
          createdAt: DateTime.utc(2026, 11, 23),
        ),
      );
      await progress.save(
        ReadingProgress(
          publicationId: _id,
          locator: locator,
          updatedAt: DateTime.utc(2026, 11, 23),
        ),
      );
    }
    final entry = (await progress.load(_id))!.locator;
    if (!cold) {
      _check(
        ReadingLocatorCodec.encode(entry).value ==
            await expectedFile.readAsString(),
        'Exact local progress survives new process',
      );
    }
    final bookmark = (await bookmarks.list(_id)).single;
    _check(
      index.validate((bookmark.locator as TextOffsetLocator).textRange!) ==
          TextRangeStatus.resolved,
      'Original bookmark remains valid',
    );
    report['persistedLocatorAtEntry'] = jsonDecode(
      ReadingLocatorCodec.encode(entry).value,
    );
    await container
        .read(textReadingOverrideRepositoryProvider)
        .save(_id, const TextReadingPreferences(mode: TextReadingMode.scroll));
    runApp(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildFbooksTheme(Brightness.light),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const FlowReaderPage(
            publicationId: _id,
            title: 'Local EPUB acceptance',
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
      'Local reader layout',
    );
    await WidgetsBinding.instance.endOfFrame;
    final renderer = _elements()
        .map((e) => e.widget)
        .whereType<FlowChapterRenderer>()
        .firstWhere((r) => !r.previewOnly);
    _check(
      renderer.chapter.index == largest &&
          renderer.chapter.hasTransitionalHtml == chapter.hasTransitionalHtml,
      'Visible expected local reading path',
    );
    _check(
      ReadingLocatorCodec.encode(renderer.initialPosition).value ==
          ReadingLocatorCodec.encode(entry).value,
      'Renderer receives exact persisted locator',
    );
    report['renderedChapterCharacters'] = FlowTextIndex(renderer.chapter)
        .text
        .length;
    _check(
      windows == null
          ? FlowTextIndex(renderer.chapter).text.length == largestLength
          : renderer.windowTextIndex?.chapterLength == largestLength &&
                renderer.windowTextIndex?.revision == index.revision &&
                FlowTextIndex(renderer.chapter).text.length < largestLength,
      'Visible body retains full chapter coordinates with bounded window content',
    );
    report['renderedWindowStart'] = renderer.windowTextIndex?.start;
    report['renderedWindowEnd'] = renderer.windowTextIndex?.end;
    report['rendererInitialLocator'] = jsonDecode(
      ReadingLocatorCodec.encode(renderer.initialPosition).value,
    );
    report['scrollableCandidates'] = _elements()
        .whereType<StatefulElement>()
        .map((element) => element.state)
        .whereType<ScrollableState>()
        .map(
          (state) => {
            'axis': state.position.axis.name,
            'maxScrollExtent': state.position.maxScrollExtent,
            'viewportDimension': state.position.viewportDimension,
            'bodyViewport':
                state.context
                    .findAncestorWidgetOfExactType<SingleChildScrollView>()
                    ?.key ==
                const Key('flow-content-scroll'),
          },
        )
        .toList();
    final scroll = _elements()
        .whereType<StatefulElement>()
        .map((e) => e.state)
        .whereType<ScrollableState>()
        .firstWhere(
          (s) =>
              s.position.axis == Axis.vertical &&
              s.context
                      .findAncestorWidgetOfExactType<SingleChildScrollView>()
                      ?.key ==
                  const Key('flow-content-scroll') &&
              s.position.maxScrollExtent > 0,
        );
    if (cold) {
      final context = scroll.context;
      _check(context.mounted, 'Local viewport mounted');
      if (!context.mounted) return;
      double? lastPixels;
      double? lastExtent;
      var restoreStableSince = DateTime.now();
      await _until(() {
        final now = DateTime.now();
        final position = scroll.position;
        if (lastPixels != position.pixels ||
            lastExtent != position.maxScrollExtent ||
            position.isScrollingNotifier.value) {
          lastPixels = position.pixels;
          lastExtent = position.maxScrollExtent;
          restoreStableSince = now;
        }
        return !position.isScrollingNotifier.value &&
            now.difference(restoreStableSince) >=
                const Duration(milliseconds: 500);
      }, 'Initial viewport restoration settles before scroll');
      if (!context.mounted) {
        throw StateError('Viewport disposed during restoration');
      }
      final before = scroll.position.pixels;
      report['scrollBaseline'] = before;
      if (_controlledScroll) {
        final target = (before + 600).clamp(
          0.0,
          scroll.position.maxScrollExtent,
        );
        await scroll.position.animateTo(
          target,
          duration: const Duration(milliseconds: 400),
          curve: Curves.linear,
        );
        await File('${root.path}/ui-ready.json').writeAsString(
          jsonEncode({'pid': pid, 'scrollPixels': scroll.position.pixels}),
        );
        if (!_releaseBenchmark) {
          await _until(
            () => File('${root.path}/ui-capture-done').existsSync(),
            'Host captured UI artifact',
          );
        } else {
          report['uiAcknowledgement'] =
              'Structured state only; no visual capture';
        }
      } else {
        final box = context.findRenderObject()! as RenderBox;
        final origin = box.localToGlobal(Offset.zero);
        await File('${root.path}/touch-request.json').writeAsString(
          jsonEncode({
            'pid': pid,
            'x': origin.dx + box.size.width / 2,
            'fromY': origin.dy + box.size.height * .8,
            'toY': origin.dy + box.size.height * .3,
            'devicePixelRatio': View.of(context).devicePixelRatio,
          }),
        );
        if (_manualScroll) {
          // 仅人工模式等待同进程回执；用户可显式取消，不延长自动化时限。
          while (true) {
            final cancel = File('${root.path}/touch-cancel');
            if (await cancel.exists() &&
                (await cancel.readAsString()).trim() == '$pid') {
              throw const FlowConversionCancelled();
            }
            final done = File('${root.path}/touch-done');
            if (await done.exists() &&
                (await done.readAsString()).trim() == '$pid') {
              break;
            }
            await Future<void>.delayed(const Duration(milliseconds: 100));
          }
        } else {
          await _until(
            () => File('${root.path}/touch-done').existsSync(),
            'Native local swipes completed',
          );
        }
      }
      await _until(
        () =>
            (_windowBoundary || scroll.position.pixels > before + 100) &&
            !scroll.position.isScrollingNotifier.value,
        'Local vertical viewport moved',
      );
      String? last;
      DateTime? stableSince;
      final deadline = DateTime.now().add(const Duration(seconds: 30));
      do {
        final current = (await progress.load(_id))!.locator;
        final value = ReadingLocatorCodec.encode(current).value;
        final now = DateTime.now();
        if (value != last || scroll.position.isScrollingNotifier.value) {
          last = value;
          stableSince = now;
        }
        if (stableSince != null &&
            now.difference(stableSince) >= const Duration(milliseconds: 500) &&
            current is TextOffsetLocator &&
            current.textRange!.start > 0) {
          await expectedFile.writeAsString(value);
          report['savedLocator'] = jsonDecode(value);
          break;
        }
        _check(
          now.isBefore(deadline),
          'Local progress reaches nonzero stable value',
        );
        await Future<void>.delayed(const Duration(milliseconds: 25));
      } while (true);
      if (_windowBoundary) {
        final saved = (await progress.load(_id))!.locator as TextOffsetLocator;
        final visible = _elements()
            .map((e) => e.widget)
            .whereType<FlowChapterRenderer>()
            .firstWhere((r) => !r.previewOnly);
        final delta =
            saved.textRange!.start -
            (entry as TextOffsetLocator).textRange!.start;
        _check(delta > 0, 'Native touch advances global canonical position');
        _check(
          visible.windowTextIndex!.start > renderer.windowTextIndex!.start,
          'Native touch crosses window boundary and retires earlier body',
        );
        _check(
          visible.chapter.text.length < chapter.text.length ~/ 4,
          'Visible body remains bounded',
        );
        report['nativeCanonicalDelta'] = delta;
        report['windowBoundaryCrossed'] = true;
        report['renderedWindowStartAfterSwipe'] =
            visible.windowTextIndex!.start;
      }
      report[_controlledScroll
              ? 'controlledScrollDelta'
              : 'nativeScrollDelta'] =
          scroll.position.pixels - before;
    } else {
      await _until(
        () => scroll.position.pixels > 0,
        'Local restored viewport is nonzero',
      );
      report['restoredScrollPixels'] = scroll.position.pixels;
      // 重开可能重算像素位置；先保留规范位置，再记录稳态实际值供下一进程精确比较。
      String? last;
      DateTime? stableSince;
      final deadline = DateTime.now().add(const Duration(seconds: 30));
      do {
        final current = (await progress.load(_id))!.locator;
        final encoded = ReadingLocatorCodec.encode(current).value;
        final now = DateTime.now();
        if (encoded != last || scroll.position.isScrollingNotifier.value) {
          last = encoded;
          stableSince = now;
        }
        if (stableSince != null &&
            now.difference(stableSince) >= const Duration(milliseconds: 500)) {
          final before = Map<String, dynamic>.from(
            jsonDecode(ReadingLocatorCodec.encode(entry).value) as Map,
          )..remove('offset');
          final after = Map<String, dynamic>.from(jsonDecode(encoded) as Map)
            ..remove('offset');
          _check(
            jsonEncode(before) == jsonEncode(after),
            'Reopen preserves exact canonical reading position',
          );
          report['savedLocator'] = jsonDecode(encoded);
          await expectedFile.writeAsString(encoded);
          break;
        }
        _check(
          now.isBefore(deadline),
          'Reopened local progress reaches steady state',
        );
        await Future<void>.delayed(const Duration(milliseconds: 25));
      } while (true);
    }
    _check(errors.isEmpty, 'No local reader framework errors');
    _check(
      sha256.convert(await source.readAsBytes()).toString() == _digest,
      'Local source unchanged',
    );
    report['frameworkErrors'] = errors;
    report['processCurrentRssBytes'] = ProcessInfo.currentRss;
    report['processMaxRssBytes'] = ProcessInfo.maxRss;
    report['passed'] = true;
    await File('${root.path}/first-complete').writeAsString('complete');
  } catch (e, s) {
    report['passed'] = false;
    report['errorType'] = e.runtimeType.toString();
    report['frameworkErrors'] = errors;
    await File('${root.path}/failure.txt').writeAsString('$e\n$s');
  }
  await File('${root.path}/report-${cold ? 'first' : 'reopen'}.json')
      .writeAsString(const JsonEncoder.withIndent('  ').convert(report));
  runApp(const SizedBox());
  WidgetsBinding.instance.scheduleFrame();
  await WidgetsBinding.instance.endOfFrame;
  container.dispose();
  await database.close();
  if (!Platform.isAndroid) exit(report['passed'] == true ? 0 : 1);
}
