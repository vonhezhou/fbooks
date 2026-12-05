// 独立宿主观察正式系统打开通道、持久化与页面，不注入请求或导入回调。
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:fbooks/app/fbooks_app.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/window/window_controller.dart';
import 'package:fbooks/application/library/system_file_open.dart';
import 'package:fbooks/data/import/system_file_open_source.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/reader/presentation/reader_workspace_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:window_manager/window_manager.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final String? identity;
  if (Platform.isAndroid) {
    identity = await waitForAndroidAcceptanceHost();
  } else {
    identity = await const MethodChannel('fbooks.acceptance/identity')
        .invokeMethod<String>('bundleIdentifier');
  }
  if (identity != 'com.github.vonhezhou.fbooks.systemOpenAcceptance') {
    throw StateError('Use the dedicated system-open acceptance application');
  }
  final root = Directory(
    '${(await getApplicationSupportDirectory()).path}/system-open-native-20261127-01',
  );
  await root.create(recursive: true);
  await initializeDesktopWindow();
  if (Platform.isMacOS) {
    // 只置顶专用验收窗口，避免拖入其后的其他 Finder 窗口。
    await windowManager.setAlwaysOnTop(true);
  }
  final errors = <String>[];
  FlutterError.onError = (details) {
    errors.add(details.exceptionAsString());
    FlutterError.presentError(details);
  };
  final source = _ObservedSource();
  // 使用正式数据库初始化，保留 iOS 重装后的托管资产位置恢复。
  final database = LocalDatabase();
  final books = DriftPublicationRepository(database);
  final container = ProviderContainer(
    overrides: [
      localDatabaseProvider.overrideWithValue(database),
      systemFileOpenSourceProvider.overrideWithValue(source),
      if (Platform.isMacOS)
        appWindowControllerProvider.overrideWithValue(
          DesktopWindowController(),
        ),
    ],
  );
  runApp(
    UncontrolledProviderScope(container: container, child: const FbooksApp()),
  );
  var busy = false;
  Timer.periodic(const Duration(milliseconds: 500), (_) async {
    if (busy) return;
    busy = true;
    try {
      final publications = await books.listPublications();
      final readers = <Map<String, String>>[];
      final texts = <String>[];
      final dropTargets = <Map<String, double>>[];
      void inspect(Element element) {
        // 观察时不能调用 ModalRoute.of：它会为被遍历元素登记界面依赖。
        final observed = element.widget;
        if (observed is Offstage && observed.offstage) return;
        {
          final widget = element.widget;
          if (widget is DropTarget) {
            final box = element.findRenderObject();
            if (box is RenderBox && box.attached && box.hasSize) {
              final origin = box.localToGlobal(Offset.zero);
              dropTargets.add({
                'x': origin.dx,
                'y': origin.dy,
                'width': box.size.width,
                'height': box.size.height,
              });
            }
          }
          if (widget is ReaderWorkspacePage) {
            readers.add({
              'id': widget.publication.id,
              'format': widget.publication.format.name,
            });
          }
          if (widget is FlowReaderPage) {
            readers.add({'flow': widget.publicationId});
          }
          if (widget is Text && widget.data != null) {
            texts.add(widget.data!);
          }
          if (widget is RichText) texts.add(widget.text.toPlainText());
        }
        element.visitChildren(inspect);
      }

      WidgetsBinding.instance.rootElement?.visitChildren(inspect);
      final state = {
        'pid': pid,
        'publications': [
          for (final book in publications)
            {
              'id': book.id,
              'title': book.title,
              'format': book.format.name,
              'assets': [
                for (final asset in book.assets) asset.location.toString(),
              ],
            },
        ],
        'readers': readers,
        'dropTargets': dropTargets,
        'visibleTexts': texts.toSet().toList(),
        'systemEvents': source.events,
        'frameworkErrors': errors,
      };
      final staged = File('${root.path}/state.tmp');
      await staged.writeAsString(jsonEncode(state));
      await staged.rename('${root.path}/state.json');
    } catch (error) {
      errors.add('Observation: $error');
    } finally {
      busy = false;
    }
  });
}

Future<String> waitForAndroidAcceptanceHost() async {
  // 音频服务可先预热引擎；Activity进入前台后才开始计算通道就绪截止。
  const channel = MethodChannel('fbooks.acceptance/identity');
  final ready = Completer<String>();
  final foreground = Completer<void>();
  final lifecycle = AppLifecycleListener(
    onStateChange: (state) {
      if (state == AppLifecycleState.resumed && !foreground.isCompleted) {
        foreground.complete();
      }
    },
  );
  if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
    foreground.complete();
  }
  channel.setMethodCallHandler((call) async {
    if (call.method == 'ready' && !ready.isCompleted) {
      ready.complete(call.arguments as String);
    }
  });
  try {
    await foreground.future;
    return await ready.future.timeout(const Duration(seconds: 10));
  } finally {
    lifecycle.dispose();
    channel.setMethodCallHandler(null);
  }
}

class _ObservedSource implements SystemFileOpenSource {
  final _source = MethodChannelSystemFileOpenSource();
  final events = <Map<String, Object?>>[];

  @override
  Stream<void> get changes => _source.changes;

  @override
  Future<List<SystemFileOpenRequest>> takePending() async {
    final requests = await _source.takePending();
    for (final request in requests) {
      events.add({
        'kind': 'request',
        'id': request.id,
        'urls': [for (final uri in request.locations) uri.toString()],
        'persistent': request.persistent,
      });
    }
    return requests;
  }

  @override
  Future<void> finish(String id, {bool succeeded = true}) async {
    await _source.finish(id, succeeded: succeeded);
    events.add({'kind': 'finish', 'id': id, 'succeeded': succeeded});
  }

  @override
  Future<void> retryPending() => _source.retryPending();
}
