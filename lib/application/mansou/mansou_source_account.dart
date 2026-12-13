import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/domain/library/library_source.dart';

enum MansouLoginMethod { password, cookies }

class MansouLoginField {
  const MansouLoginField(this.name, this.label, {this.secret = false});
  final String name;
  final String label;
  final bool secret;
}

/// 只描述服务能力与状态，永远不包含已保存的账号、密码或 Cookie 值。
class MansouSourceAccount {
  MansouSourceAccount({
    required this.loggedIn,
    required List<MansouLoginMethod> methods,
    required List<MansouLoginField> fields,
    List<MansouLoginField> cookieFields = const [],
    this.webviewUnsupported = false,
    this.quota,
  }) : methods = List.unmodifiable(methods),
       fields = List.unmodifiable(fields),
       cookieFields = List.unmodifiable(cookieFields);
  final bool loggedIn;
  final List<MansouLoginMethod> methods;
  final List<MansouLoginField> fields;
  final List<MansouLoginField> cookieFields;
  final bool webviewUnsupported;
  final ({int used, int limit, int remaining})? quota;

  List<MansouLoginField> fieldsFor(MansouLoginMethod method) =>
      method == MansouLoginMethod.cookies ? cookieFields : fields;
}

class MansouStoredCookie {
  const MansouStoredCookie(this.name, this.domain);
  final String name;
  final String domain;
}

abstract interface class MansouSourceAccountClient {
  Future<MansouSourceAccount> account(
    LibrarySource server,
    MansouManagedSourceKey key,
    MansouImportCancellation cancellation,
  );
  Future<MansouSourceAccount> login(
    LibrarySource server,
    MansouManagedSourceKey key,
    MansouSourceAccount capability,
    MansouLoginMethod method,
    Map<String, String> values,
    MansouImportCancellation cancellation,
  );
  Future<MansouSourceAccount> logout(
    LibrarySource server,
    MansouManagedSourceKey key,
    MansouImportCancellation cancellation,
  );
  Future<List<MansouStoredCookie>> cookies(
    LibrarySource server,
    MansouManagedSourceKey key,
    MansouImportCancellation cancellation,
  );
  Future<void> importCookies(
    LibrarySource server,
    MansouManagedSourceKey key,
    Uri target,
    String text,
    MansouImportCancellation cancellation,
  );
  Future<void> clearCookies(
    LibrarySource server,
    MansouManagedSourceKey key,
    MansouImportCancellation cancellation,
  );
}
