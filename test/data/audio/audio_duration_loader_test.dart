import 'dart:async';

import 'package:fbooks/data/audio/audio_duration_loader.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'unknown load duration waits for real discovery without reloading',
    () async {
      final durations = StreamController<Duration?>.broadcast();
      addTearDown(durations.close);
      final loaded = Completer<void>();
      var loads = 0;
      final result = loadAudioDuration(
        load: () async {
          loads++;
          loaded.complete();
          return null;
        },
        durationStream: durations.stream,
      );
      const expected = Duration(milliseconds: 12014);
      final assertion = expectLater(result, completion(expected));
      await loaded.future;
      await Future<void>.delayed(Duration.zero);
      durations.add(expected);
      await assertion;
      expect(loads, 1);
      expect(durations.hasListener, isFalse);
    },
  );

  test(
    'replayed discovery after loading is used without previous source data',
    () async {
      var loaded = false;
      var currentDuration = const Duration(seconds: 99);
      final durations = Stream<Duration?>.multi((events) {
        expect(loaded, isTrue);
        events.add(currentDuration);
        events.close();
      });
      final result = await loadAudioDuration(
        load: () async {
          currentDuration = const Duration(milliseconds: 12014);
          loaded = true;
          return null;
        },
        durationStream: durations,
      );
      expect(result, const Duration(milliseconds: 12014));
    },
  );

  test('known load duration needs no discovery subscription', () async {
    var listened = false;
    final result = await loadAudioDuration(
      load: () async => const Duration(seconds: 12),
      durationStream: Stream<Duration?>.multi((_) => listened = true),
    );
    expect(result, const Duration(seconds: 12));
    expect(listened, isFalse);
  });

  test('known zero duration remains invalid', () async {
    await expectLater(
      loadAudioDuration(
        load: () async => Duration.zero,
        durationStream: Stream.value(const Duration(seconds: 12)),
      ),
      throwsStateError,
    );
  });

  test('unknown and zero events wait for a real positive duration', () async {
    final result = await loadAudioDuration(
      load: () async => null,
      durationStream: Stream.fromIterable([
        null,
        Duration.zero,
        const Duration(milliseconds: 12014),
      ]),
    );
    expect(result, const Duration(milliseconds: 12014));
  });

  test('load errors retain their identity', () async {
    final error = StateError('decoder rejected file');
    await expectLater(
      loadAudioDuration(
        load: () async => throw error,
        durationStream: const Stream.empty(),
      ),
      throwsA(same(error)),
    );
  });

  test('discovery errors propagate and release the subscription', () async {
    final durations = StreamController<Duration?>.broadcast();
    addTearDown(durations.close);
    final error = StateError('decoder disconnected');
    final result = loadAudioDuration(
      load: () async => null,
      durationStream: durations.stream,
    );
    final assertion = expectLater(result, throwsA(same(error)));
    await Future<void>.delayed(Duration.zero);
    durations.addError(error);
    await assertion;
    expect(durations.hasListener, isFalse);
  });

  test('player disposal while waiting rejects unknown duration', () async {
    final durations = StreamController<Duration?>.broadcast();
    final result = loadAudioDuration(
      load: () async => null,
      durationStream: durations.stream,
    );
    final assertion = expectLater(result, throwsStateError);
    await Future<void>.delayed(Duration.zero);
    await durations.close();
    await assertion;
    expect(durations.hasListener, isFalse);
  });

  test(
    'permanently unknown duration has a bounded wait and releases subscription',
    () async {
      final durations = StreamController<Duration?>.broadcast();
      addTearDown(durations.close);
      await expectLater(
        loadAudioDuration(
          load: () async => null,
          durationStream: durations.stream,
          metadataTimeout: Duration.zero,
        ),
        throwsStateError,
      );
      expect(durations.hasListener, isFalse);
    },
  );
}
