import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/settings/app_settings.dart';
import 'package:fbooks/features/library/presentation/default_cover_scope.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DefaultCoverSettingsTile extends ConsumerWidget {
  const DefaultCoverSettingsTile({
    super.key,
    required this.audio,
    required this.settings,
  });

  final bool audio;
  final AppSettings? settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final current = audio
        ? settings?.audiobookCoverStyle ?? DefaultCoverStyle.color
        : settings?.bookCoverStyle ?? DefaultCoverStyle.ink;
    final title = audio ? l10n.audiobookDefaultCover : l10n.bookDefaultCover;
    String label(DefaultCoverStyle style) => switch (style) {
      DefaultCoverStyle.ink => l10n.coverStyleInk,
      DefaultCoverStyle.color => l10n.coverStyleColor,
    };
    return ListTile(
      enabled: settings != null,
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: Image.asset(
          DefaultCoverScope.asset(current, audio: audio),
          width: 36,
          height: 48,
          fit: BoxFit.cover,
        ),
      ),
      title: Text(title),
      subtitle: Text(label(current)),
      trailing: const Icon(Icons.chevron_right),
      onTap: settings == null
          ? null
          : () => showDialog<void>(
              context: context,
              builder: (dialogContext) {
                var saving = false;
                return StatefulBuilder(
                  builder: (context, setState) => FbooksDialog(
                    title: Text(title),
                    content: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final style in DefaultCoverStyle.values)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: saving
                                    ? null
                                    : () async {
                                        setState(() => saving = true);
                                        try {
                                          final latest = await ref
                                              .read(
                                                appSettingsRepositoryProvider,
                                              )
                                              .load();
                                          await ref
                                              .read(
                                                appSettingsRepositoryProvider,
                                              )
                                              .save(
                                                audio
                                                    ? latest.copyWith(
                                                        audiobookCoverStyle:
                                                            style,
                                                      )
                                                    : latest.copyWith(
                                                        bookCoverStyle: style,
                                                      ),
                                              );
                                          ref.invalidate(appSettingsProvider);
                                          if (dialogContext.mounted) {
                                            Navigator.of(dialogContext).pop();
                                          }
                                        } catch (_) {
                                          if (!context.mounted) return;
                                          setState(() => saving = false);
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    l10n.coverStyleSaveFailed,
                                                  ),
                                                ),
                                              );
                                        }
                                      },
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: AspectRatio(
                                        aspectRatio: 3 / 4,
                                        child: Image.asset(
                                          DefaultCoverScope.asset(
                                            style,
                                            audio: audio,
                                          ),
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(label(style)),
                                    Icon(
                                      current == style
                                          ? Icons.radio_button_checked
                                          : Icons.radio_button_unchecked,
                                      size: 20,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
