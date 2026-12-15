import 'package:drift/native.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/application/webdav/epub_progress_sync.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:fbooks/data/persistence/epub_progress_store.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/webdav/webdav_progress.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/features/webdav/presentation/epub_sync_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _File
    implements
        FlowReadingSessionFactory,
        FlowReadingSession,
        FlowAnnotationEvidenceReadingSession {
  @override
  final document = const FlowDocument(
    publicationId: 'epub',
    chapters: [FlowChapter(index: 0, title: 'One', text: '0123456789')],
  );
  @override
  final annotationSourceIdentity = AnnotationSourceIdentity(
    scope: 'original-file',
    sha256: 'a' * 64,
  );
  @override
  Future<FlowReadingSession> open(Publication publication) async => this;
  @override
  Future<FlowChapter> loadChapter(int index) async => document.chapters[index];
  @override
  Future<void> close() async {}
}

void main() {
  for (final size in [
    const Size(390, 844),
    const Size(800, 1000),
    const Size(1280, 800),
  ]) {
    testWidgets('preview, invalidate on edits and resolve conflict at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      final db = LocalDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final file = _File();
      final index = FlowTextIndex(file.document.chapters.first);
      await DriftPublicationRepository(db).save(
        Publication(
          id: 'epub',
          title: 'Book',
          format: PublicationFormat.epub,
          source: const LibrarySource(
            id: 'local',
            kind: LibrarySourceKind.local,
            name: 'Local',
          ),
          assets: [
            PublicationAsset(
              id: 'asset',
              publicationId: 'epub',
              kind: PublicationAssetKind.localFile,
              location: Uri.file('/book.epub'),
            ),
          ],
        ),
      );
      final repo = DriftReadingProgressRepository(db);
      await repo.save(
        ReadingProgress(
          publicationId: 'epub',
          locator: TextOffsetLocator(
            chapterIndex: 0,
            offset: 0,
            textRange: index.range(2, 2),
          ),
          updatedAt: DateTime.now(),
        ),
      );
      var requests = 0;
      final remote = WebdavProgress(
        MockClient((r) async {
          requests++;
          expect(r.method, 'GET');
          return http.Response(
            encodeProgressPoint((
              digest: 'a' * 64,
              chapter: 0,
              revision: index.revision,
              start: 8,
            )),
            200,
            headers: {'etag': '"v1"'},
          );
        }),
      );
      final sync = EpubProgressSync(
        EpubProgressStore(db, (_) => false),
        remote,
        file,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [epubProgressSyncProvider.overrideWithValue(sync)],
          child: const MaterialApp(
            locale: Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: EpubSyncPage(publicationId: 'epub'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'https://example.invalid/sync');
      await tester.enterText(fields.at(1), 'reader');
      await tester.enterText(fields.at(2), 'password');
      expect(requests, 0);
      Future<void> tap(String label) async {
        final button = find.text(label);
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      await tap('比较进度');
      expect(find.text('第 1 章 · 章内 20% · 字符偏移 2'), findsOneWidget);
      expect(find.text('第 1 章 · 章内 80% · 字符偏移 8'), findsOneWidget);
      expect(find.text('保留本机进度并上传'), findsOneWidget);
      expect(requests, 1);
      await tester.enterText(fields.at(1), 'other');
      await tester.pumpAndSettle();
      expect(find.text('采用远端进度'), findsNothing);
      await tap('比较进度');
      await tap('采用远端进度');
      expect(find.text('进度已同步'), findsOneWidget);
      expect(
        ((await repo.load('epub'))!.locator as TextOffsetLocator)
            .textRange!
            .start,
        8,
      );
      expect(requests, 3);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
