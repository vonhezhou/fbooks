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
    this.groupBooksBySeries = false,
  });

  final ThemeMode themeMode;
  final Locale? locale;
  final AppLogLevel logLevel;
  final DefaultCoverStyle bookCoverStyle;
  final DefaultCoverStyle audiobookCoverStyle;
  final bool groupBooksBySeries;

  AppSettings copyWith({
    ThemeMode? themeMode,
    Locale? locale,
    AppLogLevel? logLevel,
    bool clearLocale = false,
    DefaultCoverStyle? bookCoverStyle,
    DefaultCoverStyle? audiobookCoverStyle,
    bool? groupBooksBySeries,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      locale: clearLocale ? null : locale ?? this.locale,
      logLevel: logLevel ?? this.logLevel,
      bookCoverStyle: bookCoverStyle ?? this.bookCoverStyle,
      audiobookCoverStyle: audiobookCoverStyle ?? this.audiobookCoverStyle,
      groupBooksBySeries: groupBooksBySeries ?? this.groupBooksBySeries,
    );
  }
}
