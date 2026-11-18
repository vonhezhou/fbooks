import 'dart:async';

import 'package:drift/native.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/library/publication_file_actions.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/features/library/presentation/publication_file_menu.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class TestExporter implements PublicationFileExporter {
  final releases = <bool>[];
  Completer<void>? gate;
  @override
  Future<Uri> resolveForReveal(
    Publication book,
    List<AudioTrack> tracks,
  ) async => Uri.file('/tmp/test-book.txt');
  @override
  Future<PreparedPublicationExport> prepare(
    Publication book,
    List<AudioTrack> tracks,
    PublicationExportKind kind,
  ) async {
    await gate?.future;
    return PreparedPublicationExport(
      location: Uri.file('/tmp/export.txt'),
      fileName: 'export.txt',
      mimeType: 'text/plain',
      release: (retain) async {
        releases.add(retain);
      },
    );
  }
}

class TestPlatform implements PublicationFilePlatform {
  PublicationShareOutcome outcome = PublicationShareOutcome.cancelled;
  var shares = 0, saves = 0;
  var fail = false, saved = false;
  @override
  bool get canShareFiles => true;
  @override
  bool get canSaveCopy => true;
  @override
  bool get canReveal => true;
  @override
  Future<void> reveal(Uri uri) async {}
  @override
  Future<bool> saveCopy(PreparedPublicationExport file) async {
    saves++;
    return saved;
  }

  @override
  Future<PublicationShareOutcome> share(
    PreparedPublicationExport file, {
    required double x,
    required double y,
    required double width,
    required double height,
  }) async {
    expect(width, greaterThan(0));
    expect(height, greaterThan(0));
    shares++;
    if (fail) throw StateError('Channel failure');
    return outcome;
  }
}

void main() {
  late LocalDatabase db;
  late TestExporter exporter;
  late TestPlatform platform;
  final book = Publication(
    id: 'book',
    source: const LibrarySource(
      id: 'local',
      kind: LibrarySourceKind.local,
      name: 'Local',
    ),
    title: 'Book',
    format: PublicationFormat.text,
    assets: [
      PublicationAsset(
        id: 'file',
        publicationId: 'book',
        kind: PublicationAssetKind.localFile,
        location: Uri.file('/tmp/test-book.txt'),
      ),
    ],
  );
  setUp(() async {
    db = LocalDatabase.forTesting(NativeDatabase.memory());
    await DriftPublicationRepository(db).save(book);
    exporter = TestExporter();
    platform = TestPlatform();
  });
  tearDown(() => db.close());
  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localDatabaseProvider.overrideWithValue(db),
          publicationFileExporterProvider.overrideWithValue(exporter),
          publicationFilePlatformProvider.overrideWithValue(platform),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            appBar: AppBar(actions: [PublicationFileMenu(publication: book)]),
            body: const SizedBox(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> choose(
    WidgetTester tester,
    String label, {
    bool pending = false,
  }) async {
    await tester.tap(find.byKey(const Key('publication-file-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    if (pending) {
      await tester.pump(const Duration(milliseconds: 400));
    } else {
      await tester.pumpAndSettle();
    }
  }

  testWidgets(
    'cancel cleans staging, selected and unknown handoffs keep it, and share errors restore menu',
    (tester) async {
      await open(tester);
      await choose(tester, 'Share book file');
      expect(exporter.releases, [false]);
      platform.outcome = PublicationShareOutcome.selected;
      await choose(tester, 'Share book information');
      expect(exporter.releases, [false, true]);
      platform.outcome = PublicationShareOutcome.unknown;
      await choose(tester, 'Share book information');
      expect(exporter.releases.last, true);
      platform.fail = true;
      await choose(tester, 'Share book file');
      expect(exporter.releases.last, true);
      expect(
        find.text(
          'Unable to complete the file action. Check that the local file is available, then retry.',
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<PopupMenuButton>(
              find.byKey(const Key('publication-file-menu')),
            )
            .enabled,
        true,
      );
    },
  );
  testWidgets(
    'export cancellation has no success message and releases its copy',
    (tester) async {
      await open(tester);
      await choose(tester, 'Export book copy');
      expect(exporter.releases, [false]);
      expect(find.text('Copy exported.'), findsNothing);
      platform.saved = true;
      await choose(tester, 'Export book information');
      expect(find.text('Copy exported.'), findsOneWidget);
      expect(exporter.releases, [false, false]);
    },
  );
  testWidgets(
    'leaving while preparation runs releases late output without opening share UI',
    (tester) async {
      exporter.gate = Completer<void>();
      await open(tester);
      await choose(tester, 'Share book information', pending: true);
      await tester.pumpWidget(const SizedBox());
      exporter.gate!.complete();
      await tester.pumpAndSettle();
      expect(platform.shares, 0);
      expect(exporter.releases, [false]);
    },
  );
}
