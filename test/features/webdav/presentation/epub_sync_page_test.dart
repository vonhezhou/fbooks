import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/application/webdav/bookmark_sync.dart';
import 'package:fbooks/application/webdav/epub_progress_sync.dart';
import 'package:fbooks/application/webdav/highlight_sync.dart';
import 'package:fbooks/application/webdav/progress_profile.dart';
import 'package:fbooks/data/persistence/annotation_anchor_proof_codec.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_bookmark_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_progress_repository.dart';
import 'package:fbooks/data/persistence/epub_progress_store.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/webdav_bookmark_store.dart';
import 'package:fbooks/data/persistence/webdav_highlight_store.dart';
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

import '../../../support/mansou_fakes.dart';

class _File
    implements
        FlowReadingSessionFactory,
        FlowReadingSession,
        FlowAnnotationEvidenceReadingSession {
  @override
  final document = const FlowDocument(
    publicationId: 'epub',
    chapters: [
      FlowChapter(index: 0, title: 'One', text: '0123456789'),
      FlowChapter(
        index: 1,
        title: 'Two',
        text: 'abcdefgh',
        sourceKey: 'second.xhtml',
      ),
    ],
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
      final failures = <Object>[
        const HandshakeException('private server details'),
        const SocketException('private server details'),
        401,
        503,
      ];
      final remote = WebdavProgress(
        MockClient((r) async {
          requests++;
          expect(r.method, 'GET');
          if (failures.isNotEmpty) {
            final error = failures.removeAt(0);
            if (error is int) return http.Response('', error);
            throw error;
          }
          return http.Response(
            encodeProgressPoint(
              TextProgressPoint(
                digest: 'a' * 64,
                chapter: 0,
                revision: index.revision,
                start: 8,
              ),
            ),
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
      final marks = DriftReadingBookmarkRepository(db);
      final bookmarkSync = BookmarkSync(
        sync,
        WebdavBookmarkStore(db, sync.store),
        WebdavProgress(
          MockClient((request) async {
            expect(request.method, 'GET');
            expect(request.url.path, contains('fbooks-bookmarks-epub-v1-'));
            final point = TextProgressPoint(
              digest: 'a' * 64,
              chapter: 0,
              revision: index.revision,
              start: 4,
            );
            return http.Response(
              jsonEncode({
                'version': 1,
                'format': 'epub',
                'sha256': point.digest,
                'positions': [jsonDecode(encodeProgressPoint(point))],
              }),
              200,
              headers: {'etag': '"marks"'},
            );
          }),
        ),
      );
      final highlightStore = WebdavHighlightStore(db, sync.store);
      var color = 'green';
      final highlights = HighlightSync(
        sync,
        highlightStore,
        WebdavProgress(
          MockClient((r) async {
            expect(r.method, 'GET');
            expect(r.url.path, contains('fbooks-highlights-epub-v1-'));
            return http.Response(
              jsonEncode({
                'version': 1,
                'format': 'epub',
                'sha256': 'a' * 64,
                'highlights': [
                  {
                    'color': color,
                    'ranges': [
                      [0, index.revision, 7, 10],
                      [
                        1,
                        FlowTextIndex(file.document.chapters.last).revision,
                        0,
                        2,
                      ],
                    ],
                  },
                ],
              }),
              200,
              headers: {'etag': '"highlights-$color"'},
            );
          }),
        ),
        const JsonAnnotationAnchorProofCodec(),
      );
      final vault = MemoryMansouTokens();
      final profile = ProgressProfile(vault);
      Future<void> openPage() => tester.pumpWidget(
        ProviderScope(
          overrides: [
            epubProgressSyncProvider.overrideWithValue(sync),
            progressProfileProvider.overrideWithValue(profile),
            highlightSyncProvider.overrideWithValue(highlights),
            bookmarkSyncProvider.overrideWithValue(bookmarkSync),
          ],
          child: const MaterialApp(
            locale: Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: EpubSyncPage(publicationId: 'epub', format: SyncFormat.epub),
          ),
        ),
      );
      await openPage();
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

      final l = AppLocalizations.of(tester.element(find.byType(EpubSyncPage)));
      for (final message in [
        l.epubSyncSecureConnection,
        l.epubSyncNetwork,
        l.epubSyncAuth,
        l.epubSyncFailed,
      ]) {
        await tap('比较进度');
        expect(find.text(message), findsOneWidget);
        expect(find.text(l.epubSyncSave), findsNothing);
        expect(find.textContaining('private server details'), findsNothing);
        expect(find.text('采用远端进度'), findsNothing);
      }
      await tap('比较进度');
      expect(find.text(l.epubSyncFailed), findsNothing);
      expect(find.text('第 1 章 · 章内 20% · 字符偏移 2'), findsOneWidget);
      expect(find.text('第 1 章 · 章内 80% · 字符偏移 8'), findsOneWidget);
      expect(find.text('保留本机进度并上传'), findsOneWidget);
      expect(requests, 5);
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
      expect(requests, 7);
      // 本机记录损坏时不应把两端作为首次同步处理，也不应发出请求。
      final prefs = await SharedPreferences.getInstance();
      final key = prefs.getKeys().singleWhere(
        (k) => k.startsWith('epub.sync.v1.'),
      );
      final saved = prefs.getString(key)!;
      await prefs.setString(key, '{');
      await tap('比较进度');
      expect(find.text(l.epubSyncCorrupt), findsOneWidget);
      expect(find.text(l.epubSyncDone), findsNothing);
      expect(requests, 7);
      await tester.enterText(fields.at(1), 'reader');
      await tester.pumpAndSettle();
      expect(find.text(l.epubSyncRecover), findsNothing);
      await tester.enterText(fields.at(1), 'other');
      await tap('比较进度');
      await tap(l.epubSyncRecover);
      expect(prefs.getString(key), saved);
      expect(find.text(l.epubSyncRecover), findsNothing);
      expect(find.text(l.epubSyncEqual), findsOneWidget);
      expect(requests, 8);
      expect(vault.values, isEmpty);
      vault.failWrite = true;
      await tap(l.epubSyncSave);
      expect(find.text(l.epubSyncStorageError), findsOneWidget);
      expect(find.text(l.epubSyncEqual), findsOneWidget);
      vault.failWrite = false;
      await tap(l.epubSyncReplace);
      expect((await profile.load())!.login.user, 'other');
      expect((await profile.read())!.automatic, isEmpty);
      await tap(l.autoProgress);
      expect((await profile.read())!.automatic, {'epub'});
      expect(requests, 8);
      await tester.pumpWidget(const SizedBox.shrink());
      await openPage();
      await tester.pumpAndSettle();
      String value(int i) =>
          tester.widget<TextField>(fields.at(i)).controller!.text;
      expect(value(0), 'https://example.invalid/sync/');
      expect(value(2), 'password');
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue,
      );
      await tap(l.syncCompareBookmarks);
      expect(find.text(l.syncBookmarksCounts(1, 0)), findsOneWidget);
      expect(await marks.list('epub'), isEmpty);
      await tap(l.syncMergeBookmarks);
      expect(find.text(l.syncBookmarksDone), findsOneWidget);
      expect((await marks.list('epub')).single.name, l.syncBookmarkName(1, 4));
      expect(
        ((await repo.load('epub'))!.locator as TextOffsetLocator)
            .textRange!
            .start,
        8,
      );
      await tap(l.syncCompareBookmarks);
      expect(find.text(l.syncBookmarksEqual), findsOneWidget);
      expect(find.text(l.syncMergeBookmarks), findsNothing);
      await tap(l.compareHighlights);
      expect((await highlightStore.load('epub')).rows, isEmpty);
      await tap(l.mergeHighlights);
      final imported = (await highlightStore.load('epub')).rows.single;
      expect(imported.quote, '789\nab');
      expect(imported.note, isEmpty);
      expect(imported.anchorProof, isNotNull);
      color = 'pink';
      await tap(l.compareHighlights);
      expect(find.text(l.highlightConflicts(1)), findsOneWidget);
      expect(find.text(l.mergeHighlights), findsNothing);
      await tap(l.mergeRemoteColors);
      final edited = (await highlightStore.load('epub')).rows.single;
      expect(edited.id, imported.id);
      expect(edited.color.name, 'pink');
      expect(requests, 8);
      await tester.enterText(fields.at(0), 'https://elsewhere.invalid/dav/');
      expect(value(2), isEmpty);
      await tap(l.epubSyncCompare);
      expect(requests, 8);
      await tap(l.epubSyncForget);
      expect(vault.values, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
