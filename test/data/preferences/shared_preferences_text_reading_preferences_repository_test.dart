import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/data/preferences/text_reading_preferences_codec.dart';
import 'package:fbooks/data/preferences/shared_preferences_text_reading_preferences_repository.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('direction round-trips while old and unknown values keep automatic inheritance', () async {
    SharedPreferences.setMockInitialValues({});
    final repository = SharedPreferencesTextReadingPreferencesRepository();
    for (final direction in FlowReadingDirection.values) {
      await repository.save(TextReadingPreferences(direction: direction));
      expect((await repository.load()).direction, direction);
    }
    expect(
      decodeTextReadingPreferences('{"version":1}').direction,
      FlowReadingDirection.automatic,
    );
    expect(
      decodeTextReadingPreferences('{"version":1,"direction":"unknown"}')
          .direction,
      FlowReadingDirection.automatic,
    );
  });

  test('round-trips every supported reader background', () async {
    SharedPreferences.setMockInitialValues({});
    final repository = SharedPreferencesTextReadingPreferencesRepository();
    for (final background in TextReadingAppearance.values) {
      final original = TextReadingPreferences.defaults;
      await repository.save(original.copyWith(appearance: background));
      expect((await repository.load()).appearance, background);
    }
  });

  test(
    'defaults missing and unknown reading modes to horizontal pages',
    () async {
      for (final values in [
        <String, Object>{},
        <String, Object>{'text-reading-mode': 'unknown'},
      ]) {
        SharedPreferences.setMockInitialValues(values);
        final preferences =
            await SharedPreferencesTextReadingPreferencesRepository().load();
        expect(preferences.mode, TextReadingMode.paged);
        expect(preferences.doublePage, isFalse);
      }
    },
  );

  test('persists text reading preferences', () async {
    SharedPreferences.setMockInitialValues({});
    final repository = SharedPreferencesTextReadingPreferencesRepository();
    const preferences = TextReadingPreferences(
      fontSize: 22,
      fontId: 'custom',
      fallbackFontId: 'cjk',
      doublePage: true,
      mode: TextReadingMode.scroll,
      lineHeight: 1.9,
      horizontalPadding: 40,
      appearance: TextReadingAppearance.sepia,
    );

    await repository.save(preferences);

    final restored = await repository.load();
    expect(restored.fontSize, 22);
    expect(restored.fontId, 'custom');
    expect(restored.fallbackFontId, 'cjk');
    expect(restored.doublePage, isTrue);
    expect(restored.mode, TextReadingMode.scroll);
    expect(restored.lineHeight, 1.9);
    expect(restored.horizontalPadding, 40);
    expect(restored.appearance, TextReadingAppearance.sepia);
  });
}
