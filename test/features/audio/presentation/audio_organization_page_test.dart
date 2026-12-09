import 'package:drift/native.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/audio/audio_controller.dart';
import 'package:fbooks/application/audio/audio_publication_tracks.dart';
import 'package:fbooks/data/audio/drift_audio_track_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/features/audio/presentation/audio_organization_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/audio_fakes.dart';
import '../../../support/source_visual_capture.dart';

void main() {
  setUpAll(loadSourcePreviewFonts);
  for (final size in [
    const Size(390, 844),
    const Size(800, 1000),
    const Size(1280, 820),
  ]) {
    testWidgets(
      'organizer reorders and moves a selected track through SQLite at $size',
      (tester) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final db = LocalDatabase.forTesting(NativeDatabase.memory());
        final books = DriftPublicationRepository(db);
        final tracks = DriftAudioTrackRepository(db);
        const source = LibrarySource(
          id: 'local',
          kind: LibrarySourceKind.local,
          name: 'Local',
        );
        for (final id in ['source', 'target']) {
          await books.save(
            Publication(
              id: id,
              source: source,
              title: id == 'source' ? 'Many tracks' : 'Destination',
              format: PublicationFormat.audio,
              assets: [
                PublicationAsset(
                  id: '$id-main',
                  publicationId: id,
                  kind: PublicationAssetKind.managedFile,
                  location: Uri.file('/tmp/$id.mp3'),
                ),
              ],
            ),
          );
          await tracks.attachPrimary(
            AudioTrack(
              id: '$id:primary-audio',
              publicationId: id,
              assetId: '$id-main',
              isPrimary: true,
              title: '$id opening',
              location: Uri.file('/tmp/$id.mp3'),
              revision: (id == 'source' ? 'a' : 'b') * 64,
              duration: const Duration(seconds: 30),
              order: 0,
            ),
          );
        }
        await tracks.add([
          for (var i = 1; i < 40; i++)
            AudioTrack(
              id: 'part-$i',
              publicationId: 'source',
              title: 'Part $i',
              location: Uri.file('/tmp/part-$i.mp3'),
              revision: i.toRadixString(16).padLeft(64, '0'),
              duration: const Duration(seconds: 30),
              order: i,
            ),
        ]);
        final controller = AudioController(
          engine: TestAudioEngine(),
          tracks: tracks,
          selection: TestAudioSelection(),
          inspector: TestAudioInspector(),
          publications: books,
          media: TestAudioMedia(),
        );
        final container = ProviderContainer(
          overrides: [
            localDatabaseProvider.overrideWithValue(db),
            audioControllerProvider.overrideWithValue(controller),
            audioPublicationTracksProvider.overrideWithValue(
              AudioPublicationTracks(
                publications: books,
                tracks: tracks,
                inspector: TestAudioInspector(),
              ),
            ),
          ],
        );
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: sourcePreviewTheme(ThemeData()),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) => RepaintBoundary(
                key: const Key('organizer-preview'),
                child: child!,
              ),
              home: const AudioOrganizationPage(
                publicationId: 'source',
                title: 'Many tracks',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Move down').first);
        await tester.pumpAndSettle();
        expect((await tracks.list('source')).first.id, 'part-1');
        await tester.tap(find.byType(Checkbox).first);
        await tester.pumpAndSettle();
        await captureSourcePreview(
          tester,
          const Key('organizer-preview'),
          '/tmp/fbooks-organizer-${size.width}.png',
        );
        await tester.tap(
          find.widgetWithText(FilledButton, 'Move to another audiobook'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Destination'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Move 1 tracks'), findsOneWidget);
        await tester.tap(
          find.widgetWithText(FilledButton, 'Move to another audiobook').last,
        );
        await tester.pumpAndSettle();
        expect((await tracks.find('part-1'))!.publicationId, 'target');
        expect(await tracks.list('source'), hasLength(39));
        expect(await tracks.list('target'), hasLength(2));
        if (size.width == 390) {
          await controller.preparePublication('source');
          await tester.pumpAndSettle();
          final before = (await tracks.list('source'))
              .map((t) => t.id)
              .toList();
          await db.customStatement(
            "CREATE TRIGGER reject_progress BEFORE UPDATE OF position_ms ON stored_audio_tracks BEGIN SELECT RAISE(ABORT, 'storage unavailable'); END",
          );
          await tester.tap(find.byTooltip('Move down').first);
          await tester.pumpAndSettle();
          expect(
            find.text(
              'Could not finish organizing. Check the books and files before trying again.',
            ),
            findsOneWidget,
          );
          expect((await tracks.list('source')).map((t) => t.id), before);
          await db.customStatement('DROP TRIGGER reject_progress');
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        container.dispose();
        // Drift 在最后一个流订阅取消后使用 Timer.run 回收查询缓存。
        // 先处理取消产生的事件，再等待数据库关闭，不能在假时钟上直接等待。
        await tester.pumpAndSettle();
        final controllerClosing = controller.close();
        await tester.runAsync(() async {});
        await tester.pumpAndSettle();
        await tester.runAsync(() async {});
        await tester.pumpAndSettle();
        await controllerClosing;
        final closing = db.close();
        await tester.pumpAndSettle();
        await closing;
      },
    );
  }
}
