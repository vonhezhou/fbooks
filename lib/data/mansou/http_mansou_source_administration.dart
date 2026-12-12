import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/data/sources/http_mansou_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';

/// 管理元数据不沿用会过滤禁用源的搜索列表；认证和取消复用现有 Mansou HTTP。
class HttpMansouSourceAdministration
    implements MansouSourceAdministrationClient {
  const HttpMansouSourceAdministration(this.transport);
  final HttpMansouCatalog transport;

  void _check(LibrarySource source, MansouImportCancellation cancellation) {
    cancellation.check();
    if (source.kind != LibrarySourceKind.mansou || source.endpoint == null) {
      throw ArgumentError('Mansou connection required');
    }
  }

  @override
  Future<List<MansouManagedSource>> list(
    LibrarySource source,
    MansouImportCancellation cancellation,
  ) async {
    _check(source, cancellation);
    final values = await Future.wait([
      transport.json(source, 'sources/metadata', cancellation: cancellation),
      transport.json(source, 'novels/sources', cancellation: cancellation),
    ]);
    cancellation.check();
    return [..._comics(values[0]), ..._novels(values[1])];
  }

  @override
  Future<void> setEnabled(
    LibrarySource source,
    List<MansouManagedSourceKey> keys,
    bool enabled,
    MansouImportCancellation cancellation,
  ) async {
    _check(source, cancellation);
    if (keys.isEmpty) return;
    if (keys.any((key) => key.kind != keys.first.kind) ||
        keys.length > 2000 ||
        (keys.first.kind == MansouManagedSourceKind.comic &&
            keys.length != 1)) {
      throw ArgumentError('Invalid Mansou source batch');
    }
    for (final key in keys) {
      _id(key.id);
    }
    final comic = keys.first.kind == MansouManagedSourceKind.comic;
    final path = comic
        ? 'sources/${Uri.encodeComponent(keys.single.id)}/enabled'
        : keys.length == 1
        ? 'novels/sources/${Uri.encodeComponent(keys.single.id)}'
        : 'novels/sources/batch';
    final result = await transport.json(
      source,
      path,
      method: comic || keys.length == 1 ? 'PUT' : 'POST',
      body: keys.length == 1
          ? {'enabled': enabled}
          : {
              'ids': keys.map((key) => key.id).toList(),
              'action': enabled ? 'enable' : 'disable',
            },
      cancellation: cancellation,
    );
    cancellation.check();
    final updated = comic
        ? [_parse(_map(result), MansouManagedSourceKind.comic)]
        : _novels(result);
    for (final key in keys) {
      if (!updated.any((item) => item.key == key && item.enabled == enabled)) {
        throw const FormatException('Mansou source state was not confirmed');
      }
    }
  }

  @override
  Future<void> setFavorite(
    LibrarySource source,
    MansouManagedSourceKey key,
    bool favorite,
    MansouImportCancellation cancellation,
  ) async {
    _check(source, cancellation);
    _id(key.id);
    final path = key.kind == MansouManagedSourceKind.comic
        ? 'sources'
        : 'novels/sources';
    final result = await transport.json(
      source,
      '$path/${Uri.encodeComponent(key.id)}/favorite',
      method: 'PUT',
      body: {'favorite': favorite},
      cancellation: cancellation,
    );
    cancellation.check();
    final updated = key.kind == MansouManagedSourceKind.comic
        ? [_parse(_map(result), key.kind)]
        : _novels(result);
    if (!updated.any((item) => item.key == key && item.favorite == favorite)) {
      throw const FormatException('Mansou source favorite was not confirmed');
    }
  }
}

Map<String, dynamic> _map(Object? value) {
  if (value is! Map<String, dynamic>) {
    throw const FormatException('Invalid Mansou metadata');
  }
  return value;
}

List<MansouManagedSource> _comics(Object? value) =>
    _items(value, MansouManagedSourceKind.comic);
List<MansouManagedSource> _novels(Object? value) {
  final state = _map(value);
  return _items(
    state['sources'],
    MansouManagedSourceKind.novel,
    subscriptions: {
      for (final row in (state['subscriptions'] as List? ?? const []))
        if (row is Map && row['id'] is String && row['name'] is String)
          row['id'] as String: row['name'] as String,
    },
  );
}

List<MansouManagedSource> _items(
  Object? value,
  MansouManagedSourceKind kind, {
  Map<String, String> subscriptions = const {},
}) {
  if (value is! List) throw const FormatException('Invalid Mansou source list');
  final items = [
    for (final item in value)
      _parse(_map(item), kind, subscriptions: subscriptions),
  ];
  if (items.map((item) => item.key).toSet().length != items.length) {
    throw const FormatException('Duplicate Mansou source identity');
  }
  return items;
}

MansouManagedSource _parse(
  Map<String, dynamic> item,
  MansouManagedSourceKind kind, {
  Map<String, String> subscriptions = const {},
}) {
  final id = item[kind == MansouManagedSourceKind.comic ? 'key' : 'id'];
  _id(id);
  final name = item['name'];
  if (name is! String || name.trim().isEmpty) {
    throw const FormatException('Missing Mansou source name');
  }
  final enabled = _boolean(item['enabled']);
  final favorite = item['favorite'] == null
      ? false
      : _boolean(item['favorite']);
  final health = item['health'] is Map ? item['health']['status'] : null;
  final quality = item['quality'] is Map ? item['quality'] as Map : const {};
  return MansouManagedSource(
    canRemove: kind == MansouManagedSourceKind.comic
        ? item['canUninstall'] == true
        : item['provider'] != 'zlibrary',
    availableVersion: item['availableVersion'] as String?,
    key: (kind: kind, id: id as String),
    name: name,
    enabled: enabled,
    favorite: favorite,
    version: item['version'] is String ? item['version'] as String : null,
    subscription:
        item['subscriptionName'] as String? ?? subscriptions[item['groupId']],
    searchSupported: item['searchSupported'] as bool?,
    downloadSupported: item['downloadSupported'] as bool?,
    health: switch (health) {
      'available' => MansouSourceHealth.available,
      'unstable' => MansouSourceHealth.unstable,
      'suspected_broken' => MansouSourceHealth.suspectedBroken,
      'restricted' => MansouSourceHealth.restricted,
      _ => MansouSourceHealth.unknown,
    },
    quality: quality['state'] is String ? quality['state'] as String : null,
    qualityScore: quality['score'] is int ? quality['score'] as int : null,
  );
}

bool _boolean(Object? value) => switch (value) {
  true || 1 => true,
  false || 0 => false,
  _ => throw const FormatException('Invalid Mansou source flag'),
};

void _id(Object? id) {
  if (id is! String ||
      id.trim().isEmpty ||
      id == '.' ||
      id == '..' ||
      id.contains('\u0000')) {
    throw const FormatException('Invalid Mansou source identity');
  }
}
