import 'dart:async';

import 'package:fbooks/application/speech/speech_controller.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';
import 'package:fbooks/features/speech/presentation/voice_labels.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class VoicePickerTile extends StatelessWidget {
  const VoicePickerTile({super.key, required this.controller});
  final SpeechController controller;

  Future<void> _open(BuildContext context) async {
    final source = controller.source;
    final picker = _VoicePicker(controller: controller, source: source);
    final String? id;
    if (MediaQuery.sizeOf(context).width < 600) {
      id = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        clipBehavior: Clip.antiAlias,
        builder: (context) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SafeArea(
            top: false,
            child: FractionallySizedBox(heightFactor: .94, child: picker),
          ),
        ),
      );
    } else {
      id = await showDialog<String>(
        context: context,
        builder: (_) => Dialog(
          clipBehavior: Clip.antiAlias,
          insetPadding: const EdgeInsets.all(16),
          child: SizedBox(width: 520, height: 680, child: picker),
        ),
      );
    }
    await controller.stopPreview();
    if (id != null && source == controller.source && context.mounted) {
      await controller.configure(voiceId: id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final voices = controller.state.voices;
    final selected = controller.selectedVoice;
    final voice = selected == null
        ? voices.firstOrNull
        : voices.where((v) => v.id == selected).firstOrNull;
    return ListTile(
      key: const Key('speech-voice'),
      contentPadding: EdgeInsets.zero,
      title: Text(l.voicePicker),
      subtitle: Text(
        voice == null
            ? switch (controller.source) {
                SpeechSource.system => l.speechSystemVoice,
                SpeechSource.edge => l.speechEdge,
                SpeechSource.mimo => l.speechMimo,
              }
            : '${voice.name} · ${localeLabel(voice, l.localeName == 'zh')}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _open(context),
    );
  }
}

class _VoicePicker extends StatefulWidget {
  const _VoicePicker({required this.controller, required this.source});
  final SpeechController controller;
  final SpeechSource source;

  @override
  State<_VoicePicker> createState() => _VoicePickerState();
}

class _VoicePickerState extends State<_VoicePicker> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  late final _controller = widget.controller;
  List<SpeechVoice>? _voices;
  SpeechVoice? _selected;
  SpeechVoice? _preview;
  SpeechVoice? _failed;
  String? _language;
  String? _tag;
  SpeechGender? _gender;
  bool _languages = false;
  bool _explicitLanguage = false;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await _controller.loadVoices();
    if (!mounted) return;
    final voices = _controller.source == widget.source
        ? _controller.state.voices
        : <SpeechVoice>[];
    final id = _controller.selectedVoice;
    setState(() {
      _voices = voices;
      _selected = id == null
          ? voices.firstOrNull
          : voices.where((v) => v.id == id).firstOrNull;
      _language = _selected?.language ?? voices.firstOrNull?.language;
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _listen(SpeechVoice voice) async {
    if (_controller.source != widget.source) return;
    final request = ++_request;
    final stop = _preview == voice;
    setState(() {
      _failed = null;
      _preview = stop ? null : voice;
    });
    if (stop) {
      await _controller.stopPreview();
      return;
    }
    final ok = await _controller.preview(voice);
    if (!mounted || request != _request) return;
    setState(() {
      _preview = null;
      if (!ok) _failed = voice;
    });
  }

  void _filter(VoidCallback update) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (_preview != null) {
      ++_request;
      _preview = null;
      unawaited(_controller.stopPreview());
    }
    _failed = null;
    setState(update);
  }

  void _chooseLanguage(String? language, [String? tag]) {
    _filter(() {
      _explicitLanguage = true;
      _language = language;
      _tag = tag;
      _languages = false;
      _search.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final zh = l.localeName == 'zh';
    final theme = Theme.of(context);
    final voices = _voices;
    final query = _search.text.trim().toLowerCase().replaceAll('_', '-');
    final rows = <WidgetBuilder>[];
    void heading(String title) {
      rows.add(
        (_) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 16, 4),
          child: Text(
            title,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ),
      );
    }

    void addVoice(
      SpeechVoice voice, {
      required bool first,
      bool recent = false,
    }) {
      if (!first) {
        rows.add(
          (_) => Divider(
            height: 1,
            thickness: 1,
            indent: 20,
            endIndent: 20,
            color: theme.colorScheme.outlineVariant,
          ),
        );
      }
      rows.add((_) => _row(voice, l, zh, recent: recent));
    }

    if (voices != null && voices.isNotEmpty) {
      if (_languages) {
        _languageRows(rows, voices, query, l, zh);
      } else {
        // 默认语言只用于浏览。用户手动选择语言后，搜索才限定在该语言内。
        final language = query.isNotEmpty && !_explicitLanguage
            ? null
            : _language;
        final label = _tag != null
            ? localeLabel(voices.firstWhere((v) => v.tag == _tag), zh)
            : language == null
            ? l.voiceAllLanguages
            : languageLabel(language, zh);
        final genders = voices.any((v) => v.gender != null);
        rows.add(
          (_) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.language, size: 18),
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(label, overflow: TextOverflow.ellipsis),
                      ),
                      const Icon(Icons.arrow_drop_down, size: 18),
                    ],
                  ),
                  labelPadding: const EdgeInsets.only(left: 4),
                  onPressed: () => _filter(() {
                    _search.clear();
                    _languages = true;
                  }),
                ),
                if (genders)
                  Wrap(
                    spacing: 4,
                    children: [
                      for (final choice in [
                        null,
                        SpeechGender.female,
                        SpeechGender.male,
                      ])
                        ChoiceChip(
                          labelPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                          ),
                          showCheckmark: false,
                          label: Text(_genderLabel(choice, l)),
                          selected: choice == _gender,
                          onSelected: (_) => _filter(() => _gender = choice),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        );
        final matches = <String, SpeechVoice>{};
        for (final v in voices) {
          if (language != null && v.language != language ||
              _tag != null && v.tag != _tag ||
              _gender != null && v.gender != _gender) {
            continue;
          }
          if (query.isNotEmpty && !_matches(v, query)) continue;
          matches[v.id] = v;
        }
        var hasRecent = false;
        for (final id in _controller.recentVoices) {
          final voice = matches.remove(id);
          if (voice == null) continue;
          if (!hasRecent) heading(l.voiceRecent);
          addVoice(voice, first: !hasRecent, recent: true);
          hasRecent = true;
        }
        final grouped = matches.values.toList()
          ..sort((a, b) {
            if (a.tag == b.tag) return a.name.compareTo(b.name);
            if (a.tag == _selected?.tag) return -1;
            if (b.tag == _selected?.tag) return 1;
            return a.tag.compareTo(b.tag);
          });
        String? previous;
        for (final voice in grouped) {
          final first = voice.tag != previous;
          if (first) heading(localeLabel(voice, zh));
          addVoice(voice, first: first);
          previous = voice.tag;
        }
      }
      if (rows.length == (_languages ? 0 : 1)) {
        rows.add(
          (_) => Column(
            children: [
              const SizedBox(height: 24),
              Text(l.voiceEmpty),
              TextButton(
                onPressed: () {
                  _gender = null;
                  _chooseLanguage(null);
                },
                child: Text(l.voiceReset),
              ),
            ],
          ),
        );
      }
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 6, 4),
          child: Row(
            children: [
              if (_languages)
                BackButton(onPressed: () => _chooseLanguage(_language, _tag)),
              Expanded(
                child: Text(
                  _languages ? l.voiceLanguages : l.voicePicker,
                  style: theme.textTheme.titleLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              CloseButton(onPressed: () => Navigator.pop(context)),
            ],
          ),
        ),
        if (voices != null && voices.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _search,
              onChanged: (_) => _filter(() {}),
              decoration: InputDecoration(
                filled: true,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                hintText: _languages ? l.voiceLanguages : l.voiceSearch,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: MaterialLocalizations.of(context)
                            .deleteButtonTooltip,
                        icon: const Icon(Icons.clear),
                        onPressed: () => _filter(_search.clear),
                      ),
              ),
            ),
          ),
        Expanded(
          child: voices == null
              ? const Center(child: CircularProgressIndicator())
              : voices.isEmpty
              ? Center(
                  child: TextButton.icon(
                    onPressed: () {
                      setState(() => _voices = null);
                      _load();
                    },
                    icon: const Icon(Icons.refresh),
                    label: Text(l.voiceUnavailable),
                  ),
                )
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.only(bottom: 16),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  itemCount: rows.length,
                  itemBuilder: (context, i) => rows[i](context),
                ),
        ),
      ],
    );
  }

  bool _matches(SpeechVoice voice, String query) =>
      '${voice.name} ${voice.id} ${voice.tag} ${_languagesText(voice)}'
          .toLowerCase()
          .replaceAll('_', '-')
          .contains(query);

  String _languagesText(SpeechVoice voice) =>
      '${languageLabel(voice.language, true)} ${languageLabel(voice.language, false)} ${localeLabel(voice, true)} ${localeLabel(voice, false)}';

  void _languageRows(
    List<WidgetBuilder> rows,
    List<SpeechVoice> voices,
    String query,
    AppLocalizations l,
    bool zh,
  ) {
    final groups = <String, Map<String, SpeechVoice>>{};
    for (final v in voices) {
      if (query.isNotEmpty &&
          !'${v.tag} ${_languagesText(v)}'.toLowerCase().contains(query)) {
        continue;
      }
      (groups[v.language] ??= {})[v.tag] = v;
    }
    void option(String label, String? language, [String? tag]) {
      final active = language == _language && tag == _tag;
      rows.add(
        (_) => ListTile(
          contentPadding: EdgeInsets.only(
            left: tag == null ? 20 : 40,
            right: 16,
          ),
          title: Text(label),
          selected: active,
          trailing: active ? const Icon(Icons.check) : null,
          onTap: () => _chooseLanguage(language, tag),
        ),
      );
    }

    if (query.isEmpty) option(l.voiceAllLanguages, null);
    final languages = groups.keys.toList()
      ..sort((a, b) => languageLabel(a, zh).compareTo(languageLabel(b, zh)));
    for (final code in languages) {
      final tags = groups[code]!;
      option(languageLabel(code, zh), code);
      if (tags.length > 1 || query.isNotEmpty || tags.containsKey(_tag)) {
        for (final v in tags.values) {
          option(localeLabel(v, zh), code, v.tag);
        }
      }
    }
  }

  String _genderLabel(SpeechGender? gender, AppLocalizations l) =>
      switch (gender) {
        null => l.voiceAll,
        SpeechGender.female => l.voiceFemale,
        SpeechGender.male => l.voiceMale,
      };

  Widget _row(
    SpeechVoice voice,
    AppLocalizations l,
    bool zh, {
    bool recent = false,
  }) {
    final active = voice == _selected;
    final playing = voice == _preview;
    final detail = [
      if (recent) localeLabel(voice, zh),
      if (voice.gender != null) _genderLabel(voice.gender, l),
      if (voice == _failed) l.voicePreviewFailed,
    ].join(' · ');
    return ListTile(
      selected: active,
      contentPadding: const EdgeInsets.only(left: 20, right: 12),
      titleTextStyle: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.w600),
      selectedTileColor: Theme.of(context).colorScheme.secondaryContainer
          .withValues(alpha: .45),
      title: Text(voice.name, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: detail.isEmpty ? null : Text(detail),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (active) const Icon(Icons.check, size: 20),
          IconButton(
            tooltip:
                '${playing ? l.voiceStop : l.voicePreview} · ${voice.name}',
            onPressed: () => _listen(voice),
            icon: Icon(playing ? Icons.stop_circle : Icons.play_circle_outline),
          ),
        ],
      ),
      onTap: () => Navigator.pop(context, voice.id),
    );
  }
}
