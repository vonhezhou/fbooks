import 'package:fbooks/app/providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 启动恢复与界面共用容器，避免关闭恢复库后再创建另一条后台数据库连接。
Future<void> recoverPendingBackups(ProviderContainer container) async {
  try {
    await container.read(libraryBackupProvider).recover();
  } catch (_) {
    debugPrint('Backup recovery remains pending.');
  }
}

/// 接管启动阶段创建的容器，直到整个应用界面卸载才释放。
class ApplicationScope extends StatefulWidget {
  ApplicationScope({required this.container, required this.child})
    : super(key: ObjectKey(container));

  final ProviderContainer container;
  final Widget child;

  @override
  State<ApplicationScope> createState() => _ApplicationScopeState();
}

class _ApplicationScopeState extends State<ApplicationScope> {
  @override
  void dispose() {
    widget.container.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => UncontrolledProviderScope(
    container: widget.container,
    child: widget.child,
  );
}
