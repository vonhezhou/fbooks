import 'dart:async';

import 'package:fbooks/features/audio/presentation/playback_chrome.dart';
import 'package:fbooks/features/audio/presentation/media_overlay_player.dart';
import 'package:fbooks/features/audio/presentation/audio_player.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> showSpeechPlayer(BuildContext context, {SpeechQueueItem? start}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      clipBehavior: Clip.antiAlias,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => SpeechPlayer(start: start),
    );

class SpeechPlaybackHost extends ConsumerStatefulWidget {
  const SpeechPlaybackHost({
    super.key,
    required this.child,
    required this.onOpen,
    this.onAudioOpen,
    this.onOverlayOpen,
  });
  final Widget child;
  final FutureOr<void> Function() onOpen;
  final FutureOr<void> Function(String publicationId, String title)?
  onAudioOpen;
  final FutureOr<void> Function(String publicationId, String title)?
  onOverlayOpen;
  @override
  ConsumerState<SpeechPlaybackHost> createState() => _SpeechPlaybackHostState();
}

class _SpeechPlaybackHostState extends ConsumerState<SpeechPlaybackHost> {
  final _chrome = PlaybackChromeController();
  bool _collapsed = false;
  bool _panelOpen = false;
  Alignment? _floatingAlignment;
  final _floatingKey = GlobalKey();
  @override
  void dispose() {
    _chrome.dispose();
    super.dispose();
  }

  Future<void> _open(FutureOr<void> Function() callback) async {
    setState(() => _panelOpen = true);
    try {
      await callback();
    } finally {
      if (mounted) setState(() => _panelOpen = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(speechPlaybackProvider).asData?.value;
    final current = value?.current;
    final audio = ref.watch(audioPlaybackProvider).asData?.value;
    final overlay = ref.watch(mediaOverlayPlaybackProvider).asData?.value;
    final l10n = AppLocalizations.of(context);
    Widget? player;
    PlaybackToolbarControl? playback;
    if (overlay?.publicationId != null &&
        (overlay!.running ||
            (audio?.running != true && value?.running != true))) {
      playback = (
        running: overlay.running,
        playLabel: l10n.audioPlay,
        pauseLabel: l10n.audioPause,
        onToggle: () => overlay.running
            ? ref.read(mediaOverlayControllerProvider).pause()
            : ref.read(mediaOverlayControllerProvider).play(),
        onOpen: () => _open(
          () =>
              widget.onOverlayOpen?.call(overlay.publicationId!, overlay.title),
        ),
      );
      player = MediaOverlayMiniPlayer(value: overlay, onOpen: playback.onOpen);
    } else if (audio != null &&
        audio.track != null &&
        (audio.running || value?.running != true)) {
      playback = (
        running: audio.running,
        playLabel: l10n.audioPlay,
        pauseLabel: l10n.audioPause,
        onToggle: () => audio.running
            ? ref.read(audioControllerProvider).pause()
            : ref.read(audioControllerProvider).play(),
        onOpen: () => _open(
          () => widget.onAudioOpen?.call(
            audio.track!.publicationId,
            audio.bookTitle,
          ),
        ),
      );
      player = AudioMiniPlayer(value: audio, onOpen: playback.onOpen);
    } else if (current != null) {
      playback = (
        running: value!.running,
        playLabel: l10n.speechPlay,
        pauseLabel: l10n.speechPause,
        onToggle: () => value.running
            ? ref.read(speechControllerProvider).pause()
            : ref.read(speechControllerProvider).play(),
        onOpen: () => _open(widget.onOpen),
      );
      player = PlaybackControls(
        title: current.title,
        subtitle: speechStatus(context, value),
        running: value.running,
        icon: Icons.record_voice_over_outlined,
        playLabel: l10n.speechPlay,
        pauseLabel: l10n.speechPause,
        stopLabel: l10n.speechStop,
        onToggle: playback.onToggle,
        onStop: () => ref.read(speechControllerProvider).stop(),
        onOpen: playback.onOpen,
      );
    }
    return PlaybackChromeScope(
      controller: _chrome,
      playback: playback,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (player != null)
            ValueListenableBuilder(
              valueListenable: _chrome,
              builder: (context, layouts, _) {
                final readers = layouts.values.where((layout) => layout.active);
                final reader = readers.isEmpty ? null : readers.last;
                if (MediaQuery.viewInsetsOf(context).bottom > 0 ||
                    _panelOpen ||
                    reader?.selectionActive == true ||
                    (reader != null && !reader.visible)) {
                  return const SizedBox.shrink();
                }
                // 阅读页只允许留白中的胶囊，唤出工具栏也不展开底部播放条。
                final compact = reader != null || _collapsed;
                if (reader != null &&
                    (reader.controlsVisible || !reader.compactAvailable)) {
                  return const SizedBox.shrink();
                }
                final colors = Theme.of(context).colorScheme;
                final background = reader?.background;
                final scheme = background == null
                    ? colors
                    : ColorScheme.fromSeed(
                        seedColor: background,
                        brightness: ThemeData.estimateBrightnessForColor(
                          background,
                        ),
                        surface: background,
                      );
                return Positioned.fill(
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
                      child: LayoutBuilder(
                        builder: (context, constraints) => Align(
                          alignment: reader != null
                              ? Alignment.centerRight
                              : _floatingAlignment ??
                                    (compact
                                        ? Alignment.centerRight
                                        : Alignment.bottomCenter),
                          child: GestureDetector(
                            key: _floatingKey,
                            onPanUpdate: reader != null
                                ? null
                                : (details) {
                                    final size =
                                        _floatingKey.currentContext!.size!;
                                    final alignment =
                                        _floatingAlignment ??
                                        (compact
                                            ? Alignment.centerRight
                                            : Alignment.bottomCenter);
                                    final dx =
                                        constraints.maxWidth - size.width;
                                    final dy =
                                        constraints.maxHeight - size.height;
                                    setState(
                                      () => _floatingAlignment = Alignment(
                                        dx <= 0
                                            ? 0
                                            : (alignment.x +
                                                      2 * details.delta.dx / dx)
                                                  .clamp(-1, 1),
                                        dy <= 0
                                            ? 0
                                            : (alignment.y +
                                                      2 * details.delta.dy / dy)
                                                  .clamp(-1, 1),
                                      ),
                                    );
                                  },
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: compact ? 104 : 460,
                              ),
                              child: Theme(
                                data: Theme.of(context)
                                    .copyWith(colorScheme: scheme),
                                child: PlaybackChromeStyle(
                                  compact: compact,
                                  onCollapse: () =>
                                      setState(() => _collapsed = true),
                                  onExpand: reader != null
                                      ? null
                                      : () =>
                                            setState(() => _collapsed = false),
                                  child: player!,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

String speechStatus(BuildContext context, SpeechPlayback value) {
  final l10n = AppLocalizations.of(context);
  return switch (value.status) {
    SpeechPlaybackStatus.idle => l10n.speechTitle,
    SpeechPlaybackStatus.loading => l10n.loading,
    SpeechPlaybackStatus.playing => l10n.speechPlaying,
    SpeechPlaybackStatus.paused => l10n.speechPaused,
    SpeechPlaybackStatus.completed => l10n.speechCompleted,
    SpeechPlaybackStatus.failed => l10n.speechFailed,
  };
}

class SpeechPlayer extends ConsumerWidget {
  const SpeechPlayer({super.key, this.start});
  final SpeechQueueItem? start;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(speechControllerProvider);
    final state =
        ref.watch(speechPlaybackProvider).asData?.value ?? controller.state;
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .8,
      child: Material(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.speechTitle,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.close,
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (controller.onlineEngine != null)
                    SwitchListTile(
                      key: const Key('speech-edge'),
                      contentPadding: EdgeInsets.zero,
                      value: controller.online,
                      title: Text(l10n.speechEdge),
                      subtitle: Text(
                        controller.online
                            ? l10n.speechEdgeOff
                            : l10n.speechVoice,
                      ),
                      onChanged: (enabled) async {
                        if (!enabled) {
                          await controller.setOnline(false);
                          return;
                        }
                        final accepted = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: Text(l10n.speechEdgeConfirm),
                            content: Text(l10n.speechEdgePrivacy),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: Text(l10n.cancel),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(context, true),
                                child: Text(l10n.speechEdgeEnable),
                              ),
                            ],
                          ),
                        );
                        if (accepted == true && context.mounted) {
                          await controller.setOnline(true);
                        }
                      },
                    ),
                  if (start case final item?) ...[
                    FilledButton.icon(
                      onPressed: () => controller.add(item, play: true),
                      icon: const Icon(Icons.record_voice_over),
                      label: Text(l10n.speechFromHere),
                    ),
                    TextButton.icon(
                      onPressed: () => controller.add(item),
                      icon: const Icon(Icons.playlist_add),
                      label: Text(l10n.speechAddQueue),
                    ),
                  ],
                  Text(speechStatus(context, state)),
                  if (state.error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        controller.online
                            ? l10n.speechEdgeError
                            : '${l10n.speechErrorHint}\n${state.error}',
                        key: const Key('speech-error'),
                      ),
                    ),
                  if (state.current != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      state.current!.title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (state.passage.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          state.passage,
                          key: const Key('speech-passage'),
                        ),
                      ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          tooltip: l10n.speechPrevious,
                          onPressed: controller.previous,
                          icon: const Icon(Icons.skip_previous),
                        ),
                        IconButton(
                          tooltip: state.running
                              ? l10n.speechPause
                              : l10n.speechPlay,
                          onPressed: state.running
                              ? controller.pause
                              : controller.play,
                          icon: Icon(
                            state.running
                                ? Icons.pause_circle
                                : Icons.play_circle,
                          ),
                          iconSize: 40,
                        ),
                        IconButton(
                          tooltip: l10n.speechNext,
                          onPressed: controller.next,
                          icon: const Icon(Icons.skip_next),
                        ),
                        IconButton(
                          tooltip: l10n.speechStop,
                          onPressed: controller.stop,
                          icon: const Icon(Icons.stop),
                        ),
                      ],
                    ),
                  ],
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.speechFollow),
                    value: controller.follow,
                    onChanged: controller.setFollow,
                  ),
                  Text(l10n.speechRate),
                  Slider(
                    value: state.checkpoint.rate,
                    min: .1,
                    max: 1,
                    divisions: 9,
                    label: state.checkpoint.rate.toStringAsFixed(1),
                    onChanged: (rate) => controller.configure(rate: rate),
                  ),
                  if (state.voices.isNotEmpty)
                    DropdownButtonFormField<String>(
                      key: ValueKey(controller.selectedVoice),
                      isExpanded: true,
                      initialValue:
                          state.voices.any(
                            (v) => v.id == controller.selectedVoice,
                          )
                          ? controller.selectedVoice
                          : null,
                      decoration: InputDecoration(
                        labelText: controller.online
                            ? l10n.speechEdge
                            : l10n.speechVoice,
                      ),
                      hint: Text(
                        controller.online
                            ? state.voices.first.name
                            : l10n.speechSystemVoice,
                      ),
                      items: [
                        for (final voice in state.voices)
                          DropdownMenuItem(
                            value: voice.id,
                            child: Text(
                              '${voice.locale} · ${voice.name}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (id) {
                        if (id != null) controller.configure(voiceId: id);
                      },
                    ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.speechQueue,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  for (var i = 0; i < state.checkpoint.queue.length; i++)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      selected: i == state.checkpoint.index,
                      leading: Icon(
                        i == state.checkpoint.index
                            ? Icons.volume_up
                            : Icons.menu_book,
                      ),
                      title: Text(state.checkpoint.queue[i].title),
                      onTap: () => controller.select(i),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
