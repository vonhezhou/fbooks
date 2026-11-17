import 'dart:convert';

import 'package:fbooks/data/audio/shared_preferences_media_overlay_progress.dart';
import 'package:fbooks/domain/audio/media_overlay.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('versioned narration checkpoint retains source identity, clock and follow preference', () async {
    final repository = SharedPreferencesMediaOverlayProgress();
    await repository.save(
      MediaOverlayCheckpoint(
        publicationId: 'book',
        revision: List.filled(64, 'a').join(),
        cueIndex: 19,
        position: const Duration(milliseconds: 5432),
        rate: 1.5,
        follow: false,
      ),
    );
    final restored = (await repository.load())!;
    expect(restored.publicationId, 'book');
    expect(restored.cueIndex, 19);
    expect(restored.position, const Duration(milliseconds: 5432));
    expect(restored.rate, 1.5);
    expect(restored.follow, false);
    await repository.save(null);
    expect(await repository.load(), isNull);
  });
  test(
    'multiple books and stopped playback retain independent durable clocks',
    () async {
      final repository = SharedPreferencesMediaOverlayProgress();
      for (final id in ['first', 'second']) {
        await repository.save(
          MediaOverlayCheckpoint(
            publicationId: id,
            revision: List.filled(64, 'a').join(),
            cueIndex: 0,
            position: Duration(seconds: id == 'first' ? 4 : 9),
          ),
        );
      }
      await repository.save(null);
      expect(await repository.load(), isNull);
      expect(
        (await repository.load('first'))!.position,
        const Duration(seconds: 4),
      );
      expect(
        (await repository.load('second'))!.position,
        const Duration(seconds: 9),
      );
      final restored = SharedPreferencesMediaOverlayProgress();
      expect(
        (await restored.load('first'))!.position,
        const Duration(seconds: 4),
      );
    },
  );
  test(
    'legacy single-book checkpoint migrates without losing its position',
    () async {
      final value = jsonEncode({
        'version': 1,
        'publicationId': 'legacy',
        'revision': List.filled(64, 'a').join(),
        'cueIndex': 1,
        'positionMs': 7890,
        'rate': 1.0,
        'follow': true,
      });
      SharedPreferences.setMockInitialValues({
        SharedPreferencesMediaOverlayProgress.key: value,
      });
      final repository = SharedPreferencesMediaOverlayProgress();
      expect(
        (await repository.load())!.position,
        const Duration(milliseconds: 7890),
      );
      await repository.save(
        MediaOverlayCheckpoint(
          publicationId: 'new',
          revision: List.filled(64, 'b').join(),
          cueIndex: 0,
          position: Duration.zero,
        ),
      );
      expect(
        (await repository.load('legacy'))!.position,
        const Duration(milliseconds: 7890),
      );
    },
  );
  test(
    'unsupported and malformed checkpoints remain available for diagnosis',
    () async {
      final valid = {
        'version': 1,
        'publicationId': 'book',
        'revision': List.filled(64, 'a').join(),
        'cueIndex': 0,
        'positionMs': 0,
        'rate': 1.0,
        'follow': true,
      };
      for (final change in [
        {'version': 2},
        {'cueIndex': -1},
        {'positionMs': -1},
        {'rate': 4},
        {'revision': 'bad'},
        {'follow': 'yes'},
      ]) {
        final value = jsonEncode({...valid, ...change});
        SharedPreferences.setMockInitialValues({
          SharedPreferencesMediaOverlayProgress.key: value,
        });
        await expectLater(
          SharedPreferencesMediaOverlayProgress().load(),
          throwsA(anything),
        );
        expect(
          (await SharedPreferences.getInstance()).getString(
            SharedPreferencesMediaOverlayProgress.key,
          ),
          value,
        );
      }
    },
  );
}
