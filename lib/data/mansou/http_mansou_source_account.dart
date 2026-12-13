import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_account.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/data/sources/http_mansou_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';

class HttpMansouSourceAccount implements MansouSourceAccountClient {
  const HttpMansouSourceAccount(this.transport);
  final HttpMansouCatalog transport;

  Future<dynamic> _json(
    LibrarySource server,
    String path, {
    String? method,
    Object? body,
    required MansouImportCancellation cancellation,
  }) async {
    try {
      return await transport.json(
        server,
        path,
        method: method,
        body: body,
        cancellation: cancellation,
      );
    } on FormatException {
      // JSON 解码异常可能携带整个响应；不向外传播响应正文。
      throw const FormatException('Invalid source account response');
    }
  }

  String _path(LibrarySource server, MansouManagedSourceKey key) {
    if (server.kind != LibrarySourceKind.mansou ||
        server.endpoint == null ||
        key.id.isEmpty ||
        key.id.length > 200 ||
        key.id.contains(RegExp(r'[\x00-\x1f\x7f]'))) {
      throw ArgumentError('Invalid source account target');
    }
    return '${key.kind == MansouManagedSourceKind.comic ? 'sources' : 'novels/sources'}/${Uri.encodeComponent(key.id)}';
  }

  @override
  Future<MansouSourceAccount> account(
    LibrarySource server,
    MansouManagedSourceKey key,
    MansouImportCancellation cancellation,
  ) async => _account(
    await _json(
      server,
      '${_path(server, key)}/${key.kind == MansouManagedSourceKind.comic ? 'auth' : 'account'}',
      cancellation: cancellation,
    ),
    key.kind,
  );

  @override
  Future<MansouSourceAccount> login(
    LibrarySource server,
    MansouManagedSourceKey key,
    MansouSourceAccount capability,
    MansouLoginMethod method,
    Map<String, String> values,
    MansouImportCancellation cancellation,
  ) async {
    cancellation.check();
    final fields = capability.fieldsFor(method);
    if (!capability.methods.contains(method) ||
        values.length != fields.length ||
        fields.any((f) => !values.containsKey(f.name)) ||
        values.values.any((v) => v.isEmpty || v.length > 4096)) {
      // 不把输入值附在异常中。
      throw ArgumentError('Invalid source login fields');
    }
    final comic = key.kind == MansouManagedSourceKind.comic;
    final Object body = comic
        ? method == MansouLoginMethod.password
              ? {
                  'method': 'password',
                  'username': values['username'],
                  'password': values['password'],
                }
              : {
                  'method': 'cookies',
                  'values': fields.map((f) => values[f.name]!).toList(),
                }
        : {
            'values': {
              ...values,
              if (method == MansouLoginMethod.cookies) 'method': 'cookies',
            },
          };
    return _account(
      await _json(
        server,
        '${_path(server, key)}/${comic ? 'auth/login' : 'login'}',
        body: body,
        cancellation: cancellation,
      ),
      key.kind,
    );
  }

  @override
  Future<MansouSourceAccount> logout(
    LibrarySource server,
    MansouManagedSourceKey key,
    MansouImportCancellation cancellation,
  ) async => _account(
    await _json(
      server,
      '${_path(server, key)}/${key.kind == MansouManagedSourceKind.comic ? 'auth/logout' : 'account'}',
      method: key.kind == MansouManagedSourceKind.comic ? 'POST' : 'DELETE',
      cancellation: cancellation,
    ),
    key.kind,
  );

  String _cookiesPath(LibrarySource server, MansouManagedSourceKey key) {
    if (key.kind != MansouManagedSourceKind.comic) {
      throw ArgumentError('Cookie management requires a comic source');
    }
    return '${_path(server, key)}/cookies';
  }

  @override
  Future<List<MansouStoredCookie>> cookies(
    LibrarySource server,
    MansouManagedSourceKey key,
    MansouImportCancellation cancellation,
  ) async {
    final value = await _json(
      server,
      _cookiesPath(server, key),
      cancellation: cancellation,
    );
    if (value is! List) _invalid();
    return [
      for (final row in value)
        if (row is Map && (row['key'] ?? row['name']) is String)
          MansouStoredCookie(
            (row['key'] ?? row['name']) as String,
            row['domain'] is String ? row['domain'] as String : '',
          )
        else
          _invalid(),
    ];
  }

  @override
  Future<void> importCookies(
    LibrarySource server,
    MansouManagedSourceKey key,
    Uri target,
    String text,
    MansouImportCancellation cancellation,
  ) async {
    if (!{'http', 'https'}.contains(target.scheme) ||
        target.host.isEmpty ||
        target.userInfo.isNotEmpty ||
        text.trim().isEmpty) {
      throw ArgumentError('Invalid cookie import');
    }
    await _json(
      server,
      _cookiesPath(server, key),
      method: 'PUT',
      body: {'url': target.toString(), 'text': text},
      cancellation: cancellation,
    );
  }

  @override
  Future<void> clearCookies(
    LibrarySource server,
    MansouManagedSourceKey key,
    MansouImportCancellation cancellation,
  ) async {
    await _json(
      server,
      _cookiesPath(server, key),
      method: 'DELETE',
      cancellation: cancellation,
    );
  }
}

Never _invalid() =>
    throw const FormatException('Invalid source account response');

MansouSourceAccount _account(Object? value, MansouManagedSourceKind kind) {
  if (value is! Map || value['loggedIn'] is! bool) _invalid();
  final comic = kind == MansouManagedSourceKind.comic;
  if (!comic && value['loginSupported'] is! bool) _invalid();
  final rawMethods = value['methods'];
  if ((comic || rawMethods != null) && rawMethods is! List) _invalid();
  final methods = <MansouLoginMethod>[
    if ((rawMethods as List?)?.contains('password') ??
        (!comic && value['loginSupported'] == true))
      MansouLoginMethod.password,
    if (rawMethods?.contains('cookies') == true) MansouLoginMethod.cookies,
  ];
  if (!comic && value['loginSupported'] == false) methods.clear();
  final fields = <MansouLoginField>[];
  if (comic) {
    fields.addAll(const [
      MansouLoginField('username', 'username'),
      MansouLoginField('password', 'password', secret: true),
    ]);
  } else {
    final raw = value['fields'];
    if (raw is! List || raw.length > 20) _invalid();
    for (final field in raw) {
      if (field is! Map ||
          field['name'] is! String ||
          (field['name'] as String).isEmpty ||
          field['label'] is! String ||
          !{'text', 'password'}.contains(field['type']) ||
          fields.any((f) => f.name == field['name'])) {
        _invalid();
      }
      fields.add(
        MansouLoginField(
          field['name'] as String,
          field['label'] as String,
          secret: field['type'] == 'password',
        ),
      );
    }
  }
  final rawCookies = comic ? value['cookieFields'] : null;
  if (comic && (rawCookies is! List || rawCookies.length > 20)) _invalid();
  final cookies = <MansouLoginField>[];
  if (comic) {
    for (final name in rawCookies as List) {
      if (name is! String || name.isEmpty) _invalid();
      // 使用位置身份，插件可声明重复的显示名称；仍按服务端顺序提交。
      cookies.add(
        MansouLoginField('cookie-${cookies.length}', name, secret: true),
      );
    }
  } else if (methods.contains(MansouLoginMethod.cookies)) {
    // 当前小说 methods 扩展由内置 Z-Library 提供，字段与其明确契约一致。
    cookies.addAll(const [
      MansouLoginField('remix_userid', 'remix_userid', secret: true),
      MansouLoginField('remix_userkey', 'remix_userkey', secret: true),
    ]);
  }
  final rawQuota = value['quota'];
  ({int used, int limit, int remaining})? quota;
  if (rawQuota != null) {
    if (rawQuota is! Map ||
        [
          'used',
          'limit',
          'remaining',
        ].any((k) => rawQuota[k] is! int || (rawQuota[k] as int) < 0)) {
      _invalid();
    }
    quota = (
      used: rawQuota['used'] as int,
      limit: rawQuota['limit'] as int,
      remaining: rawQuota['remaining'] as int,
    );
  }
  return MansouSourceAccount(
    loggedIn: value['loggedIn'] as bool,
    methods: methods,
    fields: fields,
    cookieFields: cookies,
    webviewUnsupported: value['webview'] == 'unsupported',
    quota: quota,
  );
}
