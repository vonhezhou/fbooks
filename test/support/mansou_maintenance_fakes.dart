import 'dart:async';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/application/mansou/mansou_source_maintenance.dart';
import 'package:fbooks/domain/library/library_source.dart';

MansouManagedSource maintenanceSource(
  String id, {
  bool removable = true,
  String version = '1.0.0',
  MansouManagedSourceKind kind = MansouManagedSourceKind.comic,
}) => MansouManagedSource(
  key: (kind: kind, id: id),
  name: 'Source $id',
  enabled: true,
  favorite: false,
  version: version,
  canRemove: removable,
);

/// 只替代服务器边界；页面仍使用真实的删除分组用例与交互状态。
class MaintenanceServerFake
    implements MansouSourceMaintenanceClient, MansouSourceAdministrationClient {
  List<MansouManagedSource> installed = [
    maintenanceSource('a'),
    maintenanceSource('b'),
    maintenanceSource('builtin', removable: false),
  ];
  List<MansouSubscription> groups = [
    MansouSubscription(
      kind: MansouManagedSourceKind.comic,
      id: 'comic',
      name: 'Comic repo',
      enabled: true,
      count: 2,
      url: Uri.parse('https://comic.test/index.json'),
    ),
    const MansouSubscription(
      kind: MansouManagedSourceKind.novel,
      id: 'local',
      name: 'Local rules',
      enabled: true,
      count: 1,
    ),
    MansouSubscription(
      kind: MansouManagedSourceKind.novel,
      id: 'novel',
      name: 'Novel repo',
      enabled: true,
      count: 2,
      url: Uri.parse('https://novel.test/index.json'),
    ),
  ];
  final calls = <({String action, List<String> ids})>[];
  final failedRemovals = <String>{};
  bool failLoad = false;
  Completer<void>? gate;
  @override
  Future<List<MansouManagedSource>> list(
    LibrarySource source,
    MansouImportCancellation cancellation,
  ) async {
    if (failLoad) throw const MansouRequestException(401);
    return List.of(installed);
  }

  @override
  Future<List<MansouInstallableSource>> available(
    LibrarySource source,
    MansouImportCancellation cancellation,
  ) async => const [
    MansouInstallableSource(
      reference: 'a#a.js',
      key: 'a',
      name: 'Source a',
      version: '1.0.0',
      subscription: 'Comic repo',
      variant: 'a.js',
    ),
    MansouInstallableSource(
      reference: 'a#new.js',
      key: 'a',
      name: 'Source a',
      version: '2.0.0',
      subscription: 'Comic repo',
      variant: 'new.js',
    ),
  ];
  @override
  Future<List<MansouSubscription>> subscriptions(
    LibrarySource source,
    MansouImportCancellation cancellation,
  ) async => List.of(groups);
  @override
  Future<void> install(
    LibrarySource source,
    MansouInstallableSource target,
    MansouImportCancellation cancellation,
  ) async {
    calls.add((action: 'install', ids: [target.reference]));
    await gate?.future;
    cancellation.check();
    installed = [
      for (final row in installed)
        if (row.key.id != target.key) row,
      maintenanceSource(target.key, version: target.version),
    ];
  }

  @override
  Future<void> remove(
    LibrarySource source,
    List<MansouManagedSourceKey> keys,
    MansouImportCancellation cancellation,
  ) async {
    calls.add((action: 'remove', ids: keys.map((k) => k.id).toList()));
    await gate?.future;
    cancellation.check();
    if (keys.any((k) => failedRemovals.contains(k.id))) {
      throw const MansouRequestException(409, code: 'DOWNLOAD_BUSY');
    }
    installed.removeWhere((r) => keys.contains(r.key));
  }

  @override
  Future<MansouNovelImportResult> importNovels(
    LibrarySource source,
    String json,
    MansouImportCancellation cancellation,
  ) async {
    calls.add((action: 'import', ids: [json]));
    await gate?.future;
    cancellation.check();
    return const MansouNovelImportResult(1, [
      MansouRejectedRule('Browser rule', MansouRuleRejection.browser),
    ]);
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
    calls.add((
      action: 'save',
      ids: [kind.name, id ?? 'new', name, url, cdnBaseUrl, enabled.toString()],
    ));
    await gate?.future;
    cancellation.check();
    groups = [
      for (final row in groups)
        if (row.id != id) row,
      MansouSubscription(
        kind: kind,
        id: id ?? 'new',
        name: name,
        enabled: enabled,
        count: 1,
        url: Uri.parse(url),
        cdnBaseUrl: cdnBaseUrl,
      ),
    ];
  }

  @override
  Future<void> refreshSubscription(
    LibrarySource source,
    MansouSubscription target,
    MansouImportCancellation cancellation,
  ) async {
    calls.add((action: 'refresh', ids: [target.id]));
  }

  @override
  Future<void> removeSubscription(
    LibrarySource source,
    MansouSubscription target,
    MansouImportCancellation cancellation,
  ) async {
    calls.add((action: 'removeSubscription', ids: [target.id]));
    groups.removeWhere((r) => r.kind == target.kind && r.id == target.id);
  }

  @override
  Future<void> setEnabled(
    LibrarySource source,
    List<MansouManagedSourceKey> keys,
    bool enabled,
    MansouImportCancellation cancellation,
  ) async {}
  @override
  Future<void> setFavorite(
    LibrarySource source,
    MansouManagedSourceKey key,
    bool favorite,
    MansouImportCancellation cancellation,
  ) async {}
}
