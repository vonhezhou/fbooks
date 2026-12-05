import 'package:fbooks/features/audio/presentation/playback_chrome.dart';
import 'package:fbooks/domain/reading/reader_hardware_keys.dart';
import 'package:logging/logging.dart';

import 'dart:async';
import 'dart:math' as math;

import 'package:fbooks/features/reader/presentation/reader_pane_scope.dart';
import 'package:fbooks/features/reader/presentation/reader_statistics.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/domain/reading/reader_assistance_preferences.dart';
import 'package:fbooks/features/reader/presentation/reader_settings_surface.dart';
import 'package:fbooks/features/shared/presentation/fbooks_dialog.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum ReaderScrollResult { moved, waiting, end }

Map<ReaderCommand, List<ReaderShortcut>> readerShortcuts(
  ReaderAssistancePreferences value, {
  bool rightToLeft = false,
}) {
  final defaults = <ReaderCommand, List<ReaderShortcut>>{
    ReaderCommand.previous: [
      ReaderShortcut(
        (rightToLeft
                ? LogicalKeyboardKey.arrowRight
                : LogicalKeyboardKey.arrowLeft)
            .keyId,
      ),
      ReaderShortcut(LogicalKeyboardKey.pageUp.keyId),
    ],
    ReaderCommand.next: [
      ReaderShortcut(
        (rightToLeft
                ? LogicalKeyboardKey.arrowLeft
                : LogicalKeyboardKey.arrowRight)
            .keyId,
      ),
      ReaderShortcut(LogicalKeyboardKey.pageDown.keyId),
    ],
    ReaderCommand.autoScroll: [ReaderShortcut(LogicalKeyboardKey.keyA.keyId)],
    ReaderCommand.ruler: [ReaderShortcut(LogicalKeyboardKey.keyR.keyId)],
    ReaderCommand.focus: [ReaderShortcut(LogicalKeyboardKey.keyF.keyId)],
  };
  final configured = value.shortcuts.values.expand((keys) => keys).toSet();
  return {
    for (final entry in defaults.entries)
      entry.key:
          value.shortcuts[entry.key] ??
          entry.value.where((key) => !configured.contains(key)).toList(),
  };
}

ReaderShortcut shortcutForEvent(KeyEvent event) =>
    shortcutForKey(event.logicalKey);

ReaderShortcut shortcutForKey(LogicalKeyboardKey key) => ReaderShortcut(
  key.keyId,
  control: HardwareKeyboard.instance.isControlPressed,
  alt: HardwareKeyboard.instance.isAltPressed,
  shift: HardwareKeyboard.instance.isShiftPressed,
  meta: HardwareKeyboard.instance.isMetaPressed,
);

String shortcutLabel(ReaderShortcut key) => [
  if (key.control) 'Ctrl',
  if (key.alt) 'Alt',
  if (key.shift) 'Shift',
  if (key.meta) 'Meta',
  LogicalKeyboardKey(key.keyId).keyLabel,
].join(' + ');

String commandLabel(AppLocalizations l10n, ReaderCommand command) =>
    switch (command) {
      ReaderCommand.previous => l10n.previousPage,
      ReaderCommand.next => l10n.nextPage,
      ReaderCommand.autoScroll => l10n.readerAutoScroll,
      ReaderCommand.ruler => l10n.readerRuler,
      ReaderCommand.focus => l10n.readerFocusBand,
    };

class ReaderAssistance extends ConsumerStatefulWidget {
  const ReaderAssistance({
    super.key,
    required this.child,
    required this.onPrevious,
    required this.onNext,
    this.scrollBy,
    this.rightToLeft = false,
    this.layoutIdentity,
    this.onResetZoom,
    this.controlsVisible = false,
    this.selectionActive = false,
    this.playbackCompactAvailable = false,
    this.playbackBackground,
    this.canNavigate = true,
    this.publicationId,
  });
  final Widget child;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ReaderScrollResult Function(double distance)? scrollBy;
  final bool rightToLeft;
  final Object? layoutIdentity;
  final VoidCallback? onResetZoom;
  final bool controlsVisible;
  final bool selectionActive;
  final bool playbackCompactAvailable;
  final Color? playbackBackground;
  final bool canNavigate;
  final String? publicationId;

  static ReaderAssistanceState? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_AssistanceScope>()?.state;
  @override
  ConsumerState<ReaderAssistance> createState() => ReaderAssistanceState();
}

class ReaderAssistanceState extends ConsumerState<ReaderAssistance>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final ReaderHardwareKeys _hardware;
  ModalRoute<dynamic>? _readerRoute;
  bool _hardwareSyncScheduled = false;
  bool _hardwareErrorShown = false;
  late final Ticker _ticker;
  final _focusNode = FocusNode();
  Duration? _lastTick;
  ReaderAssistancePreferences? _saved;
  Future<void> _writes = Future.value();
  bool _running = false;
  String? _error;
  ReaderAssistancePreferences get preferences =>
      _saved ??
      ref.read(readerAssistancePreferencesProvider).asData?.value ??
      const ReaderAssistancePreferences();
  bool get running => _running;
  bool get loaded =>
      _saved != null || ref.read(readerAssistancePreferencesProvider).hasValue;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _hardware = ref.read(readerHardwareKeysProvider);
    _ticker = createTicker(_tick);
    FocusManager.instance.addListener(_scheduleHardwareSync);
    FocusManager.instance.addEarlyKeyEventHandler(_earlyKey);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    FocusManager.instance.removeEarlyKeyEventHandler(_earlyKey);
    FocusManager.instance.removeListener(_scheduleHardwareSync);
    unawaited(
      _hardware.setVolumeKeyHandler(this, null).catchError((
        Object error,
        StackTrace stack,
      ) {
        Logger('ReaderAssistance')
            .warning('Unable to release volume keys', error.runtimeType, stack);
      }),
    );
    _focusNode.dispose();
    _ticker.dispose();
    super.dispose();
  }

  Size? _viewportSize;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _readerRoute = ModalRoute.of(context);
    _scheduleHardwareSync();
    final size = MediaQuery.sizeOf(context);
    if (_viewportSize != null && _viewportSize != size) pause();
    _viewportSize = size;
    if (!ReaderPaneScope.isActive(context)) pause();
  }

  @override
  void didUpdateWidget(ReaderAssistance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.scrollBy == null ||
        oldWidget.layoutIdentity != widget.layoutIdentity) {
      pause();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) pause();
    _syncHardware();
  }

  bool get _volumeKeysEligible =>
      mounted &&
      _hardware.supportsVolumeKeys &&
      loaded &&
      preferences.volumeKeys &&
      widget.canNavigate &&
      ReaderPaneScope.isActive(context) &&
      _readerRoute?.isCurrent != false &&
      !_editing &&
      (WidgetsBinding.instance.lifecycleState == null ||
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed);

  void _scheduleHardwareSync() {
    if (_hardwareSyncScheduled || !mounted) return;
    _hardwareSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _hardwareSyncScheduled = false;
      if (mounted) _syncHardware();
    });
  }

  void _syncHardware() {
    unawaited(
      _hardware
          .setVolumeKeyHandler(this, _volumeKeysEligible ? _volumeKey : null)
          .then((_) {
            _hardwareErrorShown = false;
          })
          .catchError((Object error, StackTrace stack) {
            Logger('ReaderAssistance').warning(
              'Unable to configure volume keys',
              error.runtimeType,
              stack,
            );
            if (mounted && !_hardwareErrorShown) {
              _hardwareErrorShown = true;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    AppLocalizations.of(context).readerVolumeKeysFailed,
                  ),
                ),
              );
            }
          }),
    );
  }

  void _volumeKey(ReaderVolumeKey key) {
    if (!_volumeKeysEligible) return;
    pause();
    _notifyReadingActivity();
    switch (key) {
      case ReaderVolumeKey.up:
        widget.onPrevious();
      case ReaderVolumeKey.down:
        widget.onNext();
    }
  }

  void pause() {
    if (!_running) return;
    _ticker.stop();
    _lastTick = null;
    setState(() => _running = false);
  }

  bool get _editing {
    final context = FocusManager.instance.primaryFocus?.context;
    return context?.widget is EditableText ||
        context?.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  void _tick(Duration elapsed) {
    if (ModalRoute.of(context)?.isCurrent == false ||
        _editing ||
        !ReaderPaneScope.isActive(context)) {
      pause();
      return;
    }
    final previous = _lastTick;
    _lastTick = elapsed;
    if (previous == null) return;
    final seconds =
        ((elapsed - previous).inMicroseconds / Duration.microsecondsPerSecond)
            .clamp(0.0, .1);
    try {
      final outcome = widget.scrollBy?.call(seconds * preferences.speed);
      if (outcome == ReaderScrollResult.moved) _notifyReadingActivity();
      if (outcome == ReaderScrollResult.end) {
        pause();
      }
    } catch (_) {
      pause();
      setState(
        () => _error = AppLocalizations.of(context).readerAutoScrollFailed,
      );
    }
  }

  void _notifyReadingActivity() {
    final id = widget.publicationId;
    if (id != null) ref.read(readingStatisticsCoordinatorProvider).activity(id);
  }

  bool propagatePdfKey(LogicalKeyboardKey key) {
    final shortcut = shortcutForKey(key);
    final active = readerShortcuts(preferences);
    final defaults = readerShortcuts(const ReaderAssistancePreferences());
    return active.entries.any(
          (entry) =>
              (entry.key != ReaderCommand.previous &&
                      entry.key != ReaderCommand.next ||
                  preferences.shortcuts.containsKey(entry.key)) &&
              entry.value.contains(shortcut),
        ) ||
        preferences.shortcuts.keys.any(
          (command) => defaults[command]!.contains(shortcut),
        );
  }

  void toggleScroll() {
    if (_running) {
      pause();
      return;
    }
    if (widget.scrollBy == null || !loaded) return;
    setState(() {
      _running = true;
      _error = null;
    });
    _lastTick = null;
    _ticker.start();
  }

  Future<ReaderAssistancePreferences> save(
    ReaderAssistancePreferences Function(ReaderAssistancePreferences value)
    change,
  ) {
    if (!loaded) {
      return Future.error(StateError('Assistance preferences unavailable'));
    }
    final container = ProviderScope.containerOf(context, listen: false);
    final initial = preferences;
    final repository = ref.read(readerAssistanceRepositoryProvider);
    final operation = _writes.then((_) async {
      final next = change(_saved ?? initial);
      await repository.save(next);
      _saved = next;
      if (mounted) {
        setState(() {});
      }
      try {
        container.invalidate(readerAssistancePreferencesProvider);
      } on StateError {
        // 页面与容器一起销毁时，已完成的持久化无需再刷新缓存。
        if (mounted) rethrow;
      }
      return next;
    });
    _writes = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }

  void _change(
    ReaderAssistancePreferences Function(ReaderAssistancePreferences) change,
  ) {
    unawaited(
      save(change).catchError((Object error) {
        if (mounted) {
          setState(
            () =>
                _error = AppLocalizations.of(context)
                    .readerAssistanceSaveFailed,
          );
        }
        return _saved ?? const ReaderAssistancePreferences();
      }),
    );
  }

  KeyEventResult _earlyKey(KeyEvent event) {
    if (!_focusNode.hasFocus || !ReaderPaneScope.isActive(context)) {
      return KeyEventResult.ignored;
    }
    final shortcut = shortcutForEvent(event);
    final autoKey = readerShortcuts(
      preferences,
    )[ReaderCommand.autoScroll]!.contains(shortcut);
    if (_running &&
        !autoKey &&
        event is! KeyUpEvent &&
        {
          LogicalKeyboardKey.arrowLeft,
          LogicalKeyboardKey.arrowRight,
          LogicalKeyboardKey.arrowUp,
          LogicalKeyboardKey.arrowDown,
          LogicalKeyboardKey.pageUp,
          LogicalKeyboardKey.pageDown,
          LogicalKeyboardKey.home,
          LogicalKeyboardKey.end,
          LogicalKeyboardKey.space,
        }.contains(event.logicalKey)) {
      pause();
    }
    final configured = preferences.shortcuts.values.any(
      (keys) => keys.contains(shortcut),
    );
    final zoom =
        event.logicalKey == LogicalKeyboardKey.digit0 &&
        (shortcut.control || shortcut.meta) &&
        widget.onResetZoom != null;
    if (!configured && !zoom) return KeyEventResult.ignored;
    return _key(_focusNode, event);
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (_editing ||
        !ReaderPaneScope.isActive(context) ||
        ModalRoute.of(context)?.isCurrent == false ||
        event is KeyUpEvent) {
      return KeyEventResult.ignored;
    }
    final shortcut = shortcutForEvent(event);
    if (event.logicalKey == LogicalKeyboardKey.digit0 &&
        (shortcut.control || shortcut.meta) &&
        widget.onResetZoom != null) {
      pause();
      _notifyReadingActivity();
      widget.onResetZoom!();
      return KeyEventResult.handled;
    }

    final matches = readerShortcuts(
      preferences,
      rightToLeft: widget.rightToLeft,
    ).entries.where((entry) => entry.value.contains(shortcut));
    if (matches.isEmpty) return KeyEventResult.ignored;
    final command = matches.first.key;
    if (event is KeyRepeatEvent &&
        command != ReaderCommand.previous &&
        command != ReaderCommand.next) {
      return KeyEventResult.handled;
    }
    _notifyReadingActivity();
    switch (command) {
      case ReaderCommand.previous:
        pause();
        widget.onPrevious();
      case ReaderCommand.next:
        pause();
        widget.onNext();
      case ReaderCommand.autoScroll:
        toggleScroll();
      case ReaderCommand.ruler:
        _change((value) => value.copyWith(ruler: !value.ruler));
      case ReaderCommand.focus:
        _change((value) => value.copyWith(focus: !value.focus));
    }
    return KeyEventResult.handled;
  }

  Future<void> showSettings() async {
    pause();
    await showReaderPanel(
      context,
      desktopKey: const Key('reader-assistance-desktop'),
      child: _AssistanceSettings(state: this),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(readerAssistancePreferencesProvider);
    ref.listen(readerAssistancePreferencesProvider, (_, next) {
      final value = next.asData?.value;
      if (!next.isLoading && value != null) _saved = value;
      _scheduleHardwareSync();
    });
    _scheduleHardwareSync();
    final value = preferences;
    final child = _AssistanceScope(
      state: this,
      child: Focus(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: _key,
        child: Listener(
          onPointerDown: (_) => pause(),
          onPointerSignal: (event) {
            if (event is PointerScrollEvent) pause();
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              widget.child,
              if (value.ruler || value.focus)
                Positioned.fill(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final top =
                          MediaQuery.paddingOf(context).top +
                          (widget.controlsVisible
                              ? (MediaQuery.sizeOf(context).width < 600
                                    ? 56
                                    : 64)
                              : 0);
                      final height =
                          (constraints.maxHeight -
                                  top -
                                  MediaQuery.paddingOf(context).bottom -
                                  (widget.controlsVisible ? 72 : 0))
                              .clamp(1.0, double.infinity);
                      final center = top + height * value.position;
                      final band = value.bandHeight.clamp(0.0, height);
                      final start = (center - band / 2).clamp(
                        top,
                        top + height - band,
                      );
                      return Stack(
                        children: [
                          if (value.focus)
                            IgnorePointer(
                              child: CustomPaint(
                                size: constraints.biggest,
                                painter: _FocusBandPainter(
                                  Rect.fromLTWH(
                                    0,
                                    top,
                                    constraints.maxWidth,
                                    height,
                                  ),
                                  Rect.fromLTWH(
                                    0,
                                    start,
                                    constraints.maxWidth,
                                    band,
                                  ),
                                ),
                              ),
                            ),
                          if (value.ruler)
                            Positioned(
                              left: 0,
                              right: 0,
                              top: center - 12,
                              child: Semantics(
                                container: true,
                                label: AppLocalizations.of(context).readerRuler,
                                slider: true,
                                value: '${(value.position * 100).round()}%',
                                increasedValue:
                                    '${((value.position + .05).clamp(0, 1) * 100).round()}%',
                                decreasedValue:
                                    '${((value.position - .05).clamp(0, 1) * 100).round()}%',
                                onIncrease: () => _change(
                                  (p) => p.copyWith(
                                    position: (p.position + .05).clamp(0, 1),
                                  ),
                                ),
                                onDecrease: () => _change(
                                  (p) => p.copyWith(
                                    position: (p.position - .05).clamp(0, 1),
                                  ),
                                ),
                                child: GestureDetector(
                                  key: const Key('reader-ruler'),
                                  behavior: HitTestBehavior.opaque,
                                  onVerticalDragUpdate: (details) {
                                    setState(
                                      () => _saved = preferences.copyWith(
                                        position:
                                            (preferences.position +
                                                    details.delta.dy / height)
                                                .clamp(0, 1),
                                      ),
                                    );
                                  },
                                  onVerticalDragEnd: (_) => _change((p) => p),
                                  child: SizedBox(
                                    height: 24,
                                    child: Center(
                                      child: Container(
                                        height: 2,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              if (_running || _error != null)
                Positioned(
                  right: 12,
                  bottom: 88,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.sizeOf(context).width - 24,
                    ),
                    child: Material(
                      borderRadius: BorderRadius.circular(12),
                      color: Theme.of(context).colorScheme.surfaceContainerHigh,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_error != null) Flexible(child: Text(_error!)),
                            IconButton(
                              key: const Key('reader-auto-pause'),
                              tooltip: AppLocalizations.of(context)
                                  .readerPauseScroll,
                              onPressed: () {
                                pause();
                                setState(() => _error = null);
                              },
                              icon: const Icon(Icons.pause),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    final playbackRegion = ReaderPlaybackRegion(
      controlsVisible: widget.controlsVisible,
      active: ReaderPaneScope.isActive(context),
      selectionActive: widget.selectionActive,
      compactAvailable: widget.playbackCompactAvailable,
      background: widget.playbackBackground,
      child: child,
    );
    return widget.publicationId == null
        ? playbackRegion
        : ReaderStatistics(
            key: ValueKey('statistics-${widget.publicationId}'),
            publicationId: widget.publicationId!,
            child: playbackRegion,
          );
  }
}

class _AssistanceScope extends InheritedWidget {
  const _AssistanceScope({required this.state, required super.child});
  final ReaderAssistanceState state;
  @override
  bool updateShouldNotify(_AssistanceScope oldWidget) => true;
}

class _FocusBandPainter extends CustomPainter {
  _FocusBandPainter(this.content, this.band);
  final Rect content;
  final Rect band;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.black.withValues(alpha: .42);
    canvas.drawRect(
      Rect.fromLTRB(content.left, content.top, content.right, band.top),
      paint,
    );
    canvas.drawRect(
      Rect.fromLTRB(content.left, band.bottom, content.right, content.bottom),
      paint,
    );
  }

  @override
  bool shouldRepaint(_FocusBandPainter oldDelegate) =>
      content != oldDelegate.content || band != oldDelegate.band;
}

class _AssistanceSettings extends ConsumerStatefulWidget {
  const _AssistanceSettings({required this.state});
  final ReaderAssistanceState state;
  @override
  ConsumerState<_AssistanceSettings> createState() =>
      _AssistanceSettingsState();
}

class _AssistanceSettingsState extends ConsumerState<_AssistanceSettings> {
  late ReaderAssistancePreferences _value = widget.state.preferences;
  bool _busy = false;
  bool _previewing = false;
  void _preview(ReaderAssistancePreferences value) {
    setState(() {
      _previewing = true;
      _value = value;
    });
  }

  bool get _blocked => _busy || !widget.state.loaded;
  String? _error;
  Future<void> _save(
    ReaderAssistancePreferences Function(ReaderAssistancePreferences) change,
  ) async {
    if (_blocked) return;
    setState(() {
      _busy = true;
      _previewing = false;
      _error = null;
    });
    try {
      final next = await widget.state.save(change);
      if (mounted) setState(() => _value = next);
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error = AppLocalizations.of(context).readerAssistanceSaveFailed,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _bind(ReaderCommand command) async {
    final key = await showDialog<ReaderShortcut>(
      context: context,
      builder: (_) => _ShortcutCapture(),
    );
    if (key == null || !mounted) return;
    if (key.keyId == LogicalKeyboardKey.digit0.keyId &&
        (key.control || key.meta) &&
        widget.state.widget.onResetZoom != null) {
      setState(
        () => _error = AppLocalizations.of(context).readerShortcutConflict,
      );
      return;
    }
    final conflict = readerShortcuts(
      _value,
      rightToLeft: widget.state.widget.rightToLeft,
    ).entries.any((entry) => entry.key != command && entry.value.contains(key));
    if (conflict) {
      setState(
        () => _error = AppLocalizations.of(context).readerShortcutConflict,
      );
      return;
    }
    await _save(
      (value) => value.copyWith(
        shortcuts: {
          ...value.shortcuts,
          command: [key],
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(readerAssistancePreferencesProvider);
    final l10n = AppLocalizations.of(context);
    if (!_busy && !_previewing && _error == null && widget.state.loaded) {
      _value = widget.state.preferences;
    }
    final theme = Theme.of(context);
    final systemGestures = MediaQuery.systemGestureInsetsOf(context);
    final bindings = readerShortcuts(
      _value,
      rightToLeft: widget.state.widget.rightToLeft,
    );
    return Theme(
      data: theme.copyWith(
        sliderTheme: theme.sliderTheme.copyWith(padding: EdgeInsets.zero),
        listTileTheme: theme.listTileTheme.copyWith(
          contentPadding: EdgeInsets.zero,
          minVerticalPadding: 12,
        ),
      ),
      child: Material(
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.readerAssistance,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.closeSettings,
                      onPressed: _busy
                          ? null
                          : () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: theme.colorScheme.outlineVariant),
              Flexible(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    math.max(24, systemGestures.left),
                    20,
                    math.max(24, systemGestures.right),
                    24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!widget.state.loaded)
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () async {
                                  setState(() => _busy = true);
                                  ref.invalidate(
                                    readerAssistancePreferencesProvider,
                                  );
                                  try {
                                    await ref.read(
                                      readerAssistancePreferencesProvider
                                          .future,
                                    );
                                    if (mounted) {
                                      setState(
                                        () => _value = widget.state.preferences,
                                      );
                                    }
                                  } catch (_) {
                                    if (mounted) {
                                      setState(
                                        () => _error =
                                            l10n.readerAssistanceSaveFailed,
                                      );
                                    }
                                  } finally {
                                    if (mounted) setState(() => _busy = false);
                                  }
                                },
                          child: Text(l10n.readerPreferencesRetry),
                        ),
                      _AssistanceSection(
                        title: l10n.readerAutoScroll,
                        valueLabel: '${_value.speed.round()} px/s',
                        description: l10n.readerAutoScrollHint,
                        children: [
                          Slider(
                            key: const Key('reader-auto-speed'),
                            value: _value.speed,
                            min: 5,
                            max: 200,
                            divisions: 39,
                            label: '${_value.speed.round()} px/s',
                            onChanged: _blocked
                                ? null
                                : (value) =>
                                      _preview(_value.copyWith(speed: value)),
                            onChangeEnd: _blocked
                                ? null
                                : (speed) => _save(
                                    (value) => value.copyWith(speed: speed),
                                  ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            key: const Key('reader-auto-start'),
                            onPressed:
                                _blocked || widget.state.widget.scrollBy == null
                                ? null
                                : () {
                                    Navigator.of(context).pop();
                                    widget.state.toggleScroll();
                                  },
                            icon: const Icon(Icons.play_arrow),
                            label: Text(l10n.readerStartScroll),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      _AssistanceSection(
                        children: [
                          SwitchListTile(
                            key: const Key('reader-ruler-toggle'),
                            contentPadding: EdgeInsets.zero,
                            title: Text(l10n.readerRuler),
                            value: _value.ruler,
                            onChanged: _blocked
                                ? null
                                : (enabled) => _save(
                                    (value) => value.copyWith(ruler: enabled),
                                  ),
                          ),
                          const Divider(height: 1),
                          SwitchListTile(
                            key: const Key('reader-focus-toggle'),
                            contentPadding: EdgeInsets.zero,
                            title: Text(l10n.readerFocusBand),
                            value: _value.focus,
                            onChanged: _blocked
                                ? null
                                : (enabled) => _save(
                                    (value) => value.copyWith(focus: enabled),
                                  ),
                          ),
                          if (_value.ruler || _value.focus) ...[
                            const SizedBox(height: 12),
                            ReaderSettingsField(
                              label: l10n.readerGuidePosition,
                              child: Slider(
                                key: const Key('reader-guide-position'),
                                value: _value.position,
                                onChanged: _blocked
                                    ? null
                                    : (position) => _preview(
                                        _value.copyWith(position: position),
                                      ),
                                onChangeEnd: _blocked
                                    ? null
                                    : (position) => _save(
                                        (value) =>
                                            value.copyWith(position: position),
                                      ),
                              ),
                            ),
                          ],
                          if (_value.focus) ...[
                            const SizedBox(height: 12),
                            ReaderSettingsField(
                              label: l10n.readerFocusHeight,
                              child: Slider(
                                key: const Key('reader-focus-height'),
                                value: _value.bandHeight,
                                min: 40,
                                max: 300,
                                onChanged: _blocked
                                    ? null
                                    : (height) => _preview(
                                        _value.copyWith(bandHeight: height),
                                      ),
                                onChangeEnd: _blocked
                                    ? null
                                    : (height) => _save(
                                        (value) =>
                                            value.copyWith(bandHeight: height),
                                      ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 20),
                      _AssistanceSection(
                        title: l10n.readerInputBindings,
                        description: l10n.readerInputHint,
                        children: [
                          if (ref
                              .read(readerHardwareKeysProvider)
                              .supportsVolumeKeys)
                            SwitchListTile(
                              key: const Key('reader-volume-keys'),
                              contentPadding: EdgeInsets.zero,
                              title: Text(l10n.readerVolumeKeys),
                              subtitle: Text(l10n.readerVolumeKeysHint),
                              value: _value.volumeKeys,
                              onChanged: _blocked
                                  ? null
                                  : (enabled) => _save(
                                      (value) =>
                                          value.copyWith(volumeKeys: enabled),
                                    ),
                            ),
                          for (final command in ReaderCommand.values)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              title: Text(commandLabel(l10n, command)),
                              subtitle: Text(
                                bindings[command]!.isEmpty
                                    ? l10n.readerShortcutDisabled
                                    : bindings[command]!
                                          .map(shortcutLabel)
                                          .join(' / '),
                              ),
                              onTap: _blocked ? null : () => _bind(command),
                              trailing: IconButton(
                                tooltip: l10n.readerDisableShortcut,
                                onPressed: _busy
                                    ? null
                                    : () => _save(
                                        (value) => value.copyWith(
                                          shortcuts: {
                                            ...value.shortcuts,
                                            command: [],
                                          },
                                        ),
                                      ),
                                icon: const Icon(Icons.clear),
                              ),
                            ),
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => _save(
                                    (value) => value.copyWith(shortcuts: {}),
                                  ),
                            child: Text(l10n.readerResetShortcuts),
                          ),
                        ],
                      ),
                      if (_busy) const LinearProgressIndicator(),
                      if (_error != null)
                        Text(
                          _error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AssistanceSection extends StatelessWidget {
  const _AssistanceSection({
    this.title,
    this.valueLabel,
    this.description,
    required this.children,
  });

  final String? title;
  final String? valueLabel;
  final String? description;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(title!, style: theme.textTheme.titleMedium),
                  ),
                  if (valueLabel != null) ...[
                    const SizedBox(width: 12),
                    Text(
                      valueLabel!,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
            ],
            if (description != null) ...[
              Text(
                description!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 16),
            ],
            ...children,
          ],
        ),
      ),
    );
  }
}

class _ShortcutCapture extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Focus(
    autofocus: true,
    onKeyEvent: (node, event) {
      if (event is! KeyDownEvent ||
          [
            LogicalKeyboardKey.controlLeft,
            LogicalKeyboardKey.controlRight,
            LogicalKeyboardKey.altLeft,
            LogicalKeyboardKey.altRight,
            LogicalKeyboardKey.shiftLeft,
            LogicalKeyboardKey.shiftRight,
            LogicalKeyboardKey.metaLeft,
            LogicalKeyboardKey.metaRight,
          ].contains(event.logicalKey)) {
        return KeyEventResult.ignored;
      }
      if (event.logicalKey == LogicalKeyboardKey.escape) {
        Navigator.of(context).pop();
        return KeyEventResult.handled;
      }
      Navigator.of(context).pop(shortcutForEvent(event));
      return KeyEventResult.handled;
    },
    child: FbooksDialog(
      title: Text(AppLocalizations.of(context).readerInputBindings),
      content: Text(AppLocalizations.of(context).readerPressShortcut),
    ),
  );
}
