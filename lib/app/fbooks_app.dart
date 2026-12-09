import 'package:fbooks/domain/settings/app_settings.dart';
import 'package:fbooks/features/library/presentation/default_cover_scope.dart';
import 'package:fbooks/features/audio/presentation/media_overlay_player.dart';
import 'package:fbooks/features/audio/presentation/audio_player.dart';
import 'package:fbooks/features/speech/presentation/speech_player.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/features/library/presentation/system_file_open_host.dart';
import 'package:fbooks/app/theme.dart';
import 'package:fbooks/app/logging/app_logging.dart';
import 'package:fbooks/features/library/presentation/library_landing_page.dart';
import 'package:fbooks/features/navigation/presentation/not_found_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class FbooksApp extends ConsumerStatefulWidget {
  const FbooksApp({super.key});

  @override
  ConsumerState<FbooksApp> createState() => _FbooksAppState();
}

class _FbooksAppState extends ConsumerState<FbooksApp> {
  final _navigator = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    ref.listen(appSettingsProvider, (_, next) {
      final settings = next.asData?.value;
      if (settings != null) {
        applyAppLogLevel(settings.logLevel);
      }
    });
    final themeMode =
        ref.watch(appSettingsProvider).asData?.value.themeMode ??
        ThemeMode.system;
    final settings = ref.watch(appSettingsProvider).asData?.value;
    final locale = settings?.locale;
    return MaterialApp(
      navigatorKey: _navigator,
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: buildFbooksTheme(Brightness.light),
      darkTheme: buildFbooksTheme(Brightness.dark),
      themeMode: themeMode,
      locale: locale,
      builder: (context, child) => DefaultCoverScope(
        bookStyle: settings?.bookCoverStyle ?? DefaultCoverStyle.ink,
        audiobookStyle:
            settings?.audiobookCoverStyle ?? DefaultCoverStyle.color,
        child: Overlay.wrap(
          child: SpeechPlaybackHost(
            onOpen: () => showSpeechPlayer(_navigator.currentContext!),
            onOverlayOpen: (id, title) => showMediaOverlayPlayer(
              _navigator.currentContext!,
              publicationId: id,
              title: title,
            ),
            onAudioOpen: (id, title) => showAudioPlayer(
              _navigator.currentContext!,
              publicationId: id,
              title: title,
            ),
            child: child!,
          ),
        ),
      ),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const SystemFileOpenHost(child: LibraryLandingPage()),
      onUnknownRoute: (settings) => MaterialPageRoute<void>(
        settings: settings,
        builder: (context) => NotFoundPage(routeName: settings.name),
      ),
    );
  }
}
