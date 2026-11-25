import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/audio/media_overlay.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/audio/presentation/playback_chrome.dart';
import 'package:fbooks/features/speech/presentation/speech_player.dart';
import 'package:fbooks/features/reader/presentation/reader_chrome.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/audio_fakes.dart';
import '../../../support/reader_settings_expectations.dart';

const _capture = String.fromEnvironment('PLAYBACK_UI_CAPTURE');
const _page = Key('reading-viewport');
const _captureKey = Key('capture');

class _Reader extends StatefulWidget {
  const _Reader({super.key, required this.scroll});
  final ScrollController scroll;
  @override
  State<_Reader> createState() => _ReaderState();
}

class _ReaderState extends State<_Reader> {
  bool controls = true;
  bool marginAvailable = false;
  bool selection = false;
  bool paired = false;

  void change(VoidCallback update) => setState(update);

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: ReaderPlaybackRegion(
          active: true,
          controlsVisible: controls,
          compactAvailable: marginAvailable,
          selectionActive: selection,
          child: Scaffold(
            body: SafeArea(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  SizedBox.expand(
                    key: _page,
                    child: SingleChildScrollView(
                      controller: widget.scroll,
                      padding: EdgeInsets.symmetric(
                        horizontal: marginAvailable ? 124 : 24,
                        vertical: 80,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'MOBY DICK',
                            style: TextStyle(fontSize: 28),
                          ),
                          for (var i = 0; i < 40; i++)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Text(
                                'Call me Ishmael. Some years ago, having little or no money in my purse, I thought I would sail about a little and see the watery part of the world. Paragraph $i.',
                                style: const TextStyle(
                                  fontSize: 18,
                                  height: 1.7,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (controls)
                    const Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: ReaderToolbar(title: 'Moby Dick'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
      if (paired)
        const Expanded(
          child: ReaderPlaybackRegion(
            active: false,
            controlsVisible: true,
            child: Scaffold(body: Center(child: Text('Companion book'))),
          ),
        ),
    ],
  );
}

Future<void> _savePreview(WidgetTester tester, String name) =>
    tester.runAsync(() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(_captureKey),
      );
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(_capture).create(recursive: true);
      await File('$_capture/$name.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });

void main() {
  setUpAll(() async {
    if (_capture.isNotEmpty) {
      final loader = FontLoader('ReviewFont')
        ..addFont(
          File('/System/Library/Fonts/Supplemental/Arial.ttf')
              .readAsBytes()
              .then((bytes) => ByteData.sublistView(bytes)),
        );
      await loader.load();
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await icons.load();
    }
  });

  for (final size in [
    const Size(390, 760),
    const Size(800, 1000),
    const Size(1280, 820),
  ]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'playback preserves viewport and scroll at $size $brightness',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final speech = StreamController<SpeechPlayback>();
          final audio = StreamController<AudioPlayback>();
          final overlay = StreamController<MediaOverlayPlayback>();
          addTearDown(speech.close);
          addTearDown(audio.close);
          addTearDown(overlay.close);
          final scroll = ScrollController();
          final readerKey = GlobalKey<_ReaderState>();
          final navigator = GlobalKey<NavigatorState>();
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                speechPlaybackProvider.overrideWith((ref) => speech.stream),
                audioPlaybackProvider.overrideWith((ref) => audio.stream),
                mediaOverlayPlaybackProvider.overrideWith(
                  (ref) => overlay.stream,
                ),
              ],
              child: RepaintBoundary(
                key: _captureKey,
                child: MaterialApp(
                  navigatorKey: navigator,
                  debugShowCheckedModeBanner: false,
                  theme: ThemeData(
                    brightness: brightness,
                    fontFamily: _capture.isEmpty ? null : 'ReviewFont',
                  ),
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  builder: (context, child) => Overlay.wrap(
                    child: SpeechPlaybackHost(
                      onOpen: () => showModalBottomSheet<void>(
                        context: navigator.currentContext!,
                        builder: (_) => const SizedBox(
                          height: 240,
                          child: Center(child: Text('Player details')),
                        ),
                      ),
                      onAudioOpen: (_, _) {},
                      onOverlayOpen: (_, _) {},
                      child: child!,
                    ),
                  ),
                  home: _Reader(key: readerKey, scroll: scroll),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          scroll.jumpTo(180);
          await tester.pump();
          final rect = tester.getRect(find.byKey(_page));
          final firstText = tester.getRect(find.textContaining('Paragraph 0.'));
          void unchanged() {
            expect(tester.getRect(find.byKey(_page)), rect);
            expect(
              tester.getRect(find.textContaining('Paragraph 0.')),
              firstText,
            );
            expect(scroll.offset, 180);
            expect(tester.takeException(), isNull);
          }

          for (final status in [
            SpeechPlaybackStatus.loading,
            SpeechPlaybackStatus.playing,
            SpeechPlaybackStatus.paused,
            SpeechPlaybackStatus.failed,
          ]) {
            speech.add(
              SpeechPlayback(
                status: status,
                checkpoint: SpeechCheckpoint(
                  queue: [
                    const SpeechQueueItem(
                      publicationId: 'book',
                      title: 'Moby Dick',
                      locator: TextOffsetLocator(chapterIndex: 0, offset: 0),
                    ),
                  ],
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(find.byKey(const Key('playback-controls')), findsNothing);
            expect(
              find.byKey(const Key('reader-playback-toggle')),
              findsOneWidget,
            );
            unchanged();
          }
          if (_capture.isNotEmpty) {
            speech.add(
              const SpeechPlayback(
                status: SpeechPlaybackStatus.playing,
                checkpoint: SpeechCheckpoint(
                  queue: [
                    SpeechQueueItem(
                      publicationId: 'book',
                      title: 'Moby Dick',
                      locator: TextOffsetLocator(chapterIndex: 0, offset: 0),
                    ),
                  ],
                ),
              ),
            );
            await tester.pumpAndSettle();
            await _savePreview(
              tester,
              '${size.width.toInt()}-${brightness.name}',
            );
          }
          await tapReaderAction(tester, 'Expand player');
          await tester.pumpAndSettle();
          expect(find.text('Player details'), findsOneWidget);
          expect(find.byKey(const Key('playback-controls')), findsNothing);
          unchanged();
          navigator.currentState!.pop();
          await tester.pumpAndSettle();
          unchanged();
          readerKey.currentState!.change(
            () => readerKey.currentState!.controls = false,
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('playback-controls')), findsNothing);
          unchanged();
          readerKey.currentState!.change(
            () => readerKey.currentState!.marginAvailable = true,
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('playback-controls')), findsOneWidget);
          if (_capture.isNotEmpty &&
              size.width == 390 &&
              brightness == Brightness.light) {
            await _savePreview(tester, '390-compact');
          }
          // 修改页边距会主动重排；随后仅验证控制层变化不会再次改变几何。
          final withMargin = tester.getRect(find.byKey(_page));
          readerKey.currentState!.change(
            () => readerKey.currentState!.selection = true,
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('playback-controls')), findsNothing);
          expect(tester.getRect(find.byKey(_page)), withMargin);
          readerKey.currentState!.change(() {
            readerKey.currentState!.selection = false;
            readerKey.currentState!.controls = true;
          });
          await tester.pumpAndSettle();
          expect(find.byTooltip('Collapse player'), findsNothing);
          expect(find.byKey(const Key('playback-controls')), findsNothing);
          readerKey.currentState!.change(
            () => readerKey.currentState!.controls = false,
          );
          await tester.pumpAndSettle();
          expect(
            PlaybackChromeStyle.of(
              tester.element(find.byKey(const Key('playback-controls'))),
            )!.compact,
            isTrue,
          );
          speech.add(const SpeechPlayback());
          audio.add(
            AudioPlayback(
              track: testAudioTrack('track'),
              bookTitle: 'Audio book',
              status: AudioPlaybackStatus.playing,
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('playback-controls')), findsOneWidget);
          audio.add(const AudioPlayback());
          overlay.add(
            const MediaOverlayPlayback(
              publicationId: 'overlay-book',
              title: 'Narration',
              status: AudioPlaybackStatus.playing,
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('playback-controls')), findsOneWidget);
          readerKey.currentState!.change(
            () => readerKey.currentState!.paired = true,
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('playback-controls')), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          await tester.pump();
          scroll.dispose();
        },
      );
    }
  }
}
