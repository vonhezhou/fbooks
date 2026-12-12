import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_source_administration.dart';
import 'package:fbooks/domain/library/library_source.dart';

class MansouInstallableSource {
  const MansouInstallableSource({
    required this.reference,
    required this.key,
    required this.name,
    required this.version,
    required this.subscription,
    required this.variant,
  });
  final String reference;
  final String key;
  final String name;
  final String version;
  final String subscription;
  final String variant;
}

class MansouSubscription {
  const MansouSubscription({
    required this.kind,
    required this.id,
    required this.name,
    required this.enabled,
    required this.count,
    this.url,
    this.cdnBaseUrl = '',
    this.error,
  });
  final MansouManagedSourceKind kind;
  final String id;
  final String name;
  final bool enabled;
  final int count;
  final Uri? url;
  final String cdnBaseUrl;
  final String? error;
  bool get editable =>
      url != null && !(kind == MansouManagedSourceKind.novel && id == 'local');
}

enum MansouRuleRejection { browser, missingDownload, unsupportedDownload }

class MansouRejectedRule {
  const MansouRejectedRule(this.name, this.reason);
  final String name;
  final MansouRuleRejection reason;
}

class MansouNovelImportResult {
  const MansouNovelImportResult(this.imported, this.rejected);
  final int imported;
  final List<MansouRejectedRule> rejected;
}

abstract interface class MansouSourceMaintenanceClient {
  Future<List<MansouInstallableSource>> available(
    LibrarySource source,
    MansouImportCancellation cancellation,
  );
  Future<void> install(
    LibrarySource source,
    MansouInstallableSource target,
    MansouImportCancellation cancellation,
  );
  Future<void> remove(
    LibrarySource source,
    List<MansouManagedSourceKey> keys,
    MansouImportCancellation cancellation,
  );
  Future<MansouNovelImportResult> importNovels(
    LibrarySource source,
    String json,
    MansouImportCancellation cancellation,
  );
  Future<List<MansouSubscription>> subscriptions(
    LibrarySource source,
    MansouImportCancellation cancellation,
  );
  Future<void> saveSubscription(
    LibrarySource source, {
    required MansouManagedSourceKind kind,
    String? id,
    required String name,
    required String url,
    required String cdnBaseUrl,
    required bool enabled,
    required MansouImportCancellation cancellation,
  });
  Future<void> refreshSubscription(
    LibrarySource source,
    MansouSubscription target,
    MansouImportCancellation cancellation,
  );
  Future<void> removeSubscription(
    LibrarySource source,
    MansouSubscription target,
    MansouImportCancellation cancellation,
  );
}

/// 删除以明确身份分组，部分失败只留下原失败目标，不重放已成功组。
class MansouSourceMaintenance {
  const MansouSourceMaintenance(this.client);
  final MansouSourceMaintenanceClient client;
  Future<MansouSourceChangeResult> remove(
    LibrarySource source,
    Iterable<MansouManagedSourceKey> keys,
    MansouImportCancellation cancellation,
  ) async {
    final targets = keys.toSet();
    final novels = targets
        .where((key) => key.kind == MansouManagedSourceKind.novel)
        .toList();
    final groups = [
      for (final key in targets.where(
        (key) => key.kind == MansouManagedSourceKind.comic,
      ))
        [key],
      for (var i = 0; i < novels.length; i += 2000)
        novels.sublist(i, (i + 2000).clamp(0, novels.length)),
    ];
    final succeeded = <MansouManagedSourceKey>{};
    final failed = <MansouManagedSourceKey, Object>{};
    for (final group in groups) {
      cancellation.check();
      try {
        await client.remove(source, group, cancellation);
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
