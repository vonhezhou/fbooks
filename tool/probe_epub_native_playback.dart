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
import 'package:fbooks/application/speech/speech_passage.dart';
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
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kProfileMode, kReleaseMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import 'epub_native_probe_paths.dart';

import '../test/support/media_overlay_fixture.dart';

const _speechLocale = String.fromEnvironment(
  'FBOOKS_SPEECH_LOCALE',
  defaultValue: 'en-US',
);
const _lockTts = bool.fromEnvironment('FBOOKS_LOCK_TTS');
const _mediaDiagnostics = bool.fromEnvironment('FBOOKS_MEDIA_DIAGNOSTICS');
const _shortMediaTitle = bool.fromEnvironment('FBOOKS_SHORT_MEDIA_TITLE');
const _manualNavigationOnly = bool.fromEnvironment('FBOOKS_MANUAL_NAV_ONLY');
const _manualLockScreen =
    bool.fromEnvironment('FBOOKS_MANUAL_LOCK_SCREEN') || _manualNavigationOnly;
const _systemControls =
    bool.fromEnvironment('FBOOKS_SYSTEM_MEDIA') ||
    _lockTts ||
    _shortMediaTitle ||
    _manualLockScreen;
// 长、短文本必须有独立身份，不能让预检误把另一份夹具的持久 locator 当成当前数据。
const _bookId = _shortMediaTitle
    ? 'short-title-narrated'
    : _lockTts
    ? 'locked-tts-narrated'
    : (_systemControls ? 'system-narrated' : 'narrated');
const _brokenBookId = _shortMediaTitle
    ? 'short-title-broken'
    : _lockTts
    ? 'locked-tts-broken'
    : (_systemControls ? 'system-broken' : 'broken');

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
  const rate = 16000, seconds = _systemControls ? 120 : 8;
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
  final first = _speechLocale.toLowerCase().startsWith('zh')
      ? '这是第一段离线朗读验证'
      : 'First narrated passage';
  final second = _speechLocale.toLowerCase().startsWith('zh')
      ? '这是第二段离线朗读验证'
      : 'Second narrated passage';
  final body = _shortMediaTitle
      ? '<p><span id="one">$first.</span> ${List.filled(40, first).join(' ')}.</p>'
            '<p><span id="two">$second.</span> ${List.filled(40, second).join(' ')}.</p>'
      : _lockTts
      ? '<p id="one">${List.filled(20, '$first.').join(' ')}</p>'
            '<p id="two">${List.filled(20, '$second.').join(' ')}</p>'
      : _systemControls
      ? '<p id="one">${List.filled(40, first).join(' ')}.</p>'
            '<p id="two">${List.filled(40, second).join(' ')}.</p>'
      : (_speechLocale.toLowerCase().startsWith('zh')
            ? '<p id="one">这是第一段离线朗读验证。</p><p id="two">这是第二段离线朗读验证。</p>'
            : '<p id="one">First narrated passage.</p><p id="two">Second narrated passage.</p>');
  const middle = _systemControls ? 60 : 4;
  const end = _systemControls ? 120 : 8;
  final bytes = mediaOverlayFixture(
    body: body,
    audio: corruptAudio ? [1, 2, 3, 4] : _audio(),
    audioName: 'book.wav',
    smil:
        '<smil xmlns="http://www.w3.org/ns/SMIL"><body><seq>'
        '<par><text src="../body.xhtml#one"/><audio src="../audio/book.wav" clipBegin="0s" clipEnd="${middle}s"/></par>'
        '<par><text src="../body.xhtml#two"/><audio src="../audio/book.wav" clipBegin="${middle}s" clipEnd="${end}s"/></par>'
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
    await isolatedNativeEpubProbePath(
      (await getApplicationSupportDirectory()).path,
      _shortMediaTitle
          ? 'epub-short-media-title-20261123'
          : _lockTts
          ? 'epub-locked-tts-20261123'
          : _systemControls
          ? 'epub-system-media-20261123'
          : 'epub-offline-playback-20261122',
    ),
  );
  await root.create(recursive: true);
  final cold = await File('${root.path}/warm-complete').exists();
  final report = <String, Object?>{
    'cold': cold,
    'platform': Platform.operatingSystem,
    'buildMode': kProfileMode
        ? 'profile'
        : (kReleaseMode ? 'release' : 'debug'),
    'pid': pid,
    'systemControls': _systemControls,
    'lockedTts': _lockTts,
    'shortMediaTitle': _shortMediaTitle,
    'manualLockScreen': _manualLockScreen,
    'manualNavigationOnly': _manualNavigationOnly,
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
      final publicationId = bad ? _brokenBookId : _bookId;
      final file = File('${root.path}/${bad ? 'broken' : 'narrated'}.epub');
      if (!await file.exists()) {
        await file.writeAsBytes(_fixture(corruptAudio: bad));
      }
      final existing = await publications.findById(publicationId);
      // iOS 更新安装可能更换容器 UUID；只修正本探针已知原件的地址，保留阅读和播放记录。
      if (existing == null || existing.assets.single.location != file.uri) {
        await publications.save(
          Publication(
            id: publicationId,
            title: _systemControls ? 'EPUB system controls' : 'Acceptance',
            format: PublicationFormat.epub,
            addedAt: existing?.addedAt,
            lastReadAt: existing?.lastReadAt,
            source: const LibrarySource(
              id: 'acceptance',
              kind: LibrarySourceKind.local,
              name: 'Acceptance',
            ),
            assets: [
              PublicationAsset(
                id: '$publicationId-asset',
                publicationId: publicationId,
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
    final book = (await publications.findById(_bookId))!;
    final session = await container
        .read(flowReadingSessionFactoryProvider)
        .open(book);
    report['compatibilityReason'] =
        (session as FlowCompatibilityReadingSession).compatibilityReason?.name;
    _check(report['compatibilityReason'] == null, 'Semantic path');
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
        if (state.error case PlatformException(:final code))
          'platformCode': code,
      });
    });
    final overlayEvents = overlay.changes.listen((state) {
      events.add({
        'overlay': state.status.name,
        'cue': state.cueIndex,
        'positionMs': state.position.inMilliseconds,
        'error': state.error?.runtimeType.toString(),
        if (state.error case PlatformException(:final code))
          'platformCode': code,
      });
    });
    final voices = await observed.initialize();
    await note(
      'offline-voice-locales',
      voices.map((v) => v.locale).toSet().toList()..sort(),
    );
    final voice = voices
        .where(
          (v) =>
              v.locale.replaceAll('_', '-').toLowerCase() ==
              _speechLocale.replaceAll('_', '-').toLowerCase(),
        )
        .firstOrNull;
    if (voice == null) {
      throw StateError('No installed offline voice for $_speechLocale');
    }
    await speech.initialize();
    if (_systemControls) {
      Future<void> nativeDiagnostics(String phase) async {
        if (!_mediaDiagnostics || !Platform.isIOS) return;
        final value = await const MethodChannel('fbooks.acceptance/identity')
            .invokeMapMethod<String, Object?>('mediaDiagnostics');
        await note('native-media-$phase', value);
      }

      int speechOffset() => speech.state.current?.locator.textRange?.start ?? 0;
      Map<String, Object?> snapshot() => {
        'speech': speech.state.status.name,
        'speechOffset': speechOffset(),
        'speechStarted': observed.started,
        'speechCompleted': observed.results.where((result) => result).length,
        'overlay': overlay.state.status.name,
        'cue': overlay.state.cueIndex,
        'positionMs': overlay.state.position.inMilliseconds,
        'lifecycle': WidgetsBinding.instance.lifecycleState?.name,
      };
      Future<void> phase(String name, bool Function() ready) async {
        final acknowledgement = File('${root.path}/action-$name');
        if (await acknowledgement.exists()) await acknowledgement.delete();
        await note('awaiting-$name', snapshot());
        await File('${root.path}/control-request.json').writeAsString(
          jsonEncode({'phase': name, 'pid': pid, ...snapshot()}),
          flush: true,
        );
        Map<String, Object?>? observedResult;
        void observe() {
          if (observedResult == null && ready()) observedResult = snapshot();
        }

        // 主机复制回执可能慢于自然朗读；保留事件发生时的结果，不能只看回执后的段落。
        final speechResult = speech.changes.listen((_) => observe());
        final overlayResult = overlay.changes.listen((_) => observe());
        try {
          if (_manualLockScreen && name.startsWith('locked-')) {
            // 人工点击由真实状态确认，不让主机复制回执的耗时决定按钮结果。
            // 自动协议仍保留原截止时间；人工协议通过专属取消文件结束等待。
            while (observedResult == null) {
              observe();
              _check(
                !File('${root.path}/cancel-manual').existsSync(),
                'Manual lock-screen validation cancelled',
              );
              _check(
                overlay.state.status != AudioPlaybackStatus.failed,
                'Manual lock-screen playback remains available',
              );
              await Future<void>.delayed(const Duration(milliseconds: 100));
            }
          } else {
            await _until(() {
              observe();
              return acknowledgement.existsSync();
            }, 'System action $name');
            await _until(() {
              observe();
              return observedResult != null;
            }, 'System result $name');
          }
          await note('system-$name', observedResult);
        } finally {
          await speechResult.cancel();
          await overlayResult.cancel();
        }
      }

      await speech.stop();
      await speech.configure(voiceId: voice.id, rate: _lockTts ? .5 : .25);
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
            speech.state.status == SpeechPlaybackStatus.playing &&
            observed.started > 0,
        'TTS controls start',
      );
      // 控制中心验收从已调用后端的朗读开始；沿用基础探针的原生启动观察窗口。
      await Future<void>.delayed(const Duration(milliseconds: 300));
      _check(
        speech.state.status == SpeechPlaybackStatus.playing,
        'TTS remains playing before system controls',
      );
      Future<void> speechControls(String prefix) async {
        await phase(
          '$prefix-pause',
          () => speech.state.status == SpeechPlaybackStatus.paused,
        );
        final pausedOffset = speechOffset();
        await phase(
          '$prefix-play',
          () =>
              speech.state.status == SpeechPlaybackStatus.playing &&
              speechOffset() == pausedOffset,
        );
        // 系统界面操作可能耗时数秒；在静止的位置上验证切段，避免把自然推进当成按钮结果。
        await speech.pause();
        final passages = speechPassages(chapter);
        int adjacentOffset(int direction) {
          final current = passages.indexWhere(
            (passage) => passage.locator.textRange!.end > speechOffset(),
          );
          _check(current >= 0, 'Current speech passage exists');
          final target = current + direction;
          _check(
            target >= 0 && target < passages.length,
            'Adjacent passage exists',
          );
          return passages[target].locator.textRange!.start;
        }

        final nextOffset = adjacentOffset(1);
        await phase(
          '$prefix-next',
          () => speechOffset() == nextOffset && speech.state.running,
        );
        await speech.pause();
        final previousOffset = adjacentOffset(-1);
        await phase(
          '$prefix-previous',
          () => speechOffset() == previousOffset && speech.state.running,
        );
      }

      if (_lockTts) {
        await phase(
          'tts-lock',
          () =>
              WidgetsBinding.instance.lifecycleState ==
              AppLifecycleState.paused,
        );
        final completions = observed.results.where((result) => result).length;
        final lockedOffset = speechOffset();
        await _until(
          () =>
              observed.results.where((result) => result).length > completions &&
              speech.state.status == SpeechPlaybackStatus.playing &&
              speechOffset() > lockedOffset,
          'Locked TTS completes and advances',
        );
        await note('locked-tts-completed-and-advanced', snapshot());
        await speechControls('locked-tts');
        await speech.pause();
      } else {
        await speechControls('tts');
        await speech.pause();
        await overlay.start(book.id, fromStart: true);
        await _until(
          () => overlay.state.position.inMilliseconds > 300,
          'Overlay controls start',
        );
        await phase(
          'overlay-pause',
          () => overlay.state.status == AudioPlaybackStatus.paused,
        );
        await phase(
          'overlay-play',
          () => overlay.state.status == AudioPlaybackStatus.playing,
        );
        await phase('overlay-next', () => overlay.state.cueIndex == 1);
        await phase('overlay-previous', () => overlay.state.cueIndex == 0);
        await nativeDiagnostics('before-lock');
        await phase(
          'overlay-lock',
          () =>
              WidgetsBinding.instance.lifecycleState ==
              AppLifecycleState.paused,
        );
        final lockedPosition = overlay.state.position;
        await _until(
          () =>
              overlay.state.status == AudioPlaybackStatus.playing &&
              overlay.state.position - lockedPosition >
                  const Duration(milliseconds: 500),
          'Locked overlay clock',
        );
        await note('locked-overlay-clock', snapshot());
        await nativeDiagnostics('locked');
        if (!_manualNavigationOnly) {
          await phase(
            'locked-pause',
            () => overlay.state.status == AudioPlaybackStatus.paused,
          );
          final pausedPosition = overlay.state.position;
          await Future<void>.delayed(const Duration(milliseconds: 400));
          _check(
            overlay.state.position == pausedPosition,
            'Locked pause clock remains stable',
          );
          await phase(
            'locked-play',
            () => overlay.state.status == AudioPlaybackStatus.playing,
          );
        }
        if (_manualLockScreen) {
          // 人工确认不受音频自然进段干扰；导航单独验证暂停状态下的真实按钮。
          await overlay.pause();
          _check(
            overlay.state.cueIndex == 0,
            'Manual navigation starts at cue zero',
          );
          await note('manual-navigation-paused', snapshot());
        }
        await phase(
          'locked-next',
          () =>
              overlay.state.cueIndex == 1 &&
              (!_manualLockScreen ||
                  overlay.state.status == AudioPlaybackStatus.paused),
        );
        await phase(
          'locked-previous',
          () =>
              overlay.state.cueIndex == 0 &&
              (!_manualLockScreen ||
                  overlay.state.status == AudioPlaybackStatus.paused),
        );
        await overlay.pause();
      }
      _check(
        !speech.state.running && errors.isEmpty,
        'Single engine and no framework errors',
      );
      await speechEvents.cancel();
      await overlayEvents.cancel();
      await speech.close();
      await overlay.close();
      report['passed'] = true;
      await note('COMPLETE', snapshot());
      container.dispose();
      await database.close();
      exit(0);
    }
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
    await overlay.start(_brokenBookId, fromStart: true);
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
    report['passed'] = true;
    await note('COMPLETE', {'speechVoice': voice.id, 'sourceDigest': digest});
    container.dispose();
    await database.close();
    exit(0);
  } catch (error, stack) {
    report['passed'] = false;
    await File('${root.path}/failure-${cold ? 'cold' : 'warm'}.txt')
        .writeAsString('$error\n$stack');
    await note('FAILED', error.runtimeType.toString());
    exit(1);
  }
}
