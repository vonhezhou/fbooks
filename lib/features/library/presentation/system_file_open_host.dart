import 'dart:async';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/library/publication_import_coordinator.dart';
import 'package:fbooks/application/library/system_file_open.dart';
import 'package:fbooks/application/library/wifi_transfer.dart';
import 'package:fbooks/features/reader/presentation/reader_workspace_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

final _logger = Logger('library.system_open');

class SystemFileOpenHost extends ConsumerStatefulWidget {
  const SystemFileOpenHost({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<SystemFileOpenHost> createState() => _SystemFileOpenHostState();
}

class _SystemFileOpenHostState extends ConsumerState<SystemFileOpenHost>
    with WidgetsBindingObserver {
  late final SystemFileOpenSource _source;
  late final WifiTransfer _wifi;
  late final OpenSystemPublications _open;
  late final PublicationImportCoordinator _coordinator;
  late final StreamSubscription<void> _subscription;
  bool _draining = false;
  bool _pending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ref.read(wifiImportWorkerProvider);
    _source = ref.read(pendingFileOpenSourceProvider);
    _wifi = ref.read(wifiTransferProvider);
    _open = ref.read(openSystemPublicationsProvider);
    _coordinator = ref.read(publicationImportCoordinatorProvider);
    _subscription = _source.changes.listen((_) => unawaited(_drain()));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_drain());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_subscription.cancel());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final mobile =
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android;
    if (state == AppLifecycleState.detached ||
        mobile &&
            (state == AppLifecycleState.hidden ||
                state == AppLifecycleState.paused)) {
      unawaited(
        _wifi.stop().catchError((Object error) {
          _logger.warning('Wi-Fi transfer stop failed: ${error.runtimeType}.');
        }),
      );
    }
  }

  Future<void> _drain() async {
    _pending = true;
    if (_draining) return;
    _draining = true;
    try {
      while (mounted && _pending) {
        _pending = false;
        for (final request in await _source.takePending()) {
          await _process(request);
        }
      }
    } catch (error) {
      _showError(error, retry: true);
    } finally {
      _draining = false;
    }
  }

  Future<void> _process(SystemFileOpenRequest request) =>
      _coordinator.run(() async {
        SystemFileOpenResult? result;
        Object? failure;
        try {
          if (!mounted) return;
          final navigator = Navigator.of(context);
          FocusManager.instance.primaryFocus?.unfocus();
          final closing = <TransitionRoute<dynamic>>[];
          while (mounted) {
            PopupRoute<dynamic>? dialog;
            navigator.popUntil((route) {
              if (route is PopupRoute) {
                dialog = route;
                return true;
              }
              if (route.isFirst) return true;
              if (route is TransitionRoute) closing.add(route);
              return false;
            });
            final blockingDialog = dialog;
            if (blockingDialog == null) break;
            // 保留当前表单或笔记草稿，用户完成对话后再处理外部文件。
            await blockingDialog.completed;
          }
          // 旧阅读器退出并刷新位置后，再建立新会话。
          await Future.wait(closing.map((route) => route.completed));
          if (!mounted) return;
          ScaffoldMessenger.of(context).clearSnackBars();
          final busy = DialogRoute<void>(
            context: context,
            barrierDismissible: false,
            builder: (context) => PopScope(
              canPop: false,
              child: Dialog(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 16),
                      Text(AppLocalizations.of(context).openingFiles),
                    ],
                  ),
                ),
              ),
            ),
          );
          unawaited(navigator.push(busy));
          try {
            result = await _open.open(request);
          } finally {
            if (navigator.mounted && busy.isActive) {
              navigator.removeRoute(busy);
              await busy.completed;
            }
          }
        } catch (error) {
          failure = error;
        } finally {
          try {
            await _source.finish(request.id, succeeded: result != null);
          } catch (error) {
            _logger.warning(
              'System file access cleanup failed: ${error.runtimeType}.',
            );
          }
        }
        if (failure != null) {
          _showError(failure, retry: request.persistent);
          return;
        }
        if (mounted && result == null && request.persistent) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppLocalizations.of(context).sharedImportRetained),
              action: _retryAction(),
            ),
          );
        }
        if (!mounted || result == null) return;
        if (result.publication case final publication?
            when request.openAfterImport) {
          unawaited(openReaderWorkspace(context, publication));
        } else {
          ref.read(libraryNavigationControllerProvider.notifier).showLibrary();
          final summary = result.summary;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context).importSummary(
                  summary.imported.length,
                  summary.duplicates.length,
                  summary.unsupported.length,
                ),
              ),
            ),
          );
        }
      });

  SnackBarAction _retryAction() => SnackBarAction(
    label: AppLocalizations.of(context).retry,
    onPressed: () async {
      try {
        await _source.retryPending();
        await _drain();
      } catch (error) {
        _showError(error, retry: true);
      }
    },
  );

  void _showError(Object error, {bool retry = false}) {
    _logger.warning('System file opening failed: ${error.runtimeType}.');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        action: retry ? _retryAction() : null,
        content: Text(
          AppLocalizations.of(context)
              .unableToAddPublications(error.toString()),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
