import 'dart:async';

import 'package:fbooks/data/speech/system_speech_media.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'audio and speech transfer media ownership without nested command waits',
    () async {
      final interruptions = <String>[];
      late SystemSpeechMedia media;
      media = SystemSpeechMedia(
        nativeMedia: false,
        interruptSpeech: () async {
          interruptions.add('speech');
          await media.setActive(false);
        },
        interruptAudio: () async {
          interruptions.add('audio');
          await media.setAudioActive(false);
        },
      );
      addTearDown(media.close);
      await media.setActive(true);
      await media.setAudioActive(true);
      await media.setActive(true);
      expect(interruptions, ['speech', 'audio']);
    },
  );

  test(
    'a pending activation is interrupted before a newer source starts',
    () async {
      final pending = Completer<void>();
      final events = <String>[];
      final media = SystemSpeechMedia(
        nativeMedia: false,
        interruptSpeech: () async {
          events.add('speech-paused');
          await pending.future;
        },
      );
      addTearDown(media.close);
      final speech = media.setActive(true);
      final audio = media.setAudioActive(true);
      expect(events, ['speech-paused']);
      pending.complete();
      await Future.wait([speech, audio]);
      await media.setActive(false);
      expect(events, ['speech-paused']);
    },
  );
}
