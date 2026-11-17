import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/audio/media_overlay.dart';
import 'package:fbooks/features/audio/presentation/audio_player.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> showMediaOverlayPlayer(
  BuildContext context, {
  required String publicationId,
  required String title,
}) => showModalBottomSheet<void>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  constraints: const BoxConstraints(maxWidth: 640),
  builder: (_) =>
      MediaOverlayPlayer(publicationId: publicationId, title: title),
);

class MediaOverlayMiniPlayer extends ConsumerWidget {
  const MediaOverlayMiniPlayer({
    super.key,
    required this.value,
    required this.onOpen,
  });
  final MediaOverlayPlayback value;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final controller = ref.read(mediaOverlayControllerProvider);
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 52,
          child: Row(
            children: [
              IconButton(
                tooltip: value.running ? l10n.audioPause : l10n.audioPlay,
                icon: Icon(value.running ? Icons.pause : Icons.play_arrow),
                onPressed: () =>
                    value.running ? controller.pause() : controller.play(),
              ),
              Expanded(
                child: InkWell(
                  onTap: onOpen,
                  child: Text(
                    '${l10n.mediaOverlayTitle} · ${value.title} · ${audioStatus(l10n, value.status)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              IconButton(
                tooltip: l10n.audioStop,
                icon: const Icon(Icons.close),
                onPressed: controller.stop,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MediaOverlayPlayer extends ConsumerStatefulWidget {
  const MediaOverlayPlayer({
    super.key,
    required this.publicationId,
    required this.title,
  });
  final String publicationId;
  final String title;
  @override
  ConsumerState<MediaOverlayPlayer> createState() => _MediaOverlayPlayerState();
}

class _MediaOverlayPlayerState extends ConsumerState<MediaOverlayPlayer> {
  double? _seek;
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = ref.watch(mediaOverlayControllerProvider);
    final state =
        ref.watch(mediaOverlayPlaybackProvider).asData?.value ??
        controller.state;
    final selected = state.publicationId == widget.publicationId;
    final cue = selected ? state.cue : null;
    final rates = <double>{
      .5,
      .75,
      1,
      1.25,
      1.5,
      2,
      2.5,
      3,
      state.rate,
    }.toList()..sort();
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .75,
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
                      l10n.mediaOverlayTitle,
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
                  Text(
                    widget.title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (selected && state.error != null)
                    Text(
                      '${l10n.audioFailed}\n${state.error}',
                      key: const Key('overlay-error'),
                    ),
                  if (selected && state.status == AudioPlaybackStatus.loading)
                    const LinearProgressIndicator(),
                  if (cue == null)
                    FilledButton(
                      key: const Key('overlay-start'),
                      onPressed: selected && state.running
                          ? null
                          : () => controller.start(widget.publicationId),
                      child: Text(l10n.mediaOverlayStart),
                    ),
                  if (cue != null) ...[
                    Text(
                      '${l10n.mediaOverlayCue} ${state.cueIndex + 1} / ${state.plan!.cues.length}',
                    ),
                    Text(audioStatus(l10n, state.status)),
                    if (cue.text.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(cue.text),
                      ),
                    Text(
                      '${audioTime(state.position - cue.begin)} / ${audioTime(state.end > cue.begin ? state.end - cue.begin : Duration.zero)}',
                    ),
                    Slider(
                      key: const Key('overlay-position'),
                      min: cue.begin.inMilliseconds.toDouble(),
                      max: state.end > cue.begin
                          ? state.end.inMilliseconds.toDouble()
                          : cue.begin.inMilliseconds.toDouble() + 1,
                      value: (_seek ?? state.position.inMilliseconds.toDouble())
                          .clamp(
                            cue.begin.inMilliseconds.toDouble(),
                            state.end > cue.begin
                                ? state.end.inMilliseconds.toDouble()
                                : cue.begin.inMilliseconds.toDouble() + 1,
                          ),
                      onChanged: state.status == AudioPlaybackStatus.loading
                          ? null
                          : (value) => setState(() => _seek = value),
                      onChangeEnd: (value) async {
                        await controller.seek(
                          Duration(milliseconds: value.round()),
                        );
                        if (mounted) setState(() => _seek = null);
                      },
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          tooltip: l10n.audioPreviousTrack,
                          onPressed: state.cueIndex > 0
                              ? controller.previousCue
                              : null,
                          icon: const Icon(Icons.skip_previous),
                        ),
                        IconButton(
                          tooltip: state.running
                              ? l10n.audioPause
                              : l10n.audioPlay,
                          iconSize: 40,
                          onPressed: () => state.running
                              ? controller.pause()
                              : controller.play(),
                          icon: Icon(
                            state.running
                                ? Icons.pause_circle
                                : Icons.play_circle,
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.audioNextTrack,
                          onPressed:
                              state.cueIndex + 1 < state.plan!.cues.length
                              ? controller.nextCue
                              : null,
                          icon: const Icon(Icons.skip_next),
                        ),
                        DropdownButton<double>(
                          value: state.rate,
                          items: [
                            for (final rate in rates)
                              DropdownMenuItem(
                                value: rate,
                                child: Text('$rate×'),
                              ),
                          ],
                          onChanged: (value) {
                            if (value != null) controller.setRate(value);
                          },
                        ),
                      ],
                    ),
                  ],
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.mediaOverlayFollow),
                    value: state.follow,
                    onChanged: selected ? controller.setFollow : null,
                  ),
                  TextButton(
                    key: const Key('overlay-restart'),
                    onPressed:
                        selected && state.status == AudioPlaybackStatus.loading
                        ? null
                        : () => controller.start(
                            widget.publicationId,
                            fromStart: true,
                          ),
                    child: Text(l10n.mediaOverlayRestart),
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
