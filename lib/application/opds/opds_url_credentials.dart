/// URL 中的认证参数只留在安全存储；普通模型使用不含密钥的稳定占位符。
class OpdsUrlCredentials {
  OpdsUrlCredentials({
    required this.origin,
    required Map<String, String> secrets,
    this.previousOrigins = const [],
  }) : secrets = Map.unmodifiable(secrets);

  final String origin;
  final Map<String, String> secrets;
  final List<OpdsUrlCredentials> previousOrigins;

  Iterable<OpdsUrlCredentials> get origins sync* {
    yield this;
    for (final previous in previousOrigins) {
      yield* previous.origins;
    }
  }

  Map<String, Object> toJson() => {
    'origin': origin,
    'secrets': secrets,
    if (previousOrigins.isNotEmpty)
      'previousOrigins': [for (final item in previousOrigins) item.toJson()],
  };

  factory OpdsUrlCredentials.fromJson(Map<String, dynamic> data) =>
      OpdsUrlCredentials(
        origin: data['origin'] as String,
        secrets: Map<String, String>.from(data['secrets'] as Map),
        previousOrigins: [
          for (final item in data['previousOrigins'] as List? ?? const [])
            OpdsUrlCredentials.fromJson(Map<String, dynamic>.from(item as Map)),
        ],
      );

  /// 保留已有占位符，再追加历史地址中的密钥；换主机后旧下载仍可还原其原地址。
  static OpdsUrlCredentials merge(
    String primaryOrigin,
    Iterable<OpdsUrlCredentials> credentials,
  ) {
    final grouped = <String, Map<String, String>>{};
    for (final credentials in credentials) {
      for (final item in credentials.origins) {
        if (!grouped.containsKey(item.origin)) {
          grouped[item.origin] = Map.of(item.secrets);
          continue;
        }
        final values = grouped[item.origin]!;
        for (final entry in item.secrets.entries) {
          if (values.containsValue(entry.value)) continue;
          var key = entry.key;
          for (var index = 0; values.containsKey(key); index++) {
            key = '$marker${index}__';
          }
          values[key] = entry.value;
        }
      }
    }
    return OpdsUrlCredentials(
      origin: primaryOrigin,
      secrets: grouped.remove(primaryOrigin) ?? {},
      previousOrigins: [
        for (final entry in grouped.entries)
          OpdsUrlCredentials(origin: entry.key, secrets: entry.value),
      ],
    );
  }

  static const marker = '__fbooks_opds_secret_';

  static const displayMask = '••••';

  static String displayEndpoint(Uri? endpoint) =>
      (endpoint?.toString() ?? '').replaceAll(
        RegExp(r'__fbooks_opds_secret_[A-Za-z0-9_-]+?__'),
        displayMask,
      );

  /// 无所属书籍的书单封面也必须能确定认证来源，避免同主机不同账号混用。
  OpdsUrlCredentials scoped(
    String namespace, {
    OpdsUrlCredentials? preserving,
  }) {
    final previous = preserving?.origins
        .where((item) => item.origin == origin)
        .firstOrNull;
    final prefix = '$marker${namespace}_';
    final values = <String, String>{
      if (previous != null) ...previous.secrets,
      for (final entry in secrets.entries)
        if (entry.key.startsWith(prefix)) entry.key: entry.value,
    };
    for (final value in secrets.values.toSet()) {
      if (values.entries.any(
        (entry) => entry.key.startsWith(prefix) && entry.value == value,
      )) {
        continue;
      }
      var index = 0;
      while (values.containsKey('$prefix${index}__')) {
        index++;
      }
      values['$prefix${index}__'] = value;
    }
    return OpdsUrlCredentials(
      origin: origin,
      secrets: values,
      previousOrigins: [
        for (final item in previousOrigins)
          item.scoped(namespace, preserving: preserving),
      ],
    );
  }

  static String? scopeOf(Uri uri) {
    final matches = RegExp(r'__fbooks_opds_secret_([0-9a-f-]{36})_\d+__')
        .allMatches(uri.toString())
        .map((match) => match.group(1)!)
        .toSet();
    if (matches.length != 1) return null;
    return matches.single;
  }

  static OpdsUrlCredentials? fromEndpoint(Uri endpoint) {
    final values = <String>{};
    final segments = endpoint.pathSegments;
    // Kavita 的 OPDS 根及其分类/下载链接把 API key 放在路径中。
    for (var i = 0; i + 2 < segments.length; i++) {
      if (segments[i].toLowerCase() == 'api' &&
          segments[i + 1].toLowerCase() == 'opds' &&
          segments[i + 2].isNotEmpty &&
          !segments[i + 2].startsWith(marker)) {
        values.add(segments[i + 2]);
      }
    }
    for (final entry in endpoint.queryParametersAll.entries) {
      if (const {
        'apikey',
        'api_key',
        'token',
        'access_token',
        'key',
        'password',
      }.contains(entry.key.toLowerCase())) {
        values.addAll(
          entry.value.where(
            (value) => value.isNotEmpty && !value.startsWith(marker),
          ),
        );
      }
    }
    if (values.isEmpty) return null;
    return OpdsUrlCredentials(
      origin: endpoint.origin,
      secrets: {
        for (final (index, value) in values.indexed) '$marker${index}__': value,
      },
    );
  }

  Uri conceal(Uri uri) => _rewrite(uri, reveal: false);
  Uri reveal(Uri uri) => _rewrite(uri, reveal: true);

  Uri _rewrite(Uri uri, {required bool reveal}) {
    final targetOrigin = uri.hasAuthority ? uri.origin : null;
    for (final item in origins) {
      if (item.origin == targetOrigin) continue;
      if (item.secrets.values.any(
        (value) =>
            uri.toString().contains(value) ||
            uri.toString().contains(Uri.encodeComponent(value)),
      )) {
        throw const FormatException(
          'OPDS credential URL has a different origin',
        );
      }
    }
    final target = origins
        .where((item) => item.origin == targetOrigin)
        .firstOrNull;
    if (target != null && !identical(target, this)) {
      return target._rewrite(uri, reveal: reveal);
    }
    final text = uri.toString();
    final sameOrigin = uri.hasAuthority && uri.origin == origin;
    if (reveal && !sameOrigin) {
      if (secrets.keys.any(text.contains) ||
          secrets.values.any(
            (value) =>
                text.contains(value) ||
                text.contains(Uri.encodeComponent(value)),
          )) {
        throw const FormatException(
          'OPDS credential URL has a different origin',
        );
      }
      return uri;
    }
    String replaceValue(String value) {
      for (final entry in secrets.entries) {
        if (value == (reveal ? entry.key : entry.value)) {
          return reveal ? entry.value : entry.key;
        }
      }
      return value;
    }

    final segments = uri.pathSegments;
    final replaced = segments.map(replaceValue).toList();
    final pathChanged = List.generate(
      segments.length,
      (i) => segments[i] != replaced[i],
    ).any((changed) => changed);
    // 保留 OpenSearch 模板、重复参数和原编码；只重编码实际替换的参数值。
    final query = uri.query
        .split('&')
        .map((part) {
          final equal = part.indexOf('=');
          if (equal < 0) return part;
          final encoded = part.substring(equal + 1);
          final value = Uri.decodeQueryComponent(encoded);
          final replacement = replaceValue(value);
          return replacement == value
              ? part
              : '${part.substring(0, equal + 1)}${Uri.encodeQueryComponent(replacement)}';
        })
        .join('&');
    final result = uri.replace(
      path: pathChanged
          ? '${uri.path.startsWith('/') ? '/' : ''}${replaced.map(Uri.encodeComponent).join('/')}'
          : null,
      query: query == uri.query ? null : query,
    );
    if (!reveal && !sameOrigin && result != uri) {
      throw const FormatException(
        'OPDS response exposes credentials to another origin',
      );
    }
    return result;
  }
}
