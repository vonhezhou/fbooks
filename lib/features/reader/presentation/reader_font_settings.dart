import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ReaderFontSettings extends ConsumerStatefulWidget {
  const ReaderFontSettings({
    super.key,
    required this.preferences,
    required this.onChanged,
  });
  final TextReadingPreferences preferences;
  final Future<void> Function(TextReadingPreferences)? onChanged;

  @override
  ConsumerState<ReaderFontSettings> createState() => _ReaderFontSettingsState();
}

class _ReaderFontSettingsState extends ConsumerState<ReaderFontSettings> {
  bool _importing = false;
  String? _error;

  Future<void> _import() async {
    setState(() {
      _importing = true;
      _error = null;
    });
    try {
      final font = await ref.read(readerFontRepositoryProvider).pickAndImport();
      ref.invalidate(readerFontsProvider);
      await ref.read(readerFontsProvider.future);
      if (mounted && font != null) {
        await widget.onChanged?.call(
          widget.preferences.copyWith(fontId: font.id),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = AppLocalizations.of(context).readerFontImportFailed,
        );
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ref
        .watch(readerFontsProvider)
        .when(
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => TextButton(
            onPressed: () => ref.invalidate(readerFontsProvider),
            child: Text(l10n.readerFontsRetry),
          ),
          data: (fonts) {
            final enabled = !_importing && widget.onChanged != null;
            Widget choice(String id, String label, bool fallback) {
              final selected = fonts.where((font) => font.id == id).firstOrNull;
              return DropdownButtonFormField<String>(
                key: ValueKey((fallback, id)),
                initialValue: id,
                isExpanded: true,
                decoration: InputDecoration(labelText: label),
                items: [
                  for (final font in fonts)
                    DropdownMenuItem(
                      value: font.id,
                      enabled: font.available,
                      child: Text(
                        '${switch (font.id) {
                          '' => fallback ? l10n.readerFontSystem : l10n.readerFontDefault,
                          'serif' => l10n.readerFontSerif,
                          'mono' => l10n.readerFontMono,
                          _ => font.name,
                        }}${font.available ? '' : ' (${l10n.readerFontUnavailable})'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  if (selected == null)
                    DropdownMenuItem(
                      value: id,
                      enabled: false,
                      child: Text(l10n.readerFontUnavailable),
                    ),
                ],
                onChanged: enabled
                    ? (value) {
                        if (value == null) return;
                        widget.onChanged!(
                          fallback
                              ? widget.preferences.copyWith(
                                  fallbackFontId: value,
                                )
                              : widget.preferences.copyWith(fontId: value),
                        );
                      }
                    : null,
              );
            }

            final unavailable =
                [
                  widget.preferences.fontId,
                  widget.preferences.fallbackFontId,
                ].any(
                  (id) => !fonts.any((font) => font.id == id && font.available),
                );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                choice(widget.preferences.fontId, l10n.readerFont, false),
                const SizedBox(height: 12),
                choice(
                  widget.preferences.fallbackFontId,
                  l10n.readerFallbackFont,
                  true,
                ),
                if (unavailable)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(l10n.readerFontFallbackNotice),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: enabled ? _import : null,
                    icon: _importing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.font_download_outlined),
                    label: Text(l10n.readerFontImport),
                  ),
                ),
                if (_error != null)
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            );
          },
        );
  }
}
