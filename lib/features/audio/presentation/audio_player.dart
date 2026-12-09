import 'package:fbooks/features/audio/presentation/audio_organization_page.dart';
import 'package:fbooks/features/audio/presentation/playback_chrome.dart';

import 'dart:async';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/domain/audio/audio_chapter.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> showAudioPlayer(
  BuildContext context, {
  required String publicationId,
  required String title,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  clipBehavior: Clip.antiAlias,
  useSafeArea: true,
  constraints: const BoxConstraints(maxWidth: 640),
  builder: (_) => AudioPlayerPanel(publicationId: publicationId, title: title),
);

String audioTime(Duration duration) {
  final seconds = duration.inSeconds;
  final minutes = seconds ~/ 60;
  return '${minutes ~/ 60}:${(minutes % 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
}

String audioStatus(AppLocalizations l10n, AudioPlaybackStatus status) =>
    switch (status) {
      AudioPlaybackStatus.idle => l10n.audioTitle,
      AudioPlaybackStatus.loading => l10n.loading,
      AudioPlaybackStatus.playing => l10n.audioPlaying,
      AudioPlaybackStatus.paused => l10n.audioPaused,
      AudioPlaybackStatus.completed => l10n.audioCompleted,
      AudioPlaybackStatus.failed => l10n.audioFailedStatus,
    };

class AudioMiniPlayer extends ConsumerWidget {
  const AudioMiniPlayer({super.key, required this.value, required this.onOpen});
  final AudioPlayback value;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return PlaybackControls(
      title: value.bookTitle,
      subtitle:
          '${value.canSeek ? audioStatus(l10n, value.status) : l10n.audioStartOnly} · ${audioTime(value.position)}',
      running: value.running,
      playLabel: l10n.audioPlay,
      pauseLabel: l10n.audioPause,
      stopLabel: l10n.audioStop,
      onToggle: () => value.running
          ? ref.read(audioControllerProvider).pause()
          : ref.read(audioControllerProvider).play(),
      onStop: () => ref.read(audioControllerProvider).stop(),
      onOpen: onOpen,
    );
  }
}

class AudioPlayerPanel extends ConsumerStatefulWidget {
  const AudioPlayerPanel({
    super.key,
    required this.publicationId,
    required this.title,
    this.embedded = false,
  });
  final String publicationId;
  final String title;
  final bool embedded;
  @override
  ConsumerState<AudioPlayerPanel> createState() => _AudioPlayerPanelState();
}

class _AudioPlayerPanelState extends ConsumerState<AudioPlayerPanel> {
  bool _busy = false;
  Object? _error;
  double? _seek;
  @override
  void initState() {
    super.initState();
    unawaited(ref.read(audioControllerProvider).initialize());
  }

  Future<void> _import() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final candidates = await ref.read(audioPickerProvider).pick();
      if (candidates.isNotEmpty) {
        await ref
            .read(localAudioImporterProvider)
            .import(widget.publicationId, candidates);
      }
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restart(AudioTrack track) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final controller = ref.read(audioControllerProvider);
      if (track.isPrimary) {
        await controller.stop();
        await ref
            .read(audioPublicationTracksProvider)
            .prepare(widget.publicationId, restart: true);
      }
      await controller.select(track.id, fromStart: true);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(AudioTrack track) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final controller = ref.read(audioControllerProvider);
      if (controller.state.track?.id == track.id) await controller.stop();
      final removed = await ref
          .read(audioTrackRepositoryProvider)
          .delete(widget.publicationId, track.id);
      if (removed?.location case final location?) {
        await ref.read(managedAssetStoreProvider).delete(location);
      }
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _seekTo(double value) async {
    await ref
        .read(audioControllerProvider)
        .seek(Duration(milliseconds: value.round()));
    if (mounted) setState(() => _seek = null);
  }

  Widget _positionSlider(AudioPlayback state) {
    final max = state.duration.inMilliseconds > 0
        ? state.duration.inMilliseconds.toDouble()
        : 1.0;
    final value = (_seek ?? state.position.inMilliseconds.toDouble())
        .clamp(0, max)
        .toDouble();
    final enabled =
        state.canSeek && state.status != AudioPlaybackStatus.loading;
    // iOS 避开 Material 值浮层的语义嫁接，防止重开播放器后原生控件消失。
    final nativeSlider = Theme.of(context).platform == TargetPlatform.iOS;
    final createSlider = nativeSlider ? Slider.adaptive : Slider.new;
    final slider = createSlider(
      key: const Key('audio-position'),
      value: value,
      max: max,
      onChanged: enabled ? (value) => setState(() => _seek = value) : null,
      onChangeEnd: enabled ? _seekTo : null,
    );
    if (!nativeSlider) return slider;
    // Cupertino 的语义增减只触发 onChanged，须直接提交；步长沿用 iOS 的 10%。
    return MergeSemantics(
      child: Semantics(
        onIncrease: enabled
            ? () => unawaited(_seekTo((value + max * .1).clamp(0, max)))
            : null,
        onDecrease: enabled
            ? () => unawaited(_seekTo((value - max * .1).clamp(0, max)))
            : null,
        child: slider,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = ref.watch(audioControllerProvider);
    final state =
        ref.watch(audioPlaybackProvider).asData?.value ?? controller.state;
    final tracks = ref.watch(audioTracksProvider(widget.publicationId));
    final selected = state.track?.publicationId == widget.publicationId;
    final currentIndex = state.tracks.indexWhere(
      (track) => track.id == state.track?.id,
    );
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
      height: widget.embedded ? null : MediaQuery.sizeOf(context).height * .85,
      child: Material(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.embedded)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.audioTitle,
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
                  if (!widget.embedded)
                    Text(
                      widget.title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    key: const Key('audio-import'),
                    onPressed: _busy ? null : _import,
                    icon: const Icon(Icons.audio_file_outlined),
                    label: Text(l10n.audioImport),
                  ),
                  Text(l10n.audioPairingHint),
                  if (_busy) const LinearProgressIndicator(),
                  if (_error != null)
                    Text(
                      '${l10n.audioFailed}\n$_error',
                      key: const Key('audio-import-error'),
                    ),
                  if (selected) ...[
                    const SizedBox(height: 16),
                    Text(state.track!.title),
                    if (!state.canSeek)
                      Text(
                        l10n.audioStartOnlyHint,
                        key: const Key('audio-start-only-hint'),
                      ),
                    Text(
                      '${audioTime(state.position)} / ${audioTime(state.duration)}',
                    ),
                    _positionSlider(state),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          tooltip: l10n.audioPreviousTrack,
                          onPressed: currentIndex > 0
                              ? controller.previous
                              : null,
                          icon: const Icon(Icons.skip_previous),
                        ),
                        IconButton(
                          tooltip: state.running
                              ? l10n.audioPause
                              : l10n.audioPlay,
                          onPressed: () => state.running
                              ? controller.pause()
                              : controller.play(),
                          icon: Icon(
                            state.running
                                ? Icons.pause_circle
                                : Icons.play_circle,
                          ),
                          iconSize: 40,
                        ),
                        IconButton(
                          tooltip: l10n.audioNextTrack,
                          onPressed: currentIndex + 1 < state.tracks.length
                              ? controller.next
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
                    if (state.error != null)
                      Text(
                        '${l10n.audioFailed}\n${state.error}',
                        key: const Key('audio-playback-error'),
                      ),
                    AudioChapterNavigation(value: state),
                  ],
                  tracks.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (error, _) => TextButton(
                      onPressed: () => ref.invalidate(
                        audioTracksProvider(widget.publicationId),
                      ),
                      child: Text(l10n.retry),
                    ),
                    data: (items) => items.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(20),
                            child: Text(l10n.audioEmpty),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                l10n.audioTracksCount(items.length),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: TextButton.icon(
                                  onPressed: _busy
                                      ? null
                                      : () => Navigator.push(
                                          context,
                                          MaterialPageRoute<void>(
                                            builder: (_) =>
                                                AudioOrganizationPage(
                                                  publicationId:
                                                      widget.publicationId,
                                                  title: widget.title,
                                                ),
                                          ),
                                        ),
                                  icon: const Icon(Icons.sort),
                                  label: Text(l10n.audioOrganizeTracks),
                                ),
                              ),
                              for (final track in items)
                                ListTile(
                                  key: ValueKey('audio-track-${track.id}'),
                                  selected: state.track?.id == track.id,
                                  leading: const Icon(Icons.headphones),
                                  title: Text(track.title),
                                  subtitle: state.track?.id == track.id
                                      ? null
                                      : Text(
                                          '${audioTime(track.position)} / ${audioTime(track.duration)}',
                                        ),
                                  onTap: _busy
                                      ? null
                                      : () => controller.select(track.id),
                                  trailing: PopupMenuButton<String>(
                                    enabled: !_busy,
                                    onSelected: (value) {
                                      if (value == 'restart') {
                                        _restart(track);
                                      } else {
                                        _delete(track);
                                      }
                                    },
                                    itemBuilder: (_) => [
                                      PopupMenuItem(
                                        value: 'restart',
                                        child: Text(l10n.audioRestart),
                                      ),
                                      if (!track.isPrimary)
                                        PopupMenuItem(
                                          value: 'delete',
                                          child: Text(l10n.delete),
                                        ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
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

class AudioChapterNavigation extends ConsumerWidget {
  const AudioChapterNavigation({super.key, required this.value});
  final AudioPlayback value;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final track = value.track;
    final file = track?.location;
    if (track == null || file == null) return const SizedBox.shrink();
    final key = (file: file, revision: track.revision);
    final provider = audioChaptersProvider(key);
    final l10n = AppLocalizations.of(context);
    return ref
        .watch(provider)
        .when(
          loading: () => const LinearProgressIndicator(),
          error: (error, _) => TextButton.icon(
            key: const Key('audio-chapters-retry'),
            onPressed: () => ref.invalidate(provider),
            icon: const Icon(Icons.refresh),
            label: Text('${l10n.tableOfContents} · ${l10n.retry}'),
          ),
          data: (items) {
            final chapters = items
                .where((chapter) => chapter.start < value.duration)
                .toList();
            if (chapters.isEmpty) return const SizedBox.shrink();
            // 章节解析可带亚毫秒尾数，播放器跳转和保存使用毫秒时钟。
            // 按同一精度判定归属，暂停跳章后无需播放推进才刷新目录。
            final current = chapters.lastIndexWhere(
              (chapter) =>
                  chapter.start.inMilliseconds <= value.position.inMilliseconds,
            );
            return OutlinedButton.icon(
              key: const Key('audio-chapters'),
              onPressed:
                  !value.canSeek || value.status == AudioPlaybackStatus.loading
                  ? null
                  : () async {
                      final chapter = await showModalBottomSheet<AudioChapter>(
                        context: context,
                        useSafeArea: true,
                        isScrollControlled: true,
                        constraints: const BoxConstraints(maxWidth: 640),
                        builder: (context) => SizedBox(
                          height: MediaQuery.sizeOf(context).height * .7,
                          child: Column(
                            children: [
                              ListTile(
                                title: Text(l10n.tableOfContents),
                                trailing: IconButton(
                                  tooltip: l10n.closeTableOfContents,
                                  onPressed: () => Navigator.pop(context),
                                  icon: const Icon(Icons.close),
                                ),
                              ),
                              Expanded(
                                child: ListView.builder(
                                  itemCount: chapters.length,
                                  itemBuilder: (context, index) {
                                    final chapter = chapters[index];
                                    return ListTile(
                                      key: ValueKey('audio-chapter-$index'),
                                      selected: index == current,
                                      title: Text(
                                        chapter.title.trim().isEmpty
                                            ? l10n.chapterNumber(index + 1)
                                            : chapter.title,
                                      ),
                                      subtitle: Text(audioTime(chapter.start)),
                                      onTap: () =>
                                          Navigator.pop(context, chapter),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                      if (chapter == null || !context.mounted) return;
                      final controller = ref.read(audioControllerProvider);
                      if (controller.state.track?.id == track.id &&
                          controller.state.track?.revision == track.revision) {
                        await controller.seek(chapter.start);
                      }
                    },
              icon: const Icon(Icons.list),
              label: Text(
                current < 0
                    ? l10n.tableOfContents
                    : '${l10n.tableOfContents} · ${chapters[current].title.trim().isEmpty ? l10n.chapterNumber(current + 1) : chapters[current].title}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            );
          },
        );
  }
}
