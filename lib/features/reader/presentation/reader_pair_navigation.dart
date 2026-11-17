import 'dart:async';

import 'package:fbooks/features/reader/presentation/reader_pane_scope.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:logging/logging.dart';

class ReaderPairPosition {
  const ReaderPairPosition(this.source, this.progression);
  final String source;
  final double progression;
}

/// 两本书各自解析全书比例，只有活动窗格能够驱动跟随。
class ReaderPairNavigation extends ChangeNotifier {
  ReaderPairNavigation(String active) : _active = active;
  String _active;
  String get active => _active;
  bool get enabled => _enabled;
  bool _enabled = false;
  final _positions = <String, double>{};
  ReaderPairPosition? get position => _position;
  ReaderPairPosition? _position;

  void activate(String id) {
    if (active == id) return;
    _active = id;
    _position = null;
    notifyListeners();
  }

  void toggle() {
    _enabled = !_enabled;
    final value = _positions[active];
    _position = _enabled && value != null
        ? ReaderPairPosition(active, value)
        : null;
    notifyListeners();
  }

  void report(String id, double progression) {
    if (!progression.isFinite) return;
    final value = progression.clamp(0.0, 1.0);
    _positions[id] = value;
    if (!_enabled || id != active || _position?.progression == value) return;
    _position = ReaderPairPosition(id, value);
    notifyListeners();
  }

  bool accepts(ReaderPairPosition position, String target) =>
      _enabled &&
      identical(position, _position) &&
      active == position.source &&
      target != active;
}

/// 合并连续滚动请求，串行应用目标位置，焦点切换或关闭联动时取消过期结果。
mixin ReaderPairNavigationState<T extends StatefulWidget> on State<T> {
  ReaderPairNavigation? _pairNavigation;
  String? _pairId;
  Timer? _pairPending;
  bool _pairApplying = false;
  ReaderPairPosition? _pairApplied;

  bool get pairedNavigationReady => true;
  Future<void> goToPairedPosition(
    double progression,
    bool Function() isCurrent,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = ReaderPaneScope.maybeOf(context);
    final navigation = scope?.navigation;
    if (!identical(_pairNavigation, navigation)) {
      _pairNavigation?.removeListener(refreshPairedNavigation);
      _pairNavigation = navigation;
      navigation?.addListener(refreshPairedNavigation);
    }
    if (_pairId != scope?.publicationId) _pairApplied = null;
    _pairId = scope?.publicationId;
    refreshPairedNavigation();
  }

  void reportPairedPosition(double progression) {
    final id = _pairId;
    if (id != null) _pairNavigation?.report(id, progression);
  }

  void refreshPairedNavigation() {
    if (_pairApplying || _pairPending != null) return;
    final navigation = _pairNavigation;
    final position = navigation?.position;
    final id = _pairId;
    if (!pairedNavigationReady ||
        position == null ||
        identical(position, _pairApplied) ||
        id == null ||
        !navigation!.accepts(position, id)) {
      return;
    }
    _pairPending = Timer(const Duration(milliseconds: 80), () async {
      _pairPending = null;
      final position = navigation.position;
      if (!mounted ||
          !pairedNavigationReady ||
          position == null ||
          !navigation.accepts(position, id)) {
        return;
      }
      bool isCurrent() =>
          mounted &&
          identical(_pairNavigation, navigation) &&
          _pairId == id &&
          navigation.accepts(position, id);
      _pairApplying = true;
      try {
        await goToPairedPosition(position.progression, isCurrent);
        _pairApplied = position;
      } catch (error, stack) {
        Logger('ReaderPairNavigation').warning(
          'Unable to follow paired reading position',
          error.runtimeType,
          stack,
        );
        if (mounted && isCurrent()) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context).pairedNavigationFailed,
              ),
            ),
          );
        }
      } finally {
        _pairApplying = false;
        if (mounted && !identical(position, navigation.position)) {
          refreshPairedNavigation();
        }
      }
    });
  }

  @override
  void dispose() {
    _pairPending?.cancel();
    _pairNavigation?.removeListener(refreshPairedNavigation);
    super.dispose();
  }
}
