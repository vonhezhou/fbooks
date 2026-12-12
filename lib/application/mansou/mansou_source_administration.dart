import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/domain/library/library_source.dart';

enum MansouManagedSourceKind { comic, novel }

enum MansouSourceHealth {
  unknown,
  available,
  unstable,
  suspectedBroken,
  restricted,
}

typedef MansouManagedSourceKey = ({MansouManagedSourceKind kind, String id});

class MansouManagedSource {
  const MansouManagedSource({
    required this.key,
    required this.name,
    required this.enabled,
    required this.favorite,
    this.version,
    this.subscription,
    this.searchSupported,
    this.downloadSupported,
    this.health = MansouSourceHealth.unknown,
    this.quality,
    this.qualityScore,
    this.canRemove = false,
    this.availableVersion,
  });
  final MansouManagedSourceKey key;
  final String name;
  final bool enabled;
  final bool favorite;
  final String? version;
  final String? subscription;
  final bool? searchSupported;
  final bool? downloadSupported;
  final MansouSourceHealth health;
  final String? quality;
  final int? qualityScore;
  final bool canRemove;
  final String? availableVersion;
}

abstract interface class MansouSourceAdministrationClient {
  Future<List<MansouManagedSource>> list(
    LibrarySource source,
    MansouImportCancellation cancellation,
  );
  Future<void> setEnabled(
    LibrarySource source,
    List<MansouManagedSourceKey> keys,
    bool enabled,
    MansouImportCancellation cancellation,
  );
  Future<void> setFavorite(
    LibrarySource source,
    MansouManagedSourceKey key,
    bool favorite,
    MansouImportCancellation cancellation,
  );
}

class MansouSourceChangeResult {
  MansouSourceChangeResult({
    required Set<MansouManagedSourceKey> succeeded,
    required Map<MansouManagedSourceKey, Object> failed,
  }) : succeeded = Set.unmodifiable(succeeded),
       failed = Map.unmodifiable(failed);
  final Set<MansouManagedSourceKey> succeeded;
  final Map<MansouManagedSourceKey, Object> failed;
}

/// 请求使用明确目标；部分失败重试只提交失败的身份，不重新切换布尔状态。
class MansouSourceAdministration {
  const MansouSourceAdministration(this.client);
  final MansouSourceAdministrationClient client;

  Future<MansouSourceChangeResult> setEnabled(
    LibrarySource source,
    Iterable<MansouManagedSourceKey> keys,
    bool enabled,
    MansouImportCancellation cancellation,
  ) async {
    final targets = keys.toSet();
    final succeeded = <MansouManagedSourceKey>{};
    final failed = <MansouManagedSourceKey, Object>{};
    final novels = targets
        .where((key) => key.kind == MansouManagedSourceKind.novel)
        .toList();
    final groups = [
      for (final key in targets.where(
        (key) => key.kind == MansouManagedSourceKind.comic,
      ))
        [key],
      // 服务端批量上限为 2000，同一组在服务端事务提交。
      for (var i = 0; i < novels.length; i += 2000)
        novels.sublist(i, (i + 2000).clamp(0, novels.length)),
    ];
    for (final group in groups) {
      cancellation.check();
      try {
        await client.setEnabled(source, group, enabled, cancellation);
        cancellation.check();
        succeeded.addAll(group);
      } on MansouImportCancelled {
        rethrow;
      } catch (error) {
        for (final key in group) {
          failed[key] = error;
        }
      }
    }
    return MansouSourceChangeResult(succeeded: succeeded, failed: failed);
  }
}
