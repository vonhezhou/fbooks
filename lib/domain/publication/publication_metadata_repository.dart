import 'package:fbooks/domain/publication/publication_metadata.dart';

abstract interface class PublicationMetadataRepository {
  // 只修改用户字段，不覆盖并发更新的书源、资产或阅读状态。
  Future<void> save({
    required String publicationId,
    required PublicationMetadataOverrides expected,
    required PublicationMetadataOverrides updated,
  });
}
