import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/settings/app_settings.dart';
import 'package:fbooks/domain/settings/app_settings_repository.dart';
import 'package:fbooks/features/settings/presentation/settings_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final size in [
    const Size(390, 420),
    const Size(800, 1000),
    const Size(1280, 820),
  ]) {
    testWidgets('language dialog scrolls and persists selection at $size', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repository = _SettingsRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            pendingBackupRestoresProvider.overrideWith(
              (ref) => Stream.value(0),
            ),
            appSettingsRepositoryProvider.overrideWithValue(repository),
          ],
          child: Consumer(
            builder: (context, ref, _) => MaterialApp(
              locale: ref.watch(appSettingsProvider).asData?.value.locale,
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: const Scaffold(body: SettingsPage()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Local library'), findsNothing);
      expect(find.text('Comic reading mode'), findsNothing);
      await tester.ensureVisible(find.text('Language'));
      await tester.tap(find.text('Language'));
      await tester.pumpAndSettle();
      final chinese = find.text('Chinese (Simplified)');
      await tester.ensureVisible(chinese);
      await tester.tap(chinese);
      await tester.pumpAndSettle();
      expect(repository.settings.locale, const Locale('zh'));
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('语言'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text('语言'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('语言'));
      await tester.pumpAndSettle();
      final system = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('系统默认'),
      );
      await tester.ensureVisible(system);
      await tester.tap(system);
      await tester.pumpAndSettle();
      expect(repository.settings.locale, isNull);
      expect(find.text('Language'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

class _SettingsRepository implements AppSettingsRepository {
  AppSettings settings = const AppSettings();

  @override
  Future<AppSettings> load() async => settings;

  @override
  Future<void> save(AppSettings value) async => settings = value;
}
