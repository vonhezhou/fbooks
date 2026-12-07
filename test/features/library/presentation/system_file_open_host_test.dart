import 'package:fbooks/application/library/wifi_transfer.dart';
import 'package:fbooks/application/transfers/transfer_tasks.dart';

import '../../../support/memory_wifi_transfer.dart';

import 'dart:async';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/library/local_publication_drop_importer.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/system_file_open.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/features/library/presentation/system_file_open_host.dart';
import 'package:fbooks/features/reader/presentation/reader_workspace_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/opds_fakes.dart';

class _Source implements SystemFileOpenSource {
  final pending = <SystemFileOpenRequest>[];
  final finished = <String>[];
  final completion = <String, bool>{};
  VoidCallback? retryAction;
  final events = StreamController<void>.broadcast(sync: true);
  @override
  Stream<void> get changes => events.stream;
  void add(String id, List<Uri> files, {bool persistent = false}) {
    pending.add(
      SystemFileOpenRequest(id: id, locations: files, persistent: persistent),
    );
    events.add(null);
  }

  @override
  Future<List<SystemFileOpenRequest>> takePending() async {
    final result = List.of(pending);
    pending.clear();
    return result;
  }

  @override
  Future<void> finish(String id, {bool succeeded = true}) async {
    finished.add(id);
    completion[id] = succeeded;
  }

  @override
  Future<void> retryPending() async {
    retryAction?.call();
  }
}

class _WifiSource extends _Source implements WifiTransfer {
  @override
  WifiTransferState get state => const WifiTransferState();
  @override
  Stream<WifiTransferState> get states => const Stream.empty();
  @override
  Future<List<WifiTransferAddress>> addresses() async => [];
  @override
  Future<void> start(WifiTransferAddress address) async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> close() => events.close();
}

class _Importer implements LocalPublicationDropImporter {
  Future<LocalPublicationImportResult?> Function(Uri)? action;
  @override
  Future<LocalPublicationImportResult?> import(
    List<LocalPublicationDrop> files,
  ) async {
    final uri = files.single.location;
    return action?.call(uri) ??
        LocalPublicationImportResult(
          imported: [
            Publication(
              id: uri.toString(),
              title: uri.pathSegments.last,
              format: PublicationFormat.text,
              source: const LibrarySource(
                id: 'local',
                kind: LibrarySourceKind.local,
                name: 'Local',
              ),
            ),
          ],
          duplicates: [],
          unsupported: [],
        );
  }
}

void main() {
  late _Source source;
  late _Importer importer;
  final first = Uri.file('/tmp/first.txt');
  final second = Uri.file('/tmp/second.txt');
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    source = _Source();
    importer = _Importer();
  });
  tearDown(() => source.events.close());

  Future<void> pump(WidgetTester tester, {WifiTransfer? wifi}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          if (wifi == null)
            memoryWifiTransferOverride
          else
            wifiTransferProvider.overrideWithValue(wifi),
          systemFileOpenSourceProvider.overrideWithValue(source),
          openSystemPublicationsProvider.overrideWithValue(
            OpenSystemPublications(importer, FakePublicationRepository()),
          ),
          // 本组只验证请求路由，正文会话由已有阅读器与原生验收覆盖。
          flowReadingSessionProvider.overrideWith(
            (ref, id) async => throw StateError('Reader boundary'),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const SystemFileOpenHost(
            child: Scaffold(body: Text('Library')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('queued Wi-Fi files retain the library after a single import', (
    tester,
  ) async {
    source.pending.add(
      SystemFileOpenRequest(
        id: 'wifi-file',
        locations: [first],
        persistent: true,
        openAfterImport: false,
      ),
    );
    await pump(tester);
    expect(find.byType(ReaderWorkspacePage), findsNothing);
    expect(find.text('Library'), findsOneWidget);
    expect(source.completion['wifi-file'], isTrue);
  });

  testWidgets(
    'Wi-Fi import completes behind an open dialog without navigation',
    (tester) async {
      final wifi = _WifiSource();
      await pump(tester, wifi: wifi);
      final context = tester.element(find.text('Library'));
      final container = ProviderScope.containerOf(context);
      container
          .read(transferTasksProvider)
          .add(id: 'wifi-task', title: 'first.txt', kind: TransferKind.wifi);
      unawaited(
        showDialog<void>(
          context: context,
          builder: (_) => const AlertDialog(content: Text('Unsaved draft')),
        ),
      );
      await tester.pumpAndSettle();
      wifi.pending.add(
        SystemFileOpenRequest(
          id: 'batch',
          locations: [first],
          persistent: true,
          openAfterImport: false,
          transferId: 'wifi-task',
        ),
      );
      wifi.events.add(null);
      await tester.pumpAndSettle();
      expect(wifi.completion['batch'], isTrue);
      expect(
        container.read(transferTasksProvider)['wifi-task']!.stage,
        TransferStage.completed,
      );
      expect(find.text('Unsaved draft'), findsOneWidget);
      expect(find.byType(ReaderWorkspacePage), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await wifi.close();
    },
  );

  for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
    testWidgets('Wi-Fi background behavior for $platform', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await pump(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SystemFileOpenHost)),
      );
      final wifi = container.read(wifiTransferProvider) as MemoryWifiTransfer;
      await wifi.start((await wifi.addresses()).first);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      expect(wifi.state.running, platform == TargetPlatform.macOS);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets(
    'cold single request opens reading and a subsequent multiple request returns to the library',
    (tester) async {
      source.pending.add(SystemFileOpenRequest(id: 'cold', locations: [first]));
      await pump(tester);
      expect(
        tester
            .widget<ReaderWorkspacePage>(find.byType(ReaderWorkspacePage))
            .publication
            .id,
        first.toString(),
      );
      expect(source.finished, ['cold']);
      source.add('multi', [first, second]);
      await tester.pumpAndSettle();
      expect(find.byType(ReaderWorkspacePage), findsNothing);
      expect(find.text('Library'), findsOneWidget);
      expect(
        find.text('2 added, 0 already in library, 0 unsupported.'),
        findsOneWidget,
      );
      expect(source.finished, ['cold', 'multi']);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'notifications received while importing drain serially and release each request',
    (tester) async {
      await pump(tester);
      final gate = Completer<LocalPublicationImportResult?>();
      importer.action = (_) => gate.future;
      source.add('first', [first]);
      await tester.pump();
      await tester.pump();
      expect(source.finished, isEmpty);
      source.add('second', [second]);
      importer.action = null;
      gate.complete(null);
      await tester.pumpAndSettle();
      expect(source.finished, ['first', 'second']);
      expect(
        tester
            .widget<ReaderWorkspacePage>(find.byType(ReaderWorkspacePage))
            .publication
            .id,
        second.toString(),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'failed copying releases access and the next system request can retry',
    (tester) async {
      await pump(tester);
      source.add('batch', [first, second]);
      await tester.pumpAndSettle();
      importer.action = (_) async => throw StateError('copy failed');
      source.add('failure', [first]);
      await tester.pumpAndSettle();
      expect(source.finished, ['batch', 'failure']);
      expect(find.byType(ReaderWorkspacePage), findsNothing);
      expect(find.textContaining('copy failed'), findsOneWidget);
      expect(
        find.text('2 added, 0 already in library, 0 unsupported.'),
        findsNothing,
      );
      importer.action = null;
      source.add('retry', [first]);
      await tester.pumpAndSettle();
      expect(source.finished, ['batch', 'failure', 'retry']);
      expect(find.byType(ReaderWorkspacePage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'external opening waits for the current dialog to save its draft',
    (tester) async {
      await pump(tester);
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      String? saved;
      unawaited(
        showDialog<void>(
          context: tester.element(find.text('Library')),
          builder: (context) => AlertDialog(
            content: TextField(controller: controller),
            actions: [
              TextButton(
                onPressed: () {
                  saved = controller.text;
                  Navigator.of(context).pop();
                },
                child: const Text('Save draft'),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Unsaved note');
      source.add('dialog', [first]);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(controller.text, 'Unsaved note');
      expect(saved, isNull);
      expect(source.finished, isEmpty);
      expect(find.byType(ReaderWorkspacePage), findsNothing);
      await tester.tap(find.text('Save draft'));
      await tester.pumpAndSettle();
      expect(saved, 'Unsaved note');
      expect(source.finished, ['dialog']);
      expect(find.byType(ReaderWorkspacePage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'persistent sharing failure retains its batch and retry can succeed',
    (tester) async {
      await pump(tester);
      importer.action = (_) async => throw StateError('copy failed');
      source.add('share-one', [first], persistent: true);
      await tester.pumpAndSettle();
      expect(source.completion['share-one'], false);
      expect(find.text('Retry'), findsOneWidget);
      importer.action = null;
      source.retryAction = () =>
          source.add('share-one', [first], persistent: true);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(source.completion['share-one'], true);
      expect(find.byType(ReaderWorkspacePage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'unmounting the host during import still releases native access',
    (tester) async {
      await pump(tester);
      final gate = Completer<LocalPublicationImportResult?>();
      importer.action = (_) => gate.future;
      source.add('closing', [first]);
      await tester.pump();
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      gate.complete(null);
      await tester.pumpAndSettle();
      expect(source.finished, ['closing']);
      expect(tester.takeException(), isNull);
    },
  );
}
