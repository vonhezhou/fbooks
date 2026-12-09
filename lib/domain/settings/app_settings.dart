import 'package:flutter/material.dart';

enum DefaultCoverStyle { ink, color }

enum AppLogLevel { debug, info, warning, error }

/// Preferences that affect the application shell rather than an individual
/// reader session.
class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.locale,
    this.logLevel = AppLogLevel.info,
    this.bookCoverStyle = DefaultCoverStyle.ink,
    this.audiobookCoverStyle = DefaultCoverStyle.color,
  });

  final ThemeMode themeMode;
  final Locale? locale;
  final AppLogLevel logLevel;
  final DefaultCoverStyle bookCoverStyle;
  final DefaultCoverStyle audiobookCoverStyle;

  AppSettings copyWith({
    ThemeMode? themeMode,
    Locale? locale,
    AppLogLevel? logLevel,
    bool clearLocale = false,
    DefaultCoverStyle? bookCoverStyle,
    DefaultCoverStyle? audiobookCoverStyle,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      locale: clearLocale ? null : locale ?? this.locale,
      logLevel: logLevel ?? this.logLevel,
      bookCoverStyle: bookCoverStyle ?? this.bookCoverStyle,
      audiobookCoverStyle: audiobookCoverStyle ?? this.audiobookCoverStyle,
    );
  }
}
