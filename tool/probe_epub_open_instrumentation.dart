// 只验量具与正式封面路由；合成内存正文不具备硬件基线资格。
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/reader/flow_chapter_windows.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/library/presentation/publication_browser_controls.dart';
import 'package:fbooks/features/library/presentation/publication_list.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import 'epub_native_probe_paths.dart';
import 'epub_open_probe_host.dart';
import 'epub_open_performance_recorder.dart';

const _prewarm = bool.fromEnvironment('FBOOKS_OPEN_PREWARM');
const _book = Publication(
  id: 'open-instrument',
  source: LibrarySource(
    id: 'local',
    kind: LibrarySourceKind.local,
    name: 'Probe',
  ),
  title: 'Open instrumentation',
  format: PublicationFormat.epub,
);

FlowChapter _chapter(int chapter) {
  final blocks = [
    for (var line = 0; line < 12; line++)
      FlowBlock.text([
        FlowInline(
          text:
              'Chapter $chapter paragraph $line. Reading keeps the exact source position.',
        ),
      ]),
  ];
  return FlowChapter(
    index: chapter,
    sourceKey: 'source:$chapter',
    title: 'Chapter $chapter',
    text: flowBlocksText(blocks),
    blocks: blocks,
  );
}

class _Session implements FlowReadingSession, FlowChapterWindowReader {
  final chapters = [for (var i = 0; i < 2; i++) _chapter(i)];
  late final windows = [
    for (final chapter in chapters)
      partitionFlowChapter(chapter, targetCharacters: 200),
  ];
  @override
  FlowDocument get document =>
      FlowDocument(publicationId: _book.id, chapters: chapters);
  @override
  FlowChapterWindowIndex chapterWindows(int chapter) =>
      windows[chapter].first.index;
  @override
  Future<FlowChapterWindow> loadWindow(int chapter, int window) async =>
      windows[chapter][window];
  @override
  Future<FlowChapter> loadChapter(int chapter) async => chapters[chapter];
  @override
  Future<void> close() async {}
}

class _Factory implements FlowReadingSessionFactory {
  int opens = 0;
  bool available = false;
  @override
  Future<FlowReadingSession> open(Publication publication) async {
    opens++;
    final session = _Session();
    available = true;
    return session;
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await awaitEpubProbeViewport();
  final path = await isolatedNativeEpubProbePath(
    (await getApplicationSupportDirectory()).path,
    'epub-open-instrument-20261125',
  );
  final directory = await Directory(path).create(recursive: true);
  void write(String name, Map<String, Object?> value) {
    final file = File('${directory.path}/$name.tmp');
    file.writeAsStringSync(
      jsonEncode({
        'pid': pid,
        'instrumentationOnly': true,
        'eligibleForHardwareBaseline': false,
        'prewarmControl': _prewarm,
        ...value,
      }),
    );
    file.renameSync('${directory.path}/$name');
  }

  final database = LocalDatabase.forTesting(
    NativeDatabase(File('$path/library.sqlite')),
  );
  await DriftPublicationRepository(database).save(_book);
  // 独立合成元数据，不调用工厂或任何正文读取接口取得预期位置。
  final expected = FlowTextIndex(_chapter(1)).range(20, 20);
  final locator = TextOffsetLocator(
    chapterIndex: 1,
    offset: 0,
    textRange: expected,
  );
  await DriftReadingProgressRepository(database).save(
    ReadingProgress(
      publicationId: _book.id,
      locator: locator,
      updatedAt: DateTime.now(),
    ),
  );
  final factory = _Factory();
  final errors = <String>[];
  FlutterError.onError = (details) => errors.add(details.exceptionAsString());
  final recorder = EpubOpenPerformanceRecorder(
    publicationId: _book.id,
    expectedSource: expected,
    readerWorkStarts: () => factory.opens,
    root: () => WidgetsBinding.instance.rootElement,
    hasReadingSession: () => factory.available,
  );
  await runEpubOpenProbe(
    recorder: recorder,
    locator: locator,
    write: write,
    errors: errors,
    beforeArm: _prewarm
        ? () async => (await factory.open(_book)).close()
        : null,
    app: ProviderScope(
      overrides: [
        localDatabaseProvider.overrideWithValue(database),
        flowReadingSessionFactoryProvider.overrideWithValue(factory),
        readerFontsProvider.overrideWith((ref) async => []),
        textReadingPreferencesProvider.overrideWith(
          (ref) async =>
              const TextReadingPreferences(mode: TextReadingMode.paged),
        ),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              PublicationSliver(
                publications: [_book],
                viewMode: PublicationViewMode.cards,
                selectionMode: false,
                selectedPublicationIds: const {},
                onSelectionChanged: (_) {},
                onSelectionStarted: (_) {},
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
