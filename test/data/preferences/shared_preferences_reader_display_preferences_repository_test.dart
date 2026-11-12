import 'package:fbooks/data/preferences/shared_preferences_reader_display_preferences_repository.dart';
import 'package:fbooks/domain/reading/reader_display_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('existing users start with the clock disabled and the choice survives reload', () async {
    SharedPreferences.setMockInitialValues({});
    final repository = SharedPreferencesReaderDisplayPreferencesRepository();
    expect((await repository.load()).showTimeInFullscreen, isFalse);
    await repository.save(
      const ReaderDisplayPreferences(showTimeInFullscreen: true),
    );
    expect(
      (await SharedPreferencesReaderDisplayPreferencesRepository().load())
          .showTimeInFullscreen,
      isTrue,
    );
    await repository.save(const ReaderDisplayPreferences());
    expect((await repository.load()).showTimeInFullscreen, isFalse);
  });
}
