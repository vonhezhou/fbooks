import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/domain/library/library_source.dart';

/// 漫画订阅索引的服务器快照，不代表其中插件已经安装或可用。
class MansouComicSubscription {
  const MansouComicSubscription({
    required this.id,
    required this.name,
    required this.enabled,
    required this.sourceCount,
    this.updatedAt,
    this.error,
  });

  final String id;
  final String name;
  final bool enabled;
  final int sourceCount;
  final String? updatedAt;
  final String? error;
}

/// HTTP 200 也可能携带目标订阅的刷新失败，保留其缓存快照供重新显示。
class MansouSubscriptionRefreshFailed implements Exception {
  const MansouSubscriptionRefreshFailed(this.subscription);

  final MansouComicSubscription subscription;

  @override
  String toString() => 'Mansou subscription refresh failed';
}

abstract interface class MansouComicSubscriptionsClient {
  Future<List<MansouComicSubscription>> list(
    LibrarySource source,
    MansouImportCancellation cancellation,
  );

  Future<MansouComicSubscription> refresh(
    LibrarySource source,
    String subscriptionId,
    MansouImportCancellation cancellation,
  );
}
