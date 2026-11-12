import 'package:fbooks/data/preferences/shared_preferences_reader_display_preferences_repository.dart';
import 'package:fbooks/domain/reading/reader_display_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'renderer defaults to Mesh and unknown stored values recover to Mesh',
    () async {
      for (final values in [
        <String, Object>{},
        {'reader-page-curl-renderer': 'obsolete'},
      ]) {
        SharedPreferences.setMockInitialValues(values);
        final preferences =
            await SharedPreferencesReaderDisplayPreferencesRepository().load();
        expect(preferences.pageCurlRenderer, PageCurlRenderer.mesh);
      }
    },
  );

  test('renderer and clock survive independent updates and reloads', () async {
    SharedPreferences.setMockInitialValues({});
    final repository = SharedPreferencesReaderDisplayPreferencesRepository();
    await repository.save(
      (await repository.load()).copyWith(
        pageCurlRenderer: PageCurlRenderer.shader,
      ),
    );
    await repository.save(
      (await repository.load()).copyWith(showTimeInFullscreen: true),
    );
    var preferences =
        await SharedPreferencesReaderDisplayPreferencesRepository().load();
    expect(preferences.pageCurlRenderer, PageCurlRenderer.shader);
    expect(preferences.showTimeInFullscreen, isTrue);
    await repository.save(
      preferences.copyWith(pageCurlRenderer: PageCurlRenderer.mesh),
    );
    preferences = await repository.load();
    expect(preferences.pageCurlRenderer, PageCurlRenderer.mesh);
    expect(preferences.showTimeInFullscreen, isTrue);
  });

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
