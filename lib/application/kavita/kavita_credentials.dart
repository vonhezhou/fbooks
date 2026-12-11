import 'dart:convert';

import 'package:fbooks/application/kavita/kavita_client.dart';
import 'package:fbooks/domain/library/library_source.dart';

const _prefix = 'kavita-credential-v1:';

/// 密钥和规范地址共同存于安全存储；旧任务不能按来源 ID 取出新地址的密钥。
String bindKavitaToken(LibrarySource source, String token) =>
    '$_prefix${jsonEncode({'endpoint': normalizeKavitaEndpoint(source.endpoint.toString()).toString(), 'token': token})}';

String? resolveKavitaToken(LibrarySource source, String? stored) {
  if (stored == null) return null;
  final endpoint = normalizeKavitaEndpoint(source.endpoint.toString())
      .toString();
  if (!stored.startsWith(_prefix)) {
    // 首期旧记录只在来源 ID 仍证明原始地址时兼容；编辑后重存会生成绑定记录。
    if (source.id != 'kavita:$endpoint') {
      throw const KavitaRequestException(401);
    }
    return stored;
  }
  try {
    final value = jsonDecode(stored.substring(_prefix.length));
    if (value is! Map ||
        value['endpoint'] != endpoint ||
        value['token'] is! String) {
      throw const FormatException();
    }
    return value['token'] as String;
  } catch (_) {
    throw const KavitaRequestException(401);
  }
}
