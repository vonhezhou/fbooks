import 'dart:convert';

import 'package:fbooks/application/opds/opds_url_credentials.dart';

/// OPDS 的 Basic 与 URL 认证信息，仅由安全存储持久化。
class OpdsCredentials {
  const OpdsCredentials({
    this.username = '',
    this.password = '',
    this.url,
    this.migrationTargetId,
    this.migrationPreviousIds = const [],
    this.migrationEndpoint,
  });

  final String username;
  final String password;
  final OpdsUrlCredentials? url;

  // 跨安全存储/SQLite/偏好的迁移记录本身也只能保存在安全存储。
  final String? migrationTargetId;
  // 完成后保留旧来源身份，重复恢复旧备份时复用当前来源；不写入数据库。
  final List<String> migrationPreviousIds;
  final String? migrationEndpoint;

  bool get hasBasic => username.isNotEmpty || password.isNotEmpty;

  String get authorizationHeader =>
      'Basic ${base64.encode(utf8.encode('$username:$password'))}';
}
