import 'package:fbooks/data/backup/backup_preferences.dart';
import 'package:fbooks/data/preferences/shared_preferences_reading_statistics_repository.dart';
import 'package:fbooks/domain/statistics/reading_statistics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'five-minute default and configured timeout persist and enter backups',
    () async {
      final repository = SharedPreferencesReadingStatisticsRepository();
      expect((await repository.load()).idleMinutes, 5);
      await repository.save(const ReadingStatisticsPreferences(idleMinutes: 2));
      expect(
        (await SharedPreferencesReadingStatisticsRepository().load())
            .idleMinutes,
        2,
      );
      final prefs = await SharedPreferences.getInstance();
      expect(
        readBackupPreferences(prefs)
            .containsKey(readingStatisticsPreferencesKey),
        true,
      );
      expect(
        validateBackupPreferences(readBackupPreferences(prefs)),
        isNotEmpty,
      );
    },
  );
  test(
    'bad versions, types and bounds are rejected without replacing preferences',
    () async {
      final repository = SharedPreferencesReadingStatisticsRepository();
      await repository.save(const ReadingStatisticsPreferences());
      for (final value in [0, 61, -1]) {
        await expectLater(
          repository.save(ReadingStatisticsPreferences(idleMinutes: value)),
          throwsFormatException,
        );
      }
      expect((await repository.load()).idleMinutes, 5);
      for (final encoded in [
        '{"version":2,"idleMinutes":5}',
        '{"version":1,"idleMinutes":"5"}',
      ]) {
        expect(
          () => validateBackupPreferences({
            readingStatisticsPreferencesKey: encoded,
          }),
          throwsA(anything),
        );
      }
    },
  );
}
