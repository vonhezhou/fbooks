import 'package:fbooks/data/preferences/shared_preferences_reader_assistance_repository.dart';
import 'package:fbooks/data/backup/backup_preferences.dart';
import 'package:fbooks/domain/reading/reader_assistance_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('legacy assistance settings default volume keys off', () {
    final data = encodeReaderAssistance(const ReaderAssistancePreferences());
    expect(
      decodeReaderAssistance(data.replaceFirst(',"volumeKeys":false', ''))
          .volumeKeys,
      false,
    );
    expect(
      () => decodeReaderAssistance(
        data.replaceFirst('"volumeKeys":false', '"volumeKeys":"yes"'),
      ),
      throwsA(isA<TypeError>()),
    );
  });

  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'single versioned snapshot retains options, chords and disabled commands',
    () async {
      final repository = SharedPreferencesReaderAssistanceRepository();
      expect((await repository.load()).ruler, false);
      const value = ReaderAssistancePreferences(
        speed: 65,
        ruler: true,
        focus: true,
        volumeKeys: true,
        position: .7,
        bandHeight: 80,
        shortcuts: {
          ReaderCommand.next: [ReaderShortcut(42, control: true)],
          ReaderCommand.previous: [],
        },
      );
      await repository.save(value);
      final restored = await SharedPreferencesReaderAssistanceRepository()
          .load();
      expect(restored.speed, 65);
      expect(restored.ruler, true);
      expect(restored.focus, true);
      expect(restored.volumeKeys, true);
      expect(restored.position, .7);
      expect(restored.bandHeight, 80);
      expect(restored.shortcuts[ReaderCommand.next], [
        const ReaderShortcut(42, control: true),
      ]);
      expect(restored.shortcuts[ReaderCommand.previous], isEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(
        readBackupPreferences(prefs).containsKey(readerAssistanceKey),
        true,
      );
      expect(
        validateBackupPreferences(readBackupPreferences(prefs)),
        isNotEmpty,
      );
    },
  );
  test('bad versions and invalid ranges are rejected before replacing saved settings', () async {
    final repository = SharedPreferencesReaderAssistanceRepository();
    await repository.save(const ReaderAssistancePreferences(speed: 50));
    await expectLater(
      repository.save(const ReaderAssistancePreferences(speed: double.nan)),
      throwsA(anything),
    );
    await expectLater(
      repository.save(const ReaderAssistancePreferences(position: 2)),
      throwsA(anything),
    );
    expect((await repository.load()).speed, 50);
    expect(
      () => decodeReaderAssistance('{"version":2}'),
      throwsFormatException,
    );
    expect(
      () => validateBackupPreferences({readerAssistanceKey: '{"version":2}'}),
      throwsFormatException,
    );
  });
}
