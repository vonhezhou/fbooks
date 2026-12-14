import 'dart:convert';

/// 首期插件只描述 HTTP/JSON 映射，不解释脚本或任意表达式。
class SourcePlugin {
  SourcePlugin._(
    this.json,
    this.id,
    this.version,
    this.name,
    this.origins,
    this.browse,
    this.search,
    this.details,
    this.fields,
    this.bearer,
  );
  final String json, id, name;
  final int version;
  final Set<String> origins;
  final PluginRequest browse, search;
  final PluginRequest? details;
  final Map<String, String> fields;
  final bool bearer;

  static SourcePlugin parse(String input) {
    try {
      if (utf8.encode(input).length > 65536) throw const FormatException();
      final value = jsonDecode(input);
      if (value is! Map<String, dynamic>) throw const FormatException();
      _keys(value, {
        'schema',
        'id',
        'version',
        'name',
        'origins',
        'auth',
        'browse',
        'search',
        'details',
        'fields',
      });
      if (value['schema'] != 1 ||
          value['version'] is! int ||
          value['version'] < 1 ||
          value['id'] is! String ||
          !RegExp(r'^[a-z0-9][a-z0-9.-]{2,79}$').hasMatch(value['id']) ||
          value['name'] is! String ||
          (value['name'] as String).trim().isEmpty ||
          (value['name'] as String).length > 120 ||
          !['none', 'bearer'].contains(value['auth'])) {
        throw const FormatException();
      }
      final rawOrigins = value['origins'] as List;
      if (rawOrigins.isEmpty || rawOrigins.length > 8) {
        throw const FormatException();
      }
      final origins = <String>{};
      for (final entry in rawOrigins) {
        final uri = Uri.parse(entry as String);
        if (!['https', 'http'].contains(uri.scheme) ||
            uri.host.isEmpty ||
            uri.host.contains('*') ||
            uri.userInfo.isNotEmpty ||
            uri.hasQuery ||
            uri.hasFragment ||
            (uri.path.isNotEmpty && uri.path != '/')) {
          throw const FormatException();
        }
        origins.add(uri.origin);
      }
      final fields = Map<String, String>.from(value['fields'] as Map);
      _keys(fields, {
        'id',
        'title',
        'authors',
        'description',
        'format',
        'download',
      });
      if (!['id', 'title', 'format', 'download'].every(fields.containsKey)) {
        throw const FormatException();
      }
      for (final pointer in fields.values) {
        pluginPointer(null, pointer);
      }
      return SourcePlugin._(
        jsonEncode(value),
        value['id'],
        value['version'],
        value['name'],
        Set.unmodifiable(origins),
        PluginRequest.parse(value['browse']),
        PluginRequest.parse(value['search']),
        value['details'] == null ? null : PluginRequest.parse(value['details']),
        Map.unmodifiable(fields),
        value['auth'] == 'bearer',
      );
    } catch (_) {
      // JSON 异常可能包含原始配置，不传播输入正文。
      throw const FormatException('Invalid source plugin definition');
    }
  }

  Uri endpoint(String input) {
    final uri = Uri.parse(input.trim());
    checkUri(uri);
    if (uri.hasQuery ||
        uri.hasFragment ||
        uri.pathSegments.any(
          (s) => s == '..' || s == '.' || s.contains('\\'),
        )) {
      throw const FormatException('Invalid plugin endpoint');
    }
    return uri.replace(path: '${uri.path.replaceAll(RegExp(r'/+$'), '')}/');
  }

  void checkUri(Uri uri) {
    if (!['http', 'https'].contains(uri.scheme) ||
        uri.userInfo.isNotEmpty ||
        uri.hasFragment ||
        !origins.contains(uri.origin)) {
      throw const FormatException('Plugin network permission denied');
    }
  }
}

class PluginRequest {
  PluginRequest._(this.path, this.query, this.items, this.next);
  final String path, items;
  final String? next;
  final Map<String, String> query;
  static PluginRequest parse(dynamic raw) {
    final value = Map<String, dynamic>.from(raw as Map);
    _keys(value, {'path', 'query', 'items', 'next'});
    final path = value['path'] as String;
    if (path.length > 512 ||
        !RegExp(r'^[a-zA-Z0-9_/-]*$').hasMatch(path) ||
        path.startsWith('/') ||
        path.contains('//')) {
      throw const FormatException();
    }
    final query = Map<String, String>.from(value['query'] as Map? ?? {});
    if (query.length > 12) throw const FormatException();
    for (final entry in query.entries) {
      if (!RegExp(r'^[a-zA-Z0-9_-]{1,64}$').hasMatch(entry.key) ||
          entry.value.length > 256 ||
          RegExp(r'\{[^}]*\}')
              .allMatches(entry.value)
              .any((m) => !['{query}', '{page}', '{id}'].contains(m[0])) ||
          entry.value
              .replaceAll(RegExp(r'\{(query|page|id)\}'), '')
              .contains(RegExp(r'[{}\r\n]'))) {
        throw const FormatException();
      }
    }
    final items = value['items'] as String;
    pluginPointer(null, items);
    final next = value['next'] as String?;
    if (next != null) pluginPointer(null, next);
    return PluginRequest._(path, Map.unmodifiable(query), items, next);
  }

  Uri uri(Uri endpoint, {String keyword = '', String id = '', int page = 1}) =>
      endpoint
          .resolve(path)
          .replace(
            queryParameters: query.isEmpty
                ? null
                : {
                    for (final entry in query.entries)
                      entry.key: entry.value.replaceAllMapped(
                        RegExp(r'\{(query|page|id)\}'),
                        (match) => switch (match[1]) {
                          'query' => keyword,
                          'page' => '$page',
                          _ => id,
                        },
                      ),
                  },
          );
}

Object? pluginPointer(Object? value, String pointer) {
  if (pointer.length > 512 ||
      (pointer.isNotEmpty && !pointer.startsWith('/')) ||
      RegExp(r'~(?![01])').hasMatch(pointer)) {
    throw const FormatException('Invalid JSON pointer');
  }
  if (pointer.isEmpty) return value;
  for (final raw in pointer.substring(1).split('/')) {
    final key = raw.replaceAll('~1', '/').replaceAll('~0', '~');
    value = value is Map
        ? value[key]
        : value is List &&
              int.tryParse(key) != null &&
              int.parse(key) >= 0 &&
              int.parse(key) < value.length
        ? value[int.parse(key)]
        : null;
  }
  return value;
}

void _keys(Map value, Set<String> allowed) {
  if (value.keys.any((key) => !allowed.contains(key))) {
    throw const FormatException();
  }
}
