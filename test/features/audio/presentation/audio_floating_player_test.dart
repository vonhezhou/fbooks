import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/audio/audio_controller.dart';
import 'package:fbooks/domain/audio/media_overlay.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';
import 'package:fbooks/features/library/presentation/publication_cover.dart';
import 'package:fbooks/features/speech/presentation/speech_player.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../application/speech/speech_controller_test.dart' as speech;
import '../../../support/audio_fakes.dart';
import '../../../support/source_visual_capture.dart';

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
  for (final width in [390.0, 800.0, 1280.0]) {
    testWidgets(
      'floating audio expands, moves and closes with saved progress at $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final tracks = MemoryAudioTracks()
          ..items['first'] = testAudioTrack('first');
        final engine = TestAudioEngine();
        final selection = TestAudioSelection();
        final controller = AudioController(
          engine: engine,
          tracks: tracks,
          selection: selection,
          inspector: TestAudioInspector(),
          publications: speech.SpeechTestPublications(),
          media: TestAudioMedia(),
        );
        var opened = 0;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              audioControllerProvider.overrideWithValue(controller),
              audioPlaybackProvider.overrideWith((ref) => controller.changes),
              speechPlaybackProvider.overrideWith(
                (ref) => Stream.value(const SpeechPlayback()),
              ),
              mediaOverlayPlaybackProvider.overrideWith(
                (ref) => Stream.value(const MediaOverlayPlayback()),
              ),
            ],
            child: MaterialApp(
              theme: sourcePreviewTheme(buildFbooksTheme(Brightness.light)),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: RepaintBoundary(
                key: const Key('audio-preview'),
                child: SpeechPlaybackHost(
                  onOpen: () {},
                  onAudioOpen: (_, _) => opened++,
                  child: Scaffold(
                    body: Center(
                      child: SizedBox(
                        width: 180,
                        height: 240,
                        child: PublicationCover(
                          publication: Publication(
                            id: 'audio',
                            title: 'Moby Dick',
                            authors: const ['Herman Melville'],
                            format: PublicationFormat.audio,
                            source: const LibrarySource(
                              id: 'local',
                              kind: LibrarySourceKind.local,
                              name: 'Local',
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(
          () => precacheImage(
            const AssetImage('assets/images/default_audiobook_cover.jpg'),
            tester.element(find.byType(PublicationCover)),
          ),
        );
        await controller.select('first');
        await tester.pumpAndSettle();
        final controls = find.byKey(const Key('playback-controls'));
        await captureSourcePreview(
          tester,
          const Key('audio-preview'),
          '/tmp/fbooks-audio-$width-expanded.png',
        );
        final before = tester.getRect(controls);
        await tester.drag(controls, const Offset(0, -160));
        await tester.pumpAndSettle();
        expect(tester.getRect(controls).top, lessThan(before.top - 100));
        await tester.tap(find.byTooltip('Collapse player'));
        await tester.pumpAndSettle();
        expect(tester.getSize(controls).width, lessThanOrEqualTo(104));
        expect(find.byTooltip('End playback'), findsNothing);
        expect(find.byIcon(Icons.keyboard_arrow_up_rounded), findsOneWidget);
        expect(controller.state.running, isTrue);
        await tester.tap(find.byTooltip('Pause'));
        await tester.pumpAndSettle();
        expect(controller.state.running, isFalse);
        await tester.tap(find.byTooltip('Play'));
        await tester.pumpAndSettle();
        expect(controller.state.running, isTrue);
        await tester.tap(find.byTooltip('Pause'));
        await tester.pumpAndSettle();
        expect(controller.state.running, isFalse);
        await captureSourcePreview(
          tester,
          const Key('audio-preview'),
          '/tmp/fbooks-audio-$width-compact.png',
        );
        await tester.tap(find.byTooltip('Expand player'));
        await tester.pumpAndSettle();
        expect(opened, 0);
        expect(find.byTooltip('Collapse player'), findsOneWidget);
        // 极端拖动与窗口收窄后所有关闭入口仍在屏幕内。
        await tester.drag(controls, const Offset(3000, -3000));
        await tester.pumpAndSettle();
        tester.view.physicalSize = const Size(320, 600);
        await tester.pumpAndSettle();
        expect(tester.getRect(controls).left, greaterThanOrEqualTo(0));
        expect(tester.getRect(controls).right, lessThanOrEqualTo(320));
        engine.at(const Duration(seconds: 8));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Collapse player'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('End playback'), findsNothing);
        await tester.tap(find.byTooltip('Expand player'));
        await tester.pumpAndSettle();
        expect(opened, 0);
        await tester.tap(find.byTooltip('End playback'));
        await tester.pumpAndSettle();
        expect(
          controller.state.track,
          isNull,
          reason:
              'stop controller state: ${controller.state.status}, ${controller.state.error}, selection: ${selection.value}',
        );
        expect(controls, findsNothing);
        expect(selection.value, isNull);
        expect(tracks.items['first']!.position, const Duration(seconds: 8));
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
