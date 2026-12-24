import 'dart:async';
import 'dart:io';

import 'package:fbooks/data/speech/system_speech_engine.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  if (Platform.isLinux) {
    test('Linux reports unavailable system speech', () async {
      await expectLater(
        SystemSpeechEngine().initialize(),
        throwsA(isA<UnsupportedError>()),
      );
    });
    return;
  }
  const channel = MethodChannel('flutter_tts');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  Future<void> event(String name, [Object? value]) async {
    final done = Completer<void>();
    messenger.handlePlatformMessage(
      'flutter_tts',
      const StandardMethodCodec().encodeMethodCall(MethodCall(name, value)),
      (_) => done.complete(),
    );
    await done.future;
  }

  setUp(() {
    calls.clear();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'getVoices') {
        return [
          {
            'name': 'Offline',
            'locale': 'en-US',
            'identifier': 'installed',
            'gender': 'Male',
            'network_required': '0',
          },
          {'name': 'Online', 'locale': 'en-US', 'network_required': '1'},
          {'name': 'Online2', 'locale': 'en-US', 'network_required': true},
        ];
      }
      if (call.method == 'stop') {
        scheduleMicrotask(() => event('speak.onCancel'));
      }
      return 1;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));
  test(
    'only offline voices are exposed and completion gates the next passage',
    () async {
      final engine = SystemSpeechEngine();
      final voices = await engine.initialize();
      expect(voices.map((v) => v.name), ['Offline']);
      expect(voices.single.gender?.name, 'male');
      var completed = false;
      final speech = engine.speak('Hello.', voices.single, .5).then((value) {
        completed = value;
        return value;
      });
      await Future<void>.delayed(Duration.zero);
      expect(completed, isFalse);
      await event('speak.onComplete');
      expect(await speech, isTrue);
      expect(calls.where((c) => c.method == 'speak'), hasLength(1));
    },
  );
  test('native cancellation fences stop before another utterance', () async {
    final engine = SystemSpeechEngine();
    final voice = (await engine.initialize()).single;
    final first = engine.speak('First.', voice, .5);
    await Future<void>.delayed(Duration.zero);
    await engine.stop();
    expect(await first, isFalse);
    final second = engine.speak('Second.', voice, .6);
    await Future<void>.delayed(Duration.zero);
    await event('speak.onComplete');
    expect(await second, isTrue);
  });
  test(
    'pause during async configuration prevents a stale speak call',
    () async {
      final engine = SystemSpeechEngine();
      final voice = (await engine.initialize()).single;
      final config = Completer<int>();
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (call.method == 'setVoice') return config.future;
        return 1;
      });
      final speech = engine.speak('Stale.', voice, .5);
      await Future<void>.delayed(Duration.zero);
      await engine.stop();
      config.complete(1);
      expect(await speech, isFalse);
      expect(calls.where((c) => c.method == 'speak'), isEmpty);
    },
  );
  test(
    'native error terminates the passage as a recoverable failure',
    () async {
      final engine = SystemSpeechEngine();
      final voice = (await engine.initialize()).single;
      final speech = engine.speak('Error.', voice, .5);
      final assertion = expectLater(speech, throwsStateError);
      await Future<void>.delayed(Duration.zero);
      await event('speak.onError', 'Unavailable voice');
      await assertion;
    },
  );
}
