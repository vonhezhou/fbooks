// 仅在独立 Flutter 原生宿主显式运行，不访问默认书库；详见验收文档。
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/speech/shared_preferences_speech_repository.dart';
import 'package:fbooks/data/speech/system_speech_engine.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import 'epub_probe_paths.dart';

import '../test/support/media_overlay_fixture.dart';

class _ObservedSpeech implements SpeechEngine {
  final delegate = SystemSpeechEngine();
  final results = <bool>[];
  int started = 0;
  @override
  Future<List<SpeechVoice>> initialize() => delegate.initialize();
  @override
  Future<bool> speak(String text, SpeechVoice voice, double rate) async {
    started++;
    final completed = await delegate.speak(text, voice, rate);
    results.add(completed);
    return completed;
  }

  @override
  Future<void> stop() => delegate.stop();
}

void _check(bool condition, String name) {
  if (!condition) throw StateError(name);
}

Future<void> _until(bool Function() ready, String operation) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (!ready()) {
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('Native acceptance deadline: $operation');
    }
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
}

Uint8List _audio() {
  const rate = 16000, seconds = 8;
  final bytes = Uint8List(44 + rate * seconds * 2);
  final view = ByteData.sublistView(bytes);
  void tag(int offset, String value) =>
      bytes.setAll(offset, ascii.encode(value));
  tag(0, 'RIFF');
  view.setUint32(4, bytes.length - 8, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  view.setUint32(16, 16, Endian.little);
  view.setUint16(20, 1, Endian.little);
  view.setUint16(22, 1, Endian.little);
  view.setUint32(24, rate, Endian.little);
  view.setUint32(28, rate * 2, Endian.little);
  view.setUint16(32, 2, Endian.little);
  view.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  view.setUint32(40, bytes.length - 44, Endian.little);
  for (var sample = 0; sample < rate * seconds; sample++) {
    view.setInt16(
      44 + sample * 2,
      (1200 * math.sin(2 * math.pi * 220 * sample / rate)).round(),
      Endian.little,
    );
  }
  return bytes;
}

Uint8List _fixture({bool corruptAudio = false}) {
  final bytes = mediaOverlayFixture(
    body: '<p id="one">First narrated passage.</p><p id="two">Second narrated passage.</p>',
    audio: corruptAudio ? [1, 2, 3, 4] : _audio(),
    audioName: 'book.wav',
    smil:
        '<smil xmlns="http://www.w3.org/ns/SMIL"><body><seq>'
        '<par><text src="../body.xhtml#one"/><audio src="../audio/book.wav" clipBegin="0s" clipEnd="4s"/></par>'
        '<par><text src="../body.xhtml#two"/><audio src="../audio/book.wav" clipBegin="4s" clipEnd="8s"/></par>'
        '</seq></body></smil>',
  );
  final archive = ZipDecoder().decodeBytes(bytes);
  archive.addFile(
    ArchiveFile.string(
      'OPS/book.opf',
      utf8
          .decode(archive.findFile('OPS/book.opf')!.content)
          .replaceAll('audio/mp4', 'audio/wav'),
    ),
  );
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const MaterialApp(
      home: Scaffold(
        body: Center(child: Text('EPUB native playback acceptance')),
      ),
    ),
  );
  final root = Directory(
    isolatedEpubProbePath(
      (await getApplicationSupportDirectory()).path,
      'epub-offline-playback-20261122',
    ),
  );
  await root.create(recursive: true);
  final cold = await File('${root.path}/warm-complete').exists();
  final report = <String, Object?>{
    'cold': cold,
    'platform': Platform.operatingSystem,
  };
  final events = <Map<String, Object?>>[];
  report['events'] = events;
  Future<void> note(String name, [Object? value]) async {
    events.add({'name': name, 'value': value});
    await File('${root.path}/report-${cold ? 'cold' : 'warm'}.json')
        .writeAsString(const JsonEncoder.withIndent('  ').convert(report));
    // 只记录状态与类型，不输出书籍正文或用户路径。
    debugPrint('EPUB_PLAYBACK $name');
  }

  final errors = <String>[];
  FlutterError.onError = (details) {
    errors.add(details.exceptionAsString());
  };
  final database = LocalDatabase.forTesting(
    NativeDatabase(File('${root.path}/library.sqlite')),
  );
  final observed = _ObservedSpeech();
  final container = ProviderContainer(
    overrides: [
      localDatabaseProvider.overrideWithValue(database),
      flowConversionDirectoryProvider.overrideWith(
        (ref) async => Directory('${root.path}/conversions'),
      ),
      mediaOverlayCacheRootProvider.overrideWithValue(
        () async => Directory('${root.path}/audio').uri,
      ),
      speechEngineProvider.overrideWithValue(observed),
    ],
  );
  try {
    final publications = container.read(publicationRepositoryProvider);
    for (final bad in [false, true]) {
      final file = File('${root.path}/${bad ? 'broken' : 'narrated'}.epub');
      if (!await file.exists()) {
        await file.writeAsBytes(_fixture(corruptAudio: bad));
      }
      if (await publications.findById(bad ? 'broken' : 'narrated') == null) {
        await publications.save(
          Publication(
            id: bad ? 'broken' : 'narrated',
            title: 'Acceptance',
            format: PublicationFormat.epub,
            source: const LibrarySource(
              id: 'acceptance',
              kind: LibrarySourceKind.local,
              name: 'Acceptance',
            ),
            assets: [
              PublicationAsset(
                id: bad ? 'broken-asset' : 'asset',
                publicationId: bad ? 'broken' : 'narrated',
                kind: PublicationAssetKind.localFile,
                location: file.uri,
              ),
            ],
          ),
        );
      }
    }
    final original = File('${root.path}/narrated.epub');
    final digest = sha256.convert(await original.readAsBytes()).toString();
    final book = (await publications.findById('narrated'))!;
    final session = await container
        .read(flowReadingSessionFactoryProvider)
        .open(book);
    _check(
      (session as FlowCompatibilityReadingSession).compatibilityReason == null,
      'Semantic path',
    );
    final chapter = await session.loadChapter(0);
    _check(!chapter.hasTransitionalHtml, 'No transitional HTML');
    final index = FlowTextIndex(chapter);
    final plan = await (session as FlowMediaOverlayReadingSession)
        .loadMediaOverlay();
    _check(
      plan!.cues.length == 2 &&
          plan.cues.every(
            (cue) =>
                index.validate(cue.locator.textRange!) ==
                TextRangeStatus.resolved,
          ),
      'Converted cue identity',
    );
    final locator = TextOffsetLocator(
      chapterIndex: 0,
      chapterId: chapter.sourceKey,
      offset: 0,
      textRange: index.range(0, 5),
    );
    await session.close();
    await note('semantic-session-and-cues');

    final speech = container.read(speechControllerProvider);
    final overlay = container.read(mediaOverlayControllerProvider);
    final speechEvents = speech.changes.listen((state) {
      events.add({
        'speech': state.status.name,
        'error': state.error?.runtimeType.toString(),
      });
    });
    final overlayEvents = overlay.changes.listen((state) {
      events.add({
        'overlay': state.status.name,
        'cue': state.cueIndex,
        'positionMs': state.position.inMilliseconds,
        'error': state.error?.runtimeType.toString(),
      });
    });
    final voices = await observed.initialize();
    final voice = voices
        .where((v) => v.locale == 'en-US' || v.locale == 'en_US')
        .first;
    await speech.initialize();
    if (cold) {
      _check(
        speech.state.status == SpeechPlaybackStatus.paused,
        'Paused TTS restoration',
      );
      _check(
        encodeSpeechCheckpoint(speech.state.checkpoint) ==
            await File('${root.path}/speech-expected.json').readAsString(),
        'Exact persisted TTS identity',
      );
      await overlay.initialize();
      final expected = jsonDecode(
        await File('${root.path}/overlay-expected.json').readAsString(),
      ) as Map;
      _check(
        overlay.state.status == AudioPlaybackStatus.paused &&
            overlay.state.position.inMilliseconds == expected['positionMs'] &&
            overlay.state.cueIndex == expected['cue'] &&
            overlay.state.rate == expected['rate'],
        'Exact paused overlay restoration',
      );
      await note('cold-state-restored');
    } else {
      await speech.stop();
      await speech.configure(voiceId: voice.id, rate: .5);
      await speech.add(
        SpeechQueueItem(
          publicationId: book.id,
          title: book.title,
          locator: locator,
        ),
      );
    }
    final startingCount = observed.started;
    await speech.play();
    await _until(
      () =>
          observed.started > startingCount ||
          speech.state.status == SpeechPlaybackStatus.failed,
      'TTS start',
    );
    _check(speech.state.error == null, 'TTS start without error');
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await speech.pause();
    _check(
      speech.state.status == SpeechPlaybackStatus.paused &&
          observed.results.contains(false),
      'Native TTS cancel callback',
    );
    await note('tts-paused');
    await speech.play();
    await _until(
      () =>
          speech.state.status == SpeechPlaybackStatus.completed ||
          speech.state.status == SpeechPlaybackStatus.failed,
      'TTS complete',
    );
    _check(
      speech.state.status == SpeechPlaybackStatus.completed &&
          observed.results.where((done) => done).length >= 2,
      'Native TTS completion callbacks',
    );
    await note('tts-completed', {
      'completed': observed.results.where((done) => done).length,
    });

    await overlay.start(book.id, fromStart: !cold);
    await _until(
      () =>
          overlay.state.position.inMilliseconds >= (cold ? 4500 : 400) ||
          overlay.state.status == AudioPlaybackStatus.failed,
      'Audio clock',
    );
    _check(
      overlay.state.error == null &&
          overlay.state.status == AudioPlaybackStatus.playing,
      'Real audio playing',
    );
    await overlay.pause();
    _check(overlay.state.position > Duration.zero, 'Native audio pause clock');
    await note(
      'overlay-clock-and-pause',
      overlay.state.position.inMilliseconds,
    );
    await overlay.setRate(1.25);
    await overlay.selectCue(1);
    await overlay.seek(const Duration(milliseconds: 4400));
    await overlay.play();
    await _until(
      () =>
          overlay.state.status == AudioPlaybackStatus.completed ||
          overlay.state.status == AudioPlaybackStatus.failed,
      'Overlay complete',
    );
    _check(
      overlay.state.status == AudioPlaybackStatus.completed,
      'Native clipped completion',
    );
    await note('overlay-completed');
    await overlay.start('broken', fromStart: true);
    _check(
      overlay.state.status == AudioPlaybackStatus.failed,
      'Corrupt audio rejected',
    );
    await note(
      'corrupt-audio-rejected',
      overlay.state.error.runtimeType.toString(),
    );
    await overlay.start(book.id, fromStart: true);
    _check(
      overlay.state.status == AudioPlaybackStatus.playing,
      'Audio recovery after failure',
    );
    await overlay.selectCue(1);
    await overlay.seek(const Duration(milliseconds: 4300));
    await overlay.pause();
    await File('${root.path}/overlay-expected.json').writeAsString(
      jsonEncode({
        'positionMs': overlay.state.position.inMilliseconds,
        'cue': overlay.state.cueIndex,
        'rate': overlay.state.rate,
      }),
    );
    await speech.configure(voiceId: 'acceptance-missing-voice');
    await speech.add(
      SpeechQueueItem(
        publicationId: book.id,
        title: book.title,
        locator: locator,
      ),
      play: true,
    );
    await _until(
      () => speech.state.status == SpeechPlaybackStatus.failed,
      'Missing voice',
    );
    _check(
      observed.started == startingCount + 3,
      'Missing voice did not silently use a fallback',
    );
    await note('missing-voice-rejected');
    await speech.configure(voiceId: voice.id);
    final lastStart = observed.started;
    await speech.add(
      SpeechQueueItem(
        publicationId: book.id,
        title: book.title,
        locator: locator,
      ),
      play: true,
    );
    await _until(
      () =>
          observed.started > lastStart ||
          speech.state.status == SpeechPlaybackStatus.failed,
      'TTS restart',
    );
    await speech.pause();
    _check(
      speech.state.status == SpeechPlaybackStatus.paused,
      'TTS recovery after failure',
    );
    await File('${root.path}/speech-expected.json')
        .writeAsString(encodeSpeechCheckpoint(speech.state.checkpoint));
    _check(
      sha256.convert(await original.readAsBytes()).toString() == digest,
      'Original bytes unchanged',
    );
    _check(errors.isEmpty, 'No Flutter framework errors');
    await speechEvents.cancel();
    await overlayEvents.cancel();
    await speech.close();
    await overlay.close();
    await File('${root.path}/warm-complete').writeAsString('complete');
    await note('COMPLETE', {'speechVoice': voice.id, 'sourceDigest': digest});
    container.dispose();
    await database.close();
    exit(0);
  } catch (error, stack) {
    await File('${root.path}/failure-${cold ? 'cold' : 'warm'}.txt')
        .writeAsString('$error\n$stack');
    await note('FAILED', error.runtimeType.toString());
    exit(1);
  }
}
