import 'package:fbooks/features/settings/presentation/default_cover_settings.dart';
import 'package:fbooks/features/sources/presentation/sources_page.dart';
import 'package:fbooks/features/settings/presentation/reading_statistics_settings.dart';
import 'package:fbooks/features/settings/presentation/backup_settings.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/page_layout.dart';
import 'package:fbooks/app/logging/app_logging.dart';
import 'package:fbooks/domain/settings/app_settings.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(appSettingsProvider);
    final logDirectory = ref.watch(appLogDirectoryProvider);
    return ListView(
      padding: EdgeInsets.symmetric(
        horizontal: pageHorizontalPadding(context),
        vertical: 16,
      ),
      children: [
        if (MediaQuery.sizeOf(context).width >= 1200) ...[
          Text(
            l10n.settings,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 16),
        ],
        Card(
          child: ListTile(
            leading: const Icon(Icons.source_outlined),
            title: Text(l10n.sourceManage),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showSourceManagement(context),
          ),
        ),
        const SizedBox(height: 16),
        _SettingsSection(
          title: l10n.appearance,
          child: settings.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, stackTrace) => ListTile(
              title: Text(l10n.appearance),
              subtitle: Text(l10n.unableToLoad(error.toString())),
            ),
            data: (value) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ThemeModeSelector(settings: value),
                const Divider(height: 1),
                _LanguageSelector(settings: value),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        _SettingsSection(
          title: l10n.defaultCovers,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.defaultCoversDescription),
              DefaultCoverSettingsTile(
                audio: false,
                settings: settings.asData?.value,
              ),
              const Divider(height: 1),
              DefaultCoverSettingsTile(
                audio: true,
                settings: settings.asData?.value,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _SettingsSection(
          title: AppLocalizations.of(context).diagnostics,
          child: Column(
            children: [
              _LogLevelSelector(settings: settings.asData?.value),
              const Divider(height: 1),
              _LogDirectoryTile(directory: logDirectory),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _SettingsSection(
          title: l10n.dataManagement,
          child: const Column(
            children: [
              ReadingStatisticsTile(),
              Divider(height: 1),
              BackupSettingsTile(),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _SettingsSection(
          title: l10n.about,
          child: ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(l10n.appTitle),
            subtitle: Text(l10n.appDescription),
            trailing: const Text('1.0.0'),
          ),
        ),
      ],
    );
  }
}

class _LogLevelSelector extends ConsumerWidget {
  const _LogLevelSelector({required this.settings});

  final AppSettings? settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = settings?.logLevel ?? AppLogLevel.info;
    return ListTile(
      leading: const Icon(Icons.tune_outlined),
      title: Text(AppLocalizations.of(context).logLevel),
      subtitle: Text(AppLocalizations.of(context).logLevelDescription),
      trailing: DropdownButton<AppLogLevel>(
        value: current,
        onChanged: settings == null
            ? null
            : (next) async {
                if (next == null) {
                  return;
                }
                final updated = settings!.copyWith(logLevel: next);
                await ref.read(appSettingsRepositoryProvider).save(updated);
                applyAppLogLevel(next);
                ref.invalidate(appSettingsProvider);
              },
        items: [
          DropdownMenuItem(
            value: AppLogLevel.debug,
            child: Text(AppLocalizations.of(context).logDebug),
          ),
          DropdownMenuItem(
            value: AppLogLevel.info,
            child: Text(AppLocalizations.of(context).logInfo),
          ),
          DropdownMenuItem(
            value: AppLogLevel.warning,
            child: Text(AppLocalizations.of(context).logWarning),
          ),
          DropdownMenuItem(
            value: AppLogLevel.error,
            child: Text(AppLocalizations.of(context).logError),
          ),
        ],
      ),
    );
  }
}

class _LogDirectoryTile extends StatelessWidget {
  const _LogDirectoryTile({required this.directory});

  final String? directory;

  @override
  Widget build(BuildContext context) {
    final available = directory != null;
    return ListTile(
      enabled: available,
      leading: const Icon(Icons.article_outlined),
      title: Text(AppLocalizations.of(context).logDirectory),
      subtitle: Text(
        available
            ? AppLocalizations.of(context).logDirectoryDescription
            : AppLocalizations.of(context).logUnavailable,
      ),
      trailing: available ? const Icon(Icons.content_copy_outlined) : null,
      onTap: !available
          ? null
          : () async {
              await Clipboard.setData(ClipboardData(text: directory!));
              if (!context.mounted) {
                return;
              }
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    AppLocalizations.of(context).logDirectoryCopied,
                  ),
                ),
              );
            },
    );
  }
}

class _ThemeModeSelector extends ConsumerWidget {
  const _ThemeModeSelector({required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppLocalizations.of(context).colorMode,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 6),
        Text(AppLocalizations.of(context).colorModeDescription),
        const SizedBox(height: 16),
        RadioGroup<ThemeMode>(
          groupValue: settings.themeMode,
          onChanged: (next) async {
            if (next == null) return;
            await ref
                .read(appSettingsRepositoryProvider)
                .save(settings.copyWith(themeMode: next));
            ref.invalidate(appSettingsProvider);
          },
          child: Column(
            children: [
              for (final (value, icon, label) in [
                (
                  ThemeMode.light,
                  Icons.light_mode_outlined,
                  AppLocalizations.of(context).light,
                ),
                (
                  ThemeMode.dark,
                  Icons.dark_mode_outlined,
                  AppLocalizations.of(context).dark,
                ),
                (
                  ThemeMode.system,
                  Icons.brightness_auto_outlined,
                  AppLocalizations.of(context).system,
                ),
              ])
                RadioListTile<ThemeMode>(
                  value: value,
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  contentPadding: EdgeInsets.zero,
                  title: Row(
                    children: [
                      Icon(icon, size: 20),
                      const SizedBox(width: 8),
                      Flexible(child: Text(label)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _LanguageSelector extends ConsumerWidget {
  const _LanguageSelector({required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locales = <Locale?>[null, ...AppLocalizations.supportedLocales];
    String label(Locale? locale) => switch (locale?.toLanguageTag()) {
      null => l10n.languageSystem,
      'en' => l10n.languageEnglish,
      'zh' => l10n.languageChineseSimplified,
      _ => locale!.toLanguageTag(),
    };
    return ListTile(
      leading: const Icon(Icons.language_outlined),
      title: Text(l10n.language),
      subtitle: Text(label(settings.locale)),
      trailing: const Icon(Icons.chevron_right),
      onTap: () async {
        await showDialog<void>(
          context: context,
          builder: (context) => FbooksDialog(
            title: Text(l10n.language),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final locale in locales)
                  ListTile(
                    onTap: () async {
                      await ref
                          .read(appSettingsRepositoryProvider)
                          .save(
                            settings.copyWith(
                              locale: locale,
                              clearLocale: locale == null,
                            ),
                          );
                      ref.invalidate(appSettingsProvider);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                    title: Text(label(locale)),
                    trailing: settings.locale == locale
                        ? const Icon(Icons.check)
                        : null,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 12 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontSize: 16,
              height: 1.4,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          ListTileTheme.merge(contentPadding: EdgeInsets.zero, child: child),
        ],
      ),
    ),
  );
}
