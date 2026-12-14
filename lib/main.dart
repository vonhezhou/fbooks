import 'dart:async';

import 'package:fbooks/app/fbooks_app.dart';
import 'package:fbooks/app/application_scope.dart';
import 'package:fbooks/app/logging/app_logging.dart';
import 'package:fbooks/app/logging/app_provider_observer.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/window/window_caption.dart';
import 'package:fbooks/app/window/window_controller.dart';
import 'package:fbooks/application/library/system_file_open.dart';
import 'package:fbooks/data/import/system_file_open_source.dart';
import 'package:fbooks/data/preferences/shared_preferences_app_settings_repository.dart';
import 'package:fbooks/domain/settings/app_settings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';

void main(List<String> arguments) {
  runZonedGuarded<Future<void>>(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      LicenseRegistry.addLicense(() async* {
        yield LicenseEntryWithLineBreaks(const [
          'libsmb2',
          'OpenSSL',
        ], await rootBundle.loadString('assets/licenses/smb.txt'));
      });
      await initializeDesktopWindow();
      final AppWindowController appWindowController = isDesktopTargetPlatform
          ? DesktopWindowController()
          : NoopWindowController();
      final SystemFileOpenSource fileOpenSource =
          defaultTargetPlatform == TargetPlatform.macOS ||
              defaultTargetPlatform == TargetPlatform.iOS ||
              defaultTargetPlatform == TargetPlatform.android
          ? MethodChannelSystemFileOpenSource()
          : CommandLineSystemFileOpenSource(arguments);
      final fileOpenOverride = systemFileOpenSourceProvider.overrideWithValue(
        fileOpenSource,
      );
      final windowOverride = appWindowControllerProvider.overrideWithValue(
        appWindowController,
      );
      final container = ProviderContainer(
        observers: const [AppProviderObserver()],
        overrides: [
          fileOpenOverride,
          windowOverride,
          appLogDirectoryProvider.overrideWithValue(null),
        ],
      );
      try {
        await recoverPendingBackups(container);
        final appSettings = await _loadInitialAppSettings();
        final logHandle = await initializeAppLogging(
          appVersion: const String.fromEnvironment(
            'FBOOKS_APP_VERSION',
            defaultValue: 'unknown',
          ),
          logLevel: appSettings.logLevel,
        );
        container.updateOverrides([
          fileOpenOverride,
          windowOverride,
          appLogDirectoryProvider.overrideWithValue(logHandle?.directory.path),
        ]);
        FlutterError.onError = (details) {
          FlutterError.presentError(details);
          reportUnhandledError(
            'Flutter framework error.',
            details.exception,
            details.stack ?? StackTrace.empty,
          );
        };
        PlatformDispatcher.instance.onError = (error, stackTrace) {
          reportUnhandledError('Platform dispatcher error.', error, stackTrace);
          return true;
        };
        pdfrxFlutterInitialize();
        runApp(
          ApplicationScope(container: container, child: const FbooksApp()),
        );
      } catch (_) {
        container.dispose();
        rethrow;
      }
    },
    (error, stackTrace) =>
        reportUnhandledError('Unhandled zone error.', error, stackTrace),
  );
}

Future<AppSettings> _loadInitialAppSettings() async {
  try {
    return await SharedPreferencesAppSettingsRepository().load();
  } catch (_) {
    return const AppSettings();
  }
}
