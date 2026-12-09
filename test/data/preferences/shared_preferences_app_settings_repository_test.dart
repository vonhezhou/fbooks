import 'package:fbooks/data/preferences/shared_preferences_app_settings_repository.dart';
import 'package:fbooks/domain/settings/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('SharedPreferencesAppSettingsRepository', () {
    test('ordinary grouping defaults safely and survives settings edits and reload', () async {
      SharedPreferences.setMockInitialValues({
        'app.group-books-by-series': 'unknown',
      });
      final repository = SharedPreferencesAppSettingsRepository();
      final initial = await repository.load();
      expect(initial.groupBooksBySeries, isFalse);
      await repository.save(initial.copyWith(groupBooksBySeries: true));
      await repository.save(
        (await repository.load()).copyWith(themeMode: ThemeMode.dark),
      );
      expect(
        (await SharedPreferencesAppSettingsRepository().load())
            .groupBooksBySeries,
        isTrue,
      );
      await repository.save(
        (await repository.load()).copyWith(groupBooksBySeries: false),
      );
      expect((await repository.load()).groupBooksBySeries, isFalse);
    });
    test(
      'cover choices migrate safely and survive unrelated settings edits',
      () async {
        SharedPreferences.setMockInitialValues({
          'app.book-cover-style': 'unknown',
          'app.audiobook-cover-style': 'unknown',
        });
        final repository = SharedPreferencesAppSettingsRepository();
        final defaults = await repository.load();
        expect(defaults.bookCoverStyle, DefaultCoverStyle.ink);
        expect(defaults.audiobookCoverStyle, DefaultCoverStyle.color);
        await repository.save(
          defaults.copyWith(
            bookCoverStyle: DefaultCoverStyle.color,
            audiobookCoverStyle: DefaultCoverStyle.ink,
          ),
        );
        final selected = await repository.load();
        await repository.save(
          selected.copyWith(
            themeMode: ThemeMode.dark,
            locale: const Locale('zh'),
          ),
        );
        final restored = await SharedPreferencesAppSettingsRepository().load();
        expect(restored.bookCoverStyle, DefaultCoverStyle.color);
        expect(restored.audiobookCoverStyle, DefaultCoverStyle.ink);
        expect(restored.themeMode, ThemeMode.dark);
      },
    );

    test('defaults the log level to info for existing installations', () async {
      SharedPreferences.setMockInitialValues({'app.theme-mode': 'dark'});

      final settings = await SharedPreferencesAppSettingsRepository().load();

      expect(settings.themeMode, ThemeMode.dark);
      expect(settings.logLevel, AppLogLevel.info);
    });

    test(
      'round trips region and script language tags and system default',
      () async {
        SharedPreferences.setMockInitialValues({'app.locale': 'zh'});
        final repository = SharedPreferencesAppSettingsRepository();
        expect((await repository.load()).locale, const Locale('zh'));
        const locale = Locale.fromSubtags(
          languageCode: 'zh',
          scriptCode: 'Hant',
          countryCode: 'TW',
        );
        await repository.save(const AppSettings(locale: locale));
        expect((await repository.load()).locale, locale);
        await repository.save(const AppSettings());
        expect((await repository.load()).locale, isNull);
      },
    );

    test('persists the selected log level with other app settings', () async {
      SharedPreferences.setMockInitialValues({});
      final repository = SharedPreferencesAppSettingsRepository();
      const settings = AppSettings(
        themeMode: ThemeMode.light,
        logLevel: AppLogLevel.warning,
      );

      await repository.save(settings);
      final restored = await repository.load();

      expect(restored.themeMode, ThemeMode.light);
      expect(restored.logLevel, AppLogLevel.warning);
    });
  });
}
