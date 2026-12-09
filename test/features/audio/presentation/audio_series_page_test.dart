import 'dart:io';

import 'package:flutter/services.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/audio/audio_controller.dart';
import 'package:fbooks/application/audio/audio_publication_tracks.dart';
import 'package:fbooks/application/audio/audio_series.dart';
import 'package:fbooks/domain/audio/audio_chapter.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/features/audio/presentation/audio_series_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../application/speech/speech_controller_test.dart' as speech;
import '../../../support/audio_fakes.dart';
import '../../../support/source_visual_capture.dart';

const _source = LibrarySource(
  id: 'local',
  kind: LibrarySourceKind.local,
  name: 'Local library',
);
Publication _book(String id, String number) => Publication(
  id: id,
  source: _source,
  title: 'Volume $number',
  authors: const ['Author'],
  format: PublicationFormat.audio,
  series: 'Adventure saga',
  seriesNumber: number,
  assets: [
    if (id == 'two')
      PublicationAsset(
        id: '$id-cover',
        publicationId: id,
        kind: PublicationAssetKind.coverImage,
        location: File('assets/images/default_book_cover.png').absolute.uri,
      ),
    PublicationAsset(
      id: '$id-file',
      publicationId: id,
      kind: PublicationAssetKind.managedFile,
      location: Uri.file('/tmp/$id.m4b'),
    ),
  ],
);

class _Books extends speech.SpeechTestPublications {
  _Books(this.books);
  final List<Publication> books;
  @override
  Future<Publication?> findById(String id) async =>
      books.where((b) => b.id == id).firstOrNull;
}

class _Chapters implements AudioChapterReader {
  @override
  Future<List<AudioChapter>> read(Uri file) async => const [
    AudioChapter(title: 'Opening', start: Duration.zero),
    AudioChapter(title: 'Next chapter', start: Duration(seconds: 12)),
  ];
}

void main() {
  setUpAll(() async {
    await loadSourcePreviewFonts();
    final path = Platform.environment['FBOOKS_VISUAL_FONT'];
    if (path != null) {
      await (FontLoader('serif')..addFont(
            Future.value(ByteData.sublistView(await File(path).readAsBytes())),
          ))
          .load();
    }
  });
  testWidgets(
    'general series displays electronic and audio books as independent entries',
    (tester) async {
      final books = [
        _book('audio', '2'),
        const Publication(
          id: 'ebook',
          source: _source,
          title: 'Electronic volume',
          format: PublicationFormat.epub,
          series: 'Adventure saga',
          seriesNumber: '1',
        ),
      ];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            libraryPublicationsProvider.overrideWith(
              (ref) => Stream.value(books),
            ),
            audioTracksProvider('ebook')
                .overrideWith((ref) => Stream.value([])),
            audioTracksProvider('audio')
                .overrideWith((ref) => Stream.value([])),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const AudioSeriesPage(audioOnly: false),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Series'), findsOneWidget);
      expect(find.text('2 books'), findsOneWidget);
      await tester.tap(find.text('Adventure saga'));
      await tester.pumpAndSettle();
      final ebook = find.byKey(const ValueKey(('audio-series-book', 'ebook')));
      final audio = find.byKey(const ValueKey(('audio-series-book', 'audio')));
      expect(
        tester.getTopLeft(ebook).dy,
        lessThan(tester.getTopLeft(audio).dy),
      );
      expect(find.textContaining('EPUB'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets(
      'series opens numerically ordered books, tracks and chapters at $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final books = [
          _book('ten', '10'),
          _book('two', '2'),
          _book('half', '2.5'),
        ];
        final repo = _Books(books);
        final tracks = MemoryAudioTracks();
        final inspector = TestAudioInspector();
        final controller = AudioController(
          engine: TestAudioEngine(),
          tracks: tracks,
          selection: TestAudioSelection(),
          inspector: inspector,
          publications: repo,
          media: TestAudioMedia(),
        );
        await tester.pumpWidget(
          const MaterialApp(home: SizedBox(key: Key('preload-context'))),
        );
        final preloadContext = tester.element(
          find.byKey(const Key('preload-context')),
        );
        await tester.runAsync(() async {
          await precacheImage(
            const AssetImage('assets/images/default_audiobook_cover.jpg'),
            preloadContext,
          );
          await precacheImage(
            FileImage(File('assets/images/default_book_cover.png').absolute),
            preloadContext,
          );
        });
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              libraryPublicationsProvider.overrideWith(
                (ref) => Stream.value(books),
              ),
              readingProgressProvider.overrideWith((ref, id) async => null),
              audioTrackRepositoryProvider.overrideWithValue(tracks),
              audioControllerProvider.overrideWithValue(controller),
              audioPlaybackProvider.overrideWith((ref) => controller.changes),
              audioPublicationTracksProvider.overrideWithValue(
                AudioPublicationTracks(
                  publications: repo,
                  tracks: tracks,
                  inspector: inspector,
                ),
              ),
              audioChapterReaderProvider.overrideWithValue(_Chapters()),
            ],
            child: MaterialApp(
              theme: sourcePreviewTheme(buildFbooksTheme(Brightness.light))
                  .copyWith(
                    appBarTheme: AppBarTheme(
                      titleTextStyle: const TextStyle(
                        fontFamily: 'SourcePreview',
                        fontSize: 20,
                        color: Colors.black,
                      ),
                    ),
                  ),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) => RepaintBoundary(
                key: const Key('series-preview'),
                child: child!,
              ),
              home: const AudioSeriesPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.pumpAndSettle();
        await captureSourcePreview(
          tester,
          const Key('series-preview'),
          '/tmp/fbooks-series-$width-groups.png',
        );
        await tester.tap(
          find.byKey(
            ValueKey(('audio-series', groupAudioSeries(books).single.key)),
          ),
        );
        await tester.pumpAndSettle();
        final two = find.byKey(const ValueKey(('audio-series-book', 'two')));
        final half = find.byKey(const ValueKey(('audio-series-book', 'half')));
        final ten = find.byKey(const ValueKey(('audio-series-book', 'ten')));
        expect(tester.getTopLeft(two).dy, lessThan(tester.getTopLeft(half).dy));
        expect(tester.getTopLeft(half).dy, lessThan(tester.getTopLeft(ten).dy));
        await captureSourcePreview(
          tester,
          const Key('series-preview'),
          '/tmp/fbooks-series-$width-books.png',
        );
        await tester.tap(two);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('audio-import')), findsOneWidget);
        expect(find.text('1 track'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey('audio-track-two:primary-audio')),
        );
        await tester.pumpAndSettle();
        final chapters = find.byKey(const Key('audio-chapters'));
        await tester.ensureVisible(chapters);
        await tester.tap(chapters);
        await tester.pumpAndSettle();
        expect(find.text('Opening'), findsOneWidget);
        expect(find.text('Next chapter'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        final closing = controller.close();
        await tester.runAsync(() async {});
        await tester.pump();
        await tester.runAsync(() async {});
        await tester.pump();
        await closing;
        await tester.runAsync(tracks.changes.close);
      },
    );
  }
}
