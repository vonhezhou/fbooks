import 'package:fbooks/app/providers.dart';
import 'package:fbooks/features/library/presentation/system_file_open_host.dart';
import 'package:fbooks/app/theme.dart';
import 'package:fbooks/app/logging/app_logging.dart';
import 'package:fbooks/features/library/presentation/library_landing_page.dart';
import 'package:fbooks/features/navigation/presentation/not_found_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class FbooksApp extends ConsumerWidget {
  const FbooksApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(appSettingsProvider, (_, next) {
      final settings = next.asData?.value;
      if (settings != null) {
        applyAppLogLevel(settings.logLevel);
      }
    });
    final themeMode =
        ref.watch(appSettingsProvider).asData?.value.themeMode ??
        ThemeMode.system;
    final locale = ref.watch(appSettingsProvider).asData?.value.locale;
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: buildFbooksTheme(Brightness.light),
      darkTheme: buildFbooksTheme(Brightness.dark),
      themeMode: themeMode,
      locale: locale,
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
