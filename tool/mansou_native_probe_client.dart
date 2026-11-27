// 原生验收只允许写配置中本次创建的小说测试源，其他来源一律在网络前拒绝。
import 'dart:io';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/application/mansou/mansou_token_repository.dart';
import 'package:fbooks/data/mansou/http_mansou_source_administration.dart';
import 'package:fbooks/data/sources/http_mansou_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:http/http.dart' as http;

class NativeProbeNoTokens implements MansouTokenRepository {
  @override
  Future<String?> load(String sourceId) async => null;

  @override
  Future<void> save(String sourceId, String? token) =>
      throw UnsupportedError('Probe cannot change credentials');
}

class NativeProbeMansouClient implements MansouSourceAdministrationClient {
  NativeProbeMansouClient(this.root, this.allowed, {http.Client? network})
    : _delegate = HttpMansouSourceAdministration(
        HttpMansouCatalog(network ?? http.Client(), NativeProbeNoTokens()),
      );

  final Directory root;
  final Set<String> allowed;
  final HttpMansouSourceAdministration _delegate;
  final calls = <Map<String, Object?>>[];

  void _guard(Iterable<MansouManagedSourceKey> keys) {
    if (keys.any(
      (key) =>
          key.kind != MansouManagedSourceKind.novel ||
          !allowed.contains(key.id),
    )) {
      throw StateError('Only this run\'s novel test sources may be changed');
    }
  }

  @override
  Future<List<MansouManagedSource>> list(
    LibrarySource source,
    MansouImportCancellation cancellation,
  ) => _delegate.list(source, cancellation);

  @override
  Future<void> setEnabled(
    LibrarySource source,
    List<MansouManagedSourceKey> keys,
    bool enabled,
    MansouImportCancellation cancellation,
  ) async {
    _guard(keys);
    cancellation.check();
    final simulatedFailure = File('${root.path}/fail-write').existsSync();
    calls.add({
      'action': 'enabled',
      'ids': keys.map((key) => key.id).toList(),
      'value': enabled,
      'simulatedFailure': simulatedFailure,
    });
    if (simulatedFailure) throw const MansouRequestException(503);
    await _delegate.setEnabled(source, keys, enabled, cancellation);
  }

  @override
  Future<void> setFavorite(
    LibrarySource source,
    MansouManagedSourceKey key,
    bool favorite,
    MansouImportCancellation cancellation,
  ) async {
    _guard([key]);
    cancellation.check();
    calls.add({
      'action': 'favorite',
      'ids': [key.id],
      'value': favorite,
    });
    await _delegate.setFavorite(source, key, favorite, cancellation);
  }
}
