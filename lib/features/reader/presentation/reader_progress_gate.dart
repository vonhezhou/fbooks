import 'dart:async';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/webdav/epub_progress_sync.dart';
import 'package:fbooks/application/webdav/progress_profile.dart';
import 'package:fbooks/features/webdav/presentation/epub_sync_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 每个阅读窗格独立检查进度。仅在整个窗格关闭时处理上传。
class ReaderProgressGate extends ConsumerStatefulWidget {
  const ReaderProgressGate({super.key, required this.id, required this.child});
  final String id;
  final Widget child;

  // 阅读器子树可能因切换布局重建，最后一次写入需在窗格退出前完成。
  static void Function(Future<bool>)? writer(BuildContext context) =>
      context.findAncestorStateOfType<_ReaderProgressGateState>()?._track;

  @override
  ConsumerState<ReaderProgressGate> createState() => _ReaderProgressGateState();
}

class _ReaderProgressGateState extends ConsumerState<ReaderProgressGate> {
  final _cancel = MansouImportCancellation();
  late final ProgressProfile _profile;
  late final EpubProgressSync _sync;
  late final ProgressTarget _target;
  late final String _id;
  late AppLocalizations _l;
  ScaffoldMessengerState? _messenger;
  ProgressPreview? _conflict;
  String? _openedKey;
  bool _ready = false;
  bool _checking = false;
  final _writes = <Future<bool>>[];

  @override
  void initState() {
    super.initState();
    _id = widget.id;
    _profile = ref.read(progressProfileProvider);
    unawaited(_open());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _l = AppLocalizations.of(context);
    _messenger = ScaffoldMessenger.maybeOf(context);
  }

  void _notify(String message) {
    final messenger = _messenger;
    if (messenger != null && messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _open() async {
    try {
      final target = await _profile.attach(_id, _cancel);
      if (!mounted) return;
      if (target == null) {
        _local();
        return;
      }
      _target = target;
      _sync = ref.read(epubProgressSyncProvider);
      setState(() => _checking = true);
      final plan = await _sync.openReader(_id, target, _cancel);
      if (!mounted) return;
      _cancel.check();
      if (plan.action == ProgressAction.conflict) {
        setState(() {
          _checking = false;
          _conflict = plan;
        });
        return;
      }
      _enter(plan.key);
    } catch (_) {
      if (!mounted) return;
      if (_checking && !_cancel.isCancelled) _notify(_l.autoProgressOffline);
      _local();
    }
  }

  Future<void> _resolve(ProgressAction action) async {
    final plan = _conflict!;
    setState(() => _conflict = null);
    try {
      await _profile.verifyAutomatic(_id, _target);
      await _sync.apply(_id, _target, _cancel, plan, action);
      if (mounted) _enter(plan.key);
    } catch (_) {
      if (!mounted) return;
      _notify(_l.autoProgressOffline);
      _local();
    }
  }

  void _local() {
    _cancel.isCancelled = true;
    _profile.detach(_cancel);
    setState(() => _ready = true);
  }

  void _enter(String key) {
    _openedKey = key;
    ref.invalidate(readingProgressProvider(_id));
    setState(() => _ready = true);
  }

  void _track(Future<bool> saved) {
    if (_openedKey != null) _writes.add(saved);
  }

  Future<void> _finish(String key) async {
    try {
      if ((await Future.wait(_writes)).contains(false)) {
        _notify(_l.autoProgressFailed);
        return;
      }
      _cancel.check();
      await _profile.verifyAutomatic(_id, _target);
      final result = await _sync.closeReader(_id, _target, _cancel, key);
      if (result.action == ProgressAction.conflict ||
          result.action == ProgressAction.download) {
        _notify(_l.autoProgressChanged);
      }
    } catch (_) {
      if (!_cancel.isCancelled) _notify(_l.autoProgressFailed);
    } finally {
      _profile.detach(_cancel);
    }
  }

  @override
  void dispose() {
    final key = _openedKey;
    if (key != null && _writes.isNotEmpty && !_cancel.isCancelled) {
      unawaited(_finish(key));
    } else {
      _cancel.isCancelled = true;
      _profile.detach(_cancel);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) return widget.child;
    final plan = _conflict;
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (plan != null) ...[
                  Text(
                    _l.epubSyncConflict,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  ...progressPositions(_l, plan),
                  OutlinedButton(
                    onPressed: () => _resolve(ProgressAction.upload),
                    child: Text(_l.epubSyncUpload),
                  ),
                  OutlinedButton(
                    onPressed: () => _resolve(ProgressAction.download),
                    child: Text(_l.epubSyncDownload),
                  ),
                  TextButton(
                    onPressed: _local,
                    child: Text(_l.autoProgressSkip),
                  ),
                ] else if (_checking) ...[
                  const LinearProgressIndicator(),
                  Text(_l.autoProgressChecking),
                  TextButton(
                    onPressed: () => _cancel.isCancelled = true,
                    child: Text(_l.autoProgressSkip),
                  ),
                ] else
                  const Center(child: CircularProgressIndicator()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
