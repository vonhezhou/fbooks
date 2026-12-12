import 'dart:convert';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_comic_subscriptions.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/application/mansou/mansou_source_maintenance.dart';
import 'package:fbooks/data/sources/http_mansou_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';

class HttpMansouSourceMaintenance implements MansouSourceMaintenanceClient {
  const HttpMansouSourceMaintenance(this.transport, this.comicSubscriptions);
  final HttpMansouCatalog transport;
  final MansouComicSubscriptionsClient comicSubscriptions;

  void _check(LibrarySource source, MansouImportCancellation cancellation) {
    cancellation.check();
    if (source.kind != LibrarySourceKind.mansou || source.endpoint == null) {
      throw ArgumentError('Mansou connection required');
    }
  }

  @override
  Future<List<MansouInstallableSource>> available(
    LibrarySource source,
    MansouImportCancellation cancellation,
  ) async {
    _check(source, cancellation);
    final data = await transport.json(
      source,
      'sources/available',
      cancellation: cancellation,
    );
    if (data is! List) throw const FormatException('Invalid available sources');
    final references = <String>{};
    return List.unmodifiable(
      data.map((value) {
        final row = _map(value);
        final reference = _text(row['installId']);
        final key = _id(row['key']);
        if (!references.add(reference) || reference.split('#').first != key) {
          throw const FormatException('Ambiguous install reference');
        }
        return MansouInstallableSource(
          reference: reference,
          key: key,
          name: _text(row['name']),
          version: _text(row['version']),
          subscription: _text(row['subscriptionName']),
          variant:
              (row['filename'] ?? row['fileName'] ?? row['name']) as String,
        );
      }),
    );
  }

  @override
  Future<void> install(
    LibrarySource source,
    MansouInstallableSource target,
    MansouImportCancellation cancellation,
  ) async {
    _check(source, cancellation);
    _id(target.key);
    if (target.reference.split('#').first != target.key ||
        target.reference.trim().isEmpty) {
      throw const FormatException('Invalid install reference');
    }
    final row = _map(
      await transport.json(
        source,
        'sources/install',
        body: {'source': target.reference},
        cancellation: cancellation,
      ),
    );
    final installed = _map(row['installed']);
    final loaded = _map(row['loaded']);
    if (installed['key'] != target.key ||
        loaded['key'] != target.key ||
        loaded['version'] != target.version) {
      throw const FormatException('Installed source result not confirmed');
    }
  }

  @override
  Future<void> remove(
    LibrarySource source,
    List<MansouManagedSourceKey> keys,
    MansouImportCancellation cancellation,
  ) async {
    _check(source, cancellation);
    if (keys.isEmpty ||
        keys.length > 2000 ||
        keys.map((k) => k.kind).toSet().length != 1 ||
        keys.toSet().length != keys.length) {
      throw const FormatException('Invalid removal targets');
    }
    for (final key in keys) {
      _id(key.id);
    }
    if (keys.first.kind == MansouManagedSourceKind.comic) {
      if (keys.length != 1) {
        throw const FormatException('Invalid comic removal');
      }
      final row = _map(
        await transport.json(
          source,
          'sources/${Uri.encodeComponent(keys.single.id)}',
          method: 'DELETE',
          cancellation: cancellation,
        ),
      );
      if (row['ok'] != true) {
        throw const FormatException('Uninstall not confirmed');
      }
    } else {
      final row = _map(
        await transport.json(
          source,
          'novels/sources/batch',
          body: {'ids': keys.map((k) => k.id).toList(), 'action': 'delete'},
          cancellation: cancellation,
        ),
      );
      final remaining = _list(row['sources'])
          .map((r) => _id(_map(r)['id']))
          .toSet();
      if (keys.any((k) => remaining.contains(k.id))) {
        throw const FormatException('Removal not confirmed');
      }
    }
  }

  @override
  Future<MansouNovelImportResult> importNovels(
    LibrarySource source,
    String json,
    MansouImportCancellation cancellation,
  ) async {
    _check(source, cancellation);
    if (json.length > 8 * 1024 * 1024 ||
        utf8.encode(json).length > 8 * 1024 * 1024) {
      throw const FormatException('Source JSON too large');
    }
    final parsed = jsonDecode(json);
    if (parsed is! Map && parsed is! List) {
      throw const FormatException('Source JSON required');
    }
    final body = {'sources': parsed};
    if (utf8.encode(jsonEncode(body)).length > 8 * 1024 * 1024) {
      throw const FormatException('Source JSON too large');
    }
    final row = _map(
      await transport.json(
        source,
        'novels/sources/import',
        body: body,
        cancellation: cancellation,
      ),
    );
    final count = _count(row['importedCount']);
    final rejected = <MansouRejectedRule>[];
    for (final value in _list(row['rejected'])) {
      final item = _map(value);
      final reason = _text(item['reason']);
      // 展示可核实的类别，不直接回显可能含账号或 URL 的上游错误正文。
      final category =
          reason.contains('浏览器') || reason.toLowerCase().contains('webview')
          ? MansouRuleRejection.browser
          : reason.contains('缺少') || reason.toLowerCase().contains('missing')
          ? MansouRuleRejection.missingDownload
          : MansouRuleRejection.unsupportedDownload;
      rejected.add(MansouRejectedRule(_text(item['name']), category));
    }
    return MansouNovelImportResult(count, List.unmodifiable(rejected));
  }

  @override
  Future<List<MansouSubscription>> subscriptions(
    LibrarySource source,
    MansouImportCancellation cancellation,
  ) async {
    _check(source, cancellation);
    final values = await Future.wait([
      transport.json(source, 'source-repository', cancellation: cancellation),
      transport.json(source, 'novels/sources', cancellation: cancellation),
    ]);
    return [
      ..._subscriptions(values[0], MansouManagedSourceKind.comic),
      ..._subscriptions(values[1], MansouManagedSourceKind.novel),
    ];
  }

  @override
  Future<void> saveSubscription(
    LibrarySource source, {
    required MansouManagedSourceKind kind,
    String? id,
    required String name,
    required String url,
    required String cdnBaseUrl,
    required bool enabled,
    required MansouImportCancellation cancellation,
  }) async {
    _check(source, cancellation);
    final title = name.trim();
    final address = _url(url);
    final cdn = kind == MansouManagedSourceKind.comic ? cdnBaseUrl.trim() : '';
    if (title.isEmpty || title.length > 100) {
      throw const FormatException('Invalid subscription name');
    }
    if (cdn.isNotEmpty) _url(cdn);
    if (id != null) {
      _id(id);
      if (kind == MansouManagedSourceKind.novel && id == 'local') {
        throw const FormatException('Built-in group');
      }
    }
    final path = _path(kind);
    final body = {
      'name': title,
      'url': address.toString(),
      'enabled': enabled,
      if (kind == MansouManagedSourceKind.comic) 'cdnBaseUrl': cdn,
    };
    final state = await transport.json(
      source,
      id == null ? path : '$path/${Uri.encodeComponent(id)}',
      method: id == null ? 'POST' : 'PUT',
      body: body,
      cancellation: cancellation,
    );
    final matches = _subscriptions(
      state,
      kind,
    ).where((r) => id == null ? r.url == address : r.id == id).toList();
    if (matches.length != 1 ||
        matches.single.name != title ||
        matches.single.url != address ||
        matches.single.enabled != enabled ||
        (kind == MansouManagedSourceKind.comic &&
            matches.single.cdnBaseUrl != cdn)) {
      throw const FormatException('Subscription save not confirmed');
    }
  }

  @override
  Future<void> refreshSubscription(
    LibrarySource source,
    MansouSubscription target,
    MansouImportCancellation cancellation,
  ) async {
    _check(source, cancellation);
    _editable(target);
    if (target.kind == MansouManagedSourceKind.comic) {
      await comicSubscriptions.refresh(source, target.id, cancellation);
    } else {
      final state = await transport.json(
        source,
        '${_path(target.kind)}/${Uri.encodeComponent(target.id)}/refresh',
        method: 'POST',
        cancellation: cancellation,
      );
      if (!_subscriptions(state, target.kind).any((r) => r.id == target.id)) {
        throw const FormatException('Refresh result not confirmed');
      }
    }
  }

  @override
  Future<void> removeSubscription(
    LibrarySource source,
    MansouSubscription target,
    MansouImportCancellation cancellation,
  ) async {
    _check(source, cancellation);
    _editable(target);
    final state = await transport.json(
      source,
      '${_path(target.kind)}/${Uri.encodeComponent(target.id)}',
      method: 'DELETE',
      cancellation: cancellation,
    );
    if (_subscriptions(state, target.kind).any((r) => r.id == target.id)) {
      throw const FormatException('Subscription removal not confirmed');
    }
    if (target.kind == MansouManagedSourceKind.novel &&
        _list(_map(state)['sources'])
            .any((r) => _map(r)['groupId'] == target.id)) {
      throw const FormatException('Subscription sources remain');
    }
  }
}

String _path(MansouManagedSourceKind kind) =>
    kind == MansouManagedSourceKind.comic
    ? 'source-repository'
    : 'novels/subscriptions';
void _editable(MansouSubscription row) {
  _id(row.id);
  if (!row.editable) throw const FormatException('Built-in subscription');
}

Map<String, dynamic> _map(Object? value) {
  if (value is! Map<String, dynamic>) {
    throw const FormatException('Invalid metadata');
  }
  return value;
}

List<dynamic> _list(Object? value) {
  if (value is! List) throw const FormatException('Invalid metadata list');
  return value;
}

String _text(Object? value) {
  if (value is! String || value.trim().isEmpty) {
    throw const FormatException('Invalid metadata text');
  }
  return value;
}

String _id(Object? value) {
  final id = _text(value);
  if (id == '.' || id == '..' || id.length > 200 || id.contains('\u0000')) {
    throw const FormatException('Invalid identity');
  }
  return id;
}

int _count(Object? value) {
  if (value is! int || value < 0) throw const FormatException('Invalid count');
  return value;
}

Uri _url(String value) {
  final u = Uri.tryParse(value.trim());
  if (u == null ||
      !['http', 'https'].contains(u.scheme) ||
      u.host.isEmpty ||
      u.userInfo.isNotEmpty ||
      u.hasFragment ||
      value.length > 8192) {
    throw const FormatException('Invalid subscription URL');
  }
  return u.path.isEmpty ? u.replace(path: '/') : u;
}

List<MansouSubscription> _subscriptions(
  Object? value,
  MansouManagedSourceKind kind,
) {
  final rows = _list(_map(value)['subscriptions']);
  final ids = <String>{};
  return [
    for (final value in rows)
      (() {
        final row = _map(value);
        final id = _id(row['id']);
        if (!ids.add(id)) throw const FormatException('Duplicate subscription');
        final enabled = row['enabled'];
        if (enabled is! bool) {
          throw const FormatException('Invalid enabled flag');
        }
        final local = kind == MansouManagedSourceKind.novel && id == 'local';
        final url = local ? null : _url(_text(row['url']));
        final cdn = kind == MansouManagedSourceKind.comic
            ? (row['cdnBaseUrl'] as String? ?? '')
            : '';
        if (cdn.isNotEmpty) _url(cdn);
        return MansouSubscription(
          kind: kind,
          id: id,
          name: _text(row['name']),
          enabled: enabled,
          count: _count(
            row[kind == MansouManagedSourceKind.comic
                ? 'sourceCount'
                : 'count'],
          ),
          url: url,
          cdnBaseUrl: cdn,
          error: row['error'] as String?,
        );
      })(),
  ];
}
