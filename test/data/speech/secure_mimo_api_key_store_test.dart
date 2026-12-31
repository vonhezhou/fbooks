import 'dart:async';

import 'package:fbooks/data/speech/flow_speech_engine.dart';
import 'package:fbooks/data/speech/secure_mimo_api_key_store.dart';
import 'package:fbooks/data/storage/secure_credential_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tts_flow_dart/tts_flow_dart.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SecureMimoApiKeyStore store;
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    store = SecureMimoApiKeyStore(
      storage: SecureCredentialStorage(storage: const FlutterSecureStorage()),
    );
  });

  test('拒绝空白或包含控制字符的密钥，原密钥不会被覆盖', () async {
    await store.save('  test-token  ');
    for (final invalid in ['  ', 'test-token\r\nInjected', 'two words']) {
      await expectLater(
        store.save(invalid),
        throwsA(
          isA<FormatException>().having(
            (error) => error.toString(),
            '不回显输入',
            isNot(contains(invalid)),
          ),
        ),
      );
    }
    final engine = await store.createEngine();
    addTearDown(engine.dispose);
    expect(engine.apiKey, 'test-token');
  });

  test('未配置时不建会话，停止后换钥生效，删除后旧音色不能继续提交', () async {
    final used = <String>[];
    final engine = FlowSpeechEngine(
      createEngine: () async {
        final engine = await store.createEngine();
        used.add(engine.apiKey);
        return engine;
      },
      releaseOnStop: true,
      createOutput: MemoryOutput.new,
    );
    addTearDown(engine.close);
    expect(await store.hasKey(), isFalse);
    await expectLater(engine.initialize(), throwsStateError);
    await store.save('first');
    expect(await store.hasKey(), isTrue);
    final voice = (await engine.initialize()).first;
    await engine.stop();
    await store.save('second');
    await engine.initialize();
    await engine.stop();
    await store.clear();
    expect(await store.hasKey(), isFalse);
    await expectLater(engine.speak(voice.sample, voice, .5), throwsStateError);
    expect(used, ['first', 'second']);
  });

  test('切源后迟到的密钥读取不会覆盖新会话或提交旧试听', () async {
    final gate = Completer<void>();
    final read = Completer<void>();
    final used = <String>[];
    final engine = FlowSpeechEngine(
      createEngine: () async {
        final engine = await store.createEngine();
        used.add(engine.apiKey);
        if (engine.apiKey == 'old') {
          read.complete();
          await gate.future;
        }
        return engine;
      },
      releaseOnStop: true,
      createOutput: MemoryOutput.new,
    );
    addTearDown(engine.close);
    await store.save('original');
    final voice = (await engine.initialize()).first;
    await engine.stop();
    await store.save('old');
    final preview = engine.speak(voice.sample, voice, .5);
    await read.future;
    await engine.stop();
    await store.save('new');
    await engine.initialize();
    gate.complete();
    expect(await preview, isFalse);
    await engine.initialize();
    expect(used, ['original', 'old', 'new']);
  });
}
