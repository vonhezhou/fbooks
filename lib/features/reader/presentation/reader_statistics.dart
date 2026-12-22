import 'dart:async';

import 'package:fbooks/features/reader/presentation/reader_pane_scope.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/statistics/reading_statistics_coordinator.dart';
import 'package:fbooks/application/statistics/reading_statistics_clock.dart';
import 'package:fbooks/application/statistics/reading_statistics_writer.dart';
import 'package:fbooks/application/statistics/reading_timer.dart';
import 'package:fbooks/domain/statistics/reading_statistics.dart';
import 'package:fbooks/features/settings/presentation/reading_statistics_settings.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

class ReaderStatistics extends ConsumerStatefulWidget {
  const ReaderStatistics({
    super.key,
    required this.publicationId,
    required this.child,
  });
  final String publicationId;
  final Widget child;
  @override
  ConsumerState<ReaderStatistics> createState() => ReaderStatisticsState();
}

class ReaderStatisticsState extends ConsumerState<ReaderStatistics>
    with WidgetsBindingObserver {
  late final ReadingStatisticsClock _clock;
  late final ReadingStatisticsRepository _repository;
  late final ReadingStatisticsWriter _writer;
  late final void Function() _detach;
  StreamSubscription<int>? _generations;
  Timer? _timer;
  ReadingTimer? _core;
  ReadingStatisticsPosition? _latest;
  ReadingStatisticsPreferences _preferences =
      const ReadingStatisticsPreferences();
  bool _visible = false;
  bool _paneActive = true;
  bool _lifecycleVisible = true;
  bool _loadFailed = false;
  bool _positionReady = false;
  int _observedGeneration = 0;
  int _seconds = 0;
  final _updates = ValueNotifier<int>(0);

  void _changed(VoidCallback change) {
    change();
    if (mounted) _updates.value++;
  }

  ReadingTimer? get timer => _core;
  ReadingSessionRecord? get record =>
      _core?.snapshot(_clock.elapsed, _clock.now);

  @override
  void initState() {
    super.initState();
    _clock = ref.read(readingStatisticsClockProvider);
    _repository = ref.read(readingStatisticsRepositoryProvider);
    _writer = ref.read(readingStatisticsWriterProvider);
    _detach = ref
        .read(readingStatisticsCoordinatorProvider)
        .attach(
          widget.publicationId,
          ReadingStatisticsObserver(
            onPosition: _position,
            onActivity: activity,
            onUnavailable: () {
              _positionReady = false;
              _core?.unavailable(_clock.elapsed, _clock.now);
            },
          ),
        );
    _lifecycleVisible =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    FocusManager.instance.addEarlyKeyEventHandler(_keyActivity);
    unawaited(_load());
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      _core?.advance(_clock.elapsed, _clock.now);
      if (++_seconds % 5 == 0) _save();
      _changed(() {});
    });
  }

  void _watchGeneration() {
    unawaited(_generations?.cancel());
    _generations = _repository.watchGeneration().listen(
      (generation) {
        if (generation > _observedGeneration) _observedGeneration = generation;
        if (_core != null && _core!.generation < generation && mounted) {
          _changed(() => _reset(generation));
        }
      },
      onError: (Object _) {
        if (mounted) _changed(() => _loadFailed = true);
      },
    );
  }

  Future<void> _load() async {
    try {
      final values = await Future.wait<Object>([
        ref.read(readingStatisticsPreferencesProvider.future),
        _repository.generation(),
      ]);
      if (!mounted) return;
      _changed(() {
        _preferences = values[0] as ReadingStatisticsPreferences;
        _loadFailed = false;
        final generation = (values[1] as int) > _observedGeneration
            ? values[1] as int
            : _observedGeneration;
        if (_core == null || _core!.generation < generation) {
          _reset(generation);
        } else {
          _core!.configure(
            Duration(minutes: _preferences.idleMinutes),
            _clock.elapsed,
            _clock.now,
          );
        }
      });
      _watchGeneration();
    } catch (_) {
      if (mounted) _changed(() => _loadFailed = true);
    }
  }

  void _reset(int generation) {
    final manual = _core?.manualPaused ?? false;
    final now = _clock.elapsed;
    final wall = _clock.now;
    _core = ReadingTimer(
      id: const Uuid().v4(),
      publicationId: widget.publicationId,
      generation: generation,
      startedAt: wall,
      now: now,
      idleTimeout: Duration(minutes: _preferences.idleMinutes),
    );
    _core!.visibility(_visible, now, wall);
    if (_latest != null && _positionReady) _core!.position(_latest!, now, wall);
    if (manual) _core!.pause(now, wall);
  }

  void _position(ReadingStatisticsPosition value) {
    _latest = value;
    _positionReady = true;
    _core?.position(value, _clock.elapsed, _clock.now);
  }

  void activity() {
    _core?.activity(_clock.elapsed, _clock.now);
  }

  KeyEventResult _keyActivity(KeyEvent event) {
    if (!_visible || event is KeyUpEvent) return KeyEventResult.ignored;
    final focus = FocusManager.instance.primaryFocus?.context;
    if (focus?.widget is EditableText ||
        focus?.findAncestorWidgetOfExactType<EditableText>() != null) {
      return KeyEventResult.ignored;
    }
    if (!{
      LogicalKeyboardKey.controlLeft,
      LogicalKeyboardKey.controlRight,
      LogicalKeyboardKey.shiftLeft,
      LogicalKeyboardKey.shiftRight,
      LogicalKeyboardKey.altLeft,
      LogicalKeyboardKey.altRight,
      LogicalKeyboardKey.metaLeft,
      LogicalKeyboardKey.metaRight,
    }.contains(event.logicalKey)) {
      activity();
    }
    return KeyEventResult.ignored;
  }

  void _visibility() {
    _visible =
        _lifecycleVisible &&
        _paneActive &&
        ModalRoute.of(context)?.isCurrent != false;
    _core?.visibility(_visible, _clock.elapsed, _clock.now);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final wasActive = _paneActive;
    _paneActive = ReaderPaneScope.isActive(context);
    _visibility();
    if (!wasActive && _paneActive && _visible) activity();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycleVisible = state == AppLifecycleState.resumed;
    _visibility();
    _save();
    if (mounted) _changed(() {});
  }

  void _save() {
    final value = record;
    if (value != null) unawaited(_writer.submit(value));
  }

  void pause() {
    _core?.pause(_clock.elapsed, _clock.now);
    _save();
    if (mounted) _changed(() {});
  }

  void resume() {
    _core?.resume(_clock.elapsed, _clock.now);
    if (mounted) _changed(() {});
  }

  @override
  void dispose() {
    _core?.visibility(false, _clock.elapsed, _clock.now);
    _save();
    _detach();
    _timer?.cancel();
    unawaited(_generations?.cancel());
    FocusManager.instance.removeEarlyKeyEventHandler(_keyActivity);
    WidgetsBinding.instance.removeObserver(this);
    _updates.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(readingStatisticsPreferencesProvider, (_, next) {
      if (next.asData?.value case final preferences?) {
        _preferences = preferences;
        _core?.configure(
          Duration(minutes: preferences.idleMinutes),
          _clock.elapsed,
          _clock.now,
        );
      }
    });
    return Listener(
      onPointerDown: (_) => activity(),
      onPointerSignal: (event) {
        if (event is PointerScrollEvent) activity();
      },
      child: _ReaderStatisticsScope(
        state: this,
        notifier: _updates,
        child: widget.child,
      ),
    );
  }

  String _label(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_loadFailed) return l10n.readingStatsUnavailable;
    if (_core != null && _writer.failed(_core!.id)) {
      return l10n.readingStatsSavePending;
    }
    return switch (_core?.status ?? ReadingTimerStatus.preparing) {
      ReadingTimerStatus.preparing => l10n.readingTimerPreparing,
      ReadingTimerStatus.counting => l10n.readingTimerCounting,
      ReadingTimerStatus.idle => l10n.readingTimerIdle,
      ReadingTimerStatus.manualPause => l10n.readingTimerManualPause,
      ReadingTimerStatus.waiting => l10n.readingTimerWaiting,
    };
  }

  Future<void> _show(BuildContext context) async {
    _save();
    if (_loadFailed) {
      ref.invalidate(readingStatisticsPreferencesProvider);
      await _load();
      return;
    }
    if (_core != null && _writer.failed(_core!.id)) await _writer.flush();
    if (!context.mounted || !mounted) return;
    await showReadingStatistics(
      context,
      publicationId: widget.publicationId,
      currentSession: () => record,
      sessionControls: ValueListenableBuilder(
        valueListenable: _updates,
        builder: (context, _, _) {
          final l10n = AppLocalizations.of(context);
          final paused = _core?.manualPaused ?? false;
          final theme = Theme.of(context);
          return Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 8,
            spacing: 8,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.readingCurrentSession,
                    style: theme.textTheme.labelLarge,
                  ),
                  Text(
                    formatReadingDuration(
                      Duration(milliseconds: record?.durationMs ?? 0),
                    ),
                    style: theme.textTheme.headlineLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(_label(context), style: theme.textTheme.bodySmall),
                ],
              ),
              FilledButton(
                key: const Key('reading-timer-toggle'),
                onPressed: _core == null ? null : (paused ? resume : pause),
                child: Text(
                  paused ? l10n.readingTimerResume : l10n.readingTimerPause,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ReaderStatisticsScope extends InheritedNotifier<ValueNotifier<int>> {
  const _ReaderStatisticsScope({
    required this.state,
    required super.notifier,
    required super.child,
  });
  final ReaderStatisticsState state;
}

class ReaderTimerButton extends StatelessWidget {
  const ReaderTimerButton({
    super.key,
    this.foregroundColor,
    this.compact = false,
  });
  final bool compact;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final state = context
        .dependOnInheritedWidgetOfExactType<_ReaderStatisticsScope>()
        ?.state;
    if (state == null) return const SizedBox.shrink();
    final failed =
        state._loadFailed ||
        (state._core != null && state._writer.failed(state._core!.id));
    final duration = formatReadingDuration(
      Duration(milliseconds: state.record?.durationMs ?? 0),
    );
    final icon = Icon(
      failed
          ? Icons.sync_problem
          : state._core?.manualPaused == true
          ? Icons.timer_off_outlined
          : Icons.timer_outlined,
      size: 17,
    );
    final description = '${state._label(context)} $duration';
    if (compact) {
      // 描述属于实际可操作按钮，不能合入工具栏父节点。
      return IconButton(
        key: const Key('reading-timer-status'),
        tooltip: description,
        color: foregroundColor,
        onPressed: () => state._show(context),
        icon: icon,
      );
    }
    return Tooltip(
      message: description,
      excludeFromSemantics: true,
      child: TextButton.icon(
        key: const Key('reading-timer-status'),
        style: TextButton.styleFrom(
          foregroundColor: foregroundColor,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
        onPressed: () => state._show(context),
        icon: icon,
        label: Text(
          duration,
          semanticsLabel: description,
          style: const TextStyle(fontSize: 12),
        ),
      ),
    );
  }
}
