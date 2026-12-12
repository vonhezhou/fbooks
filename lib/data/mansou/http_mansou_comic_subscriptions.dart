import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_comic_subscriptions.dart';
import 'package:fbooks/data/sources/http_mansou_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';

class HttpMansouComicSubscriptions implements MansouComicSubscriptionsClient {
  const HttpMansouComicSubscriptions(this.transport);

  final HttpMansouCatalog transport;

  void _check(LibrarySource source, MansouImportCancellation cancellation) {
    cancellation.check();
    if (source.kind != LibrarySourceKind.mansou || source.endpoint == null) {
      throw ArgumentError('Mansou connection required');
    }
  }

  @override
  Future<List<MansouComicSubscription>> list(
    LibrarySource source,
    MansouImportCancellation cancellation,
  ) async {
    _check(source, cancellation);
    return _parse(
      await transport.json(
        source,
        'source-repository',
        cancellation: cancellation,
      ),
    );
  }

  @override
  Future<MansouComicSubscription> refresh(
    LibrarySource source,
    String subscriptionId,
    MansouImportCancellation cancellation,
  ) async {
    _check(source, cancellation);
    _id(subscriptionId);
    final items = _parse(
      await transport.json(
        source,
        'source-repository/${Uri.encodeComponent(subscriptionId)}/refresh',
        method: 'POST',
        cancellation: cancellation,
      ),
    );
    final target = items.where((item) => item.id == subscriptionId).firstOrNull;
    if (target == null || !target.enabled) {
      throw const FormatException('Mansou subscription result not confirmed');
    }
    // 只检查原目标；其他订阅的历史错误不能变成本次失败。
    if (target.error != null) {
      throw MansouSubscriptionRefreshFailed(target);
    }
    return target;
  }
}

List<MansouComicSubscription> _parse(Object? value) {
  if (value is! Map<String, dynamic> || value['subscriptions'] is! List) {
    throw const FormatException('Invalid Mansou subscription list');
  }
  final items = <MansouComicSubscription>[];
  final ids = <String>{};
  for (final row in value['subscriptions'] as List) {
    if (row is! Map<String, dynamic>) {
      throw const FormatException('Invalid Mansou subscription');
    }
    final id = row['id'];
    _id(id);
    if (!ids.add(id as String) ||
        row['name'] is! String ||
        (row['name'] as String).trim().isEmpty ||
        row['enabled'] is! bool ||
        row['sourceCount'] is! int ||
        (row['sourceCount'] as int) < 0 ||
        (row['updatedAt'] != null && row['updatedAt'] is! String) ||
        (row['error'] != null && row['error'] is! String)) {
      throw const FormatException('Invalid Mansou subscription metadata');
    }
    items.add(
      MansouComicSubscription(
        id: id,
        name: row['name'] as String,
        enabled: row['enabled'] as bool,
        sourceCount: row['sourceCount'] as int,
        updatedAt: row['updatedAt'] as String?,
        error: row['error'] as String?,
      ),
    );
  }
  return List.unmodifiable(items);
}

void _id(Object? id) {
  if (id is! String ||
      id.trim().isEmpty ||
      id.length > 200 ||
      id == '.' ||
      id == '..' ||
      id.contains('\u0000')) {
    throw const FormatException('Invalid Mansou subscription identity');
  }
}
