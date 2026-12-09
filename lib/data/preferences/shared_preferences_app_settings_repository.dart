import 'package:fbooks/domain/settings/app_settings.dart';
import 'package:fbooks/domain/settings/app_settings_repository.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferencesAppSettingsRepository implements AppSettingsRepository {
  static const _themeModeKey = 'app.theme-mode';
  static const _localeKey = 'app.locale';
  static const _bookCoverKey = 'app.book-cover-style';
  static const _audioCoverKey = 'app.audiobook-cover-style';
  static const _groupBooksKey = 'app.group-books-by-series';
  static const _logLevelKey = 'app.log-level';

  @override
  Future<AppSettings> load() async {
    final preferences = await SharedPreferences.getInstance();
    final stored = preferences.getString(_themeModeKey);
    final themeMode = ThemeMode.values
        .where((mode) => mode.name == stored)
        .firstOrNull;
    final localeCode = preferences.getString(_localeKey);
    final localeParts = localeCode?.split('-');
    final locale = localeParts == null
        ? null
        : Locale.fromSubtags(
            languageCode: localeParts.first,
            scriptCode: localeParts
                .skip(1)
                .where((part) => part.length == 4)
                .firstOrNull,
            countryCode: localeParts
                .skip(1)
                .where((part) => part.length == 2 || part.length == 3)
                .firstOrNull,
          );
    final storedLogLevel = preferences.getString(_logLevelKey);
    final logLevel = AppLogLevel.values
        .where((level) => level.name == storedLogLevel)
        .firstOrNull;
    return AppSettings(
      themeMode: themeMode ?? ThemeMode.system,
      groupBooksBySeries: preferences.get(_groupBooksKey) == true,
      locale: locale,
      bookCoverStyle:
          DefaultCoverStyle.values
              .where(
                (style) => style.name == preferences.getString(_bookCoverKey),
              )
              .firstOrNull ??
          DefaultCoverStyle.ink,
      audiobookCoverStyle:
          DefaultCoverStyle.values
              .where(
                (style) => style.name == preferences.getString(_audioCoverKey),
              )
              .firstOrNull ??
          DefaultCoverStyle.color,
      logLevel: logLevel ?? AppLogLevel.info,
    );
  }

  @override
  Future<void> save(AppSettings settings) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_themeModeKey, settings.themeMode.name);
    await preferences.setBool(_groupBooksKey, settings.groupBooksBySeries);
    if (settings.locale == null) {
      await preferences.remove(_localeKey);
    } else {
      await preferences.setString(_localeKey, settings.locale!.toLanguageTag());
    }
    await preferences.setString(_logLevelKey, settings.logLevel.name);
    await preferences.setString(_bookCoverKey, settings.bookCoverStyle.name);
    await preferences.setString(
      _audioCoverKey,
      settings.audiobookCoverStyle.name,
    );
  }
}
