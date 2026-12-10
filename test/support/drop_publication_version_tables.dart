import 'package:fbooks/data/persistence/local_database.dart';

/// 从当前 schema 构造真实旧库时，必须去除旧版尚不存在的版本表。
Future<void> dropPublicationVersionTables(LocalDatabase database) async {
  for (final name in [
    'stored_annotation_version_bindings',
    'stored_version_progresses',
    'stored_publication_version_heads',
    'stored_publication_versions',
    'stored_publication_version_operations',
  ]) {
    await database.customStatement('DROP TABLE IF EXISTS $name');
  }
}
