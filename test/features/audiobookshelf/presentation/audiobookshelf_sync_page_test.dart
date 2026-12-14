import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/audiobookshelf/audiobookshelf_progress_sync.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/features/audiobookshelf/presentation/audiobookshelf_sync_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/audio_fakes.dart';
import '../../../support/mansou_fakes.dart';
import '../../../support/source_visual_capture.dart';

class _Server implements AudiobookshelfProgressClient {
  final file = Uri.parse('https://example.org/track');
  int position = 12000, writes = 0;
  @override
  Future<AudioSyncRemote> readProgress(
    CatalogBook book,
    MansouImportCancellation cancel,
  ) async => (
    tracks: [(file: file, durationMs: 30000)],
    progress: (timeMs: position, finished: false, updated: 1, id: 'p'),
    credentialDigest: 'fixture',
  );
  @override
  Future<void> verifyTracks(
    CatalogBook book,
    List<AudioTrack> tracks,
    String credentialDigest,
    MansouImportCancellation cancel,
  ) async {}
  @override
  Future<void> uploadProgress(
    CatalogBook book,
    String credentialDigest,
    int timeMs,
    int totalMs,
    MansouImportCancellation cancel,
  ) async {
    position = timeMs;
    writes++;
  }
}

void main() {
  setUpAll(loadSourcePreviewFonts);
  for (final width in [360, 800, 1280]) {
    testWidgets('preview and cancel before explicit upload at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width.toDouble(), 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final books = MemoryMansouPublications();
      addTearDown(books.close);
      final server = _Server();
      final tracks = MemoryAudioTracks();
      addTearDown(tracks.changes.close);
      const source = LibrarySource(
        id: 'abs',
        name: 'Local',
        kind: LibrarySourceKind.audiobookshelf,
      );
      final catalog = CatalogBook(
        source: source,
        key: 'book',
        sourceKey: 'library',
        title: 'Ocean Sounds',
        format: PublicationFormat.audio,
      );
      final book = Publication(
        id: 'b',
        source: source,
        title: catalog.title,
        format: catalog.format,
        assets: [
          PublicationAsset(
            id: 'identity',
            publicationId: 'b',
            kind: PublicationAssetKind.importedSource,
            location: catalog.identity,
          ),
          PublicationAsset(
            id: 'remote',
            publicationId: 'b',
            kind: PublicationAssetKind.remoteAcquisition,
            location: server.file,
          ),
        ],
      );
      books.items.add(book);
      tracks.items['a'] = AudioTrack(
        id: 'a',
        publicationId: 'b',
        title: 'Waves.mp3',
        location: Uri.file('/tmp/waves.mp3'),
        revision: testAudioTrack('a').revision,
        duration: const Duration(seconds: 30),
        position: const Duration(seconds: 5),
        isPrimary: true,
        sourceLocation: server.file,
      );
      final sync = AudiobookshelfProgressSync(
        books: books,
        tracks: tracks,
        client: server,
        inspector: TestAudioInspector(),
        transaction: (fn) => fn(),
        playerOpen: (_) async => false,
      );
      const boundary = Key('abs-sync');
      final preview = sourcePreviewTheme(buildFbooksTheme(Brightness.light));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            audiobookshelfProgressSyncProvider.overrideWithValue(sync),
          ],
          child: RepaintBoundary(
            key: boundary,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: preview.copyWith(
                appBarTheme: preview.appBarTheme.copyWith(
                  titleTextStyle: preview.appBarTheme.titleTextStyle?.copyWith(
                    fontFamily: preview.textTheme.titleLarge?.fontFamily,
                  ),
                ),
              ),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: AudiobookshelfSyncPage(publication: book),
            ),
          ),
        ),
      );
      Future<void> tap(String text) async {
        final target = find.text(text).last;
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tap('Preview progress');
      expect(find.textContaining('0:00:12'), findsOneWidget);
      expect(find.textContaining('0:00:05'), findsOneWidget);
      await captureSourcePreview(tester, boundary, '/tmp/abs-sync-$width.png');
      await tap('Upload device position');
      await tap('Cancel');
      expect(server.writes, 0);
      await tap('Upload device position');
      await tap('Upload device position');
      expect(server.writes, 1);
      expect(server.position, 5000);
      expect(find.text('Progress synced.'), findsOneWidget);
    });
  }
}
