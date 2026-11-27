import 'package:fbooks/domain/collection/book_collection.dart';
import 'package:fbooks/domain/publication/publication_id.dart';

/// Port for durable collections and their publication memberships.
abstract interface class BookCollectionRepository {
  Future<List<BookCollection>> listCollections();

  Future<BookCollection?> findById(String id);

  Future<void> save(BookCollection collection);

  /// 原子创建书单并加入初始成员；失败不保留书单或部分成员。
  ///
  /// [collection] 的 ID 已存在时拒绝创建，不覆盖已有书单。
  Future<void> createWithPublications(
    BookCollection collection,
    Set<PublicationId> publicationIds,
  );

  Future<void> delete(String id);

  Future<List<PublicationId>> listPublicationIds(String collectionId);

  Future<void> addPublication(String collectionId, PublicationId publicationId);

  /// 整批成员关系原子提交；失败时不保留任何一部分修改。
  Future<void> setPublications(
    String collectionId,
    Set<PublicationId> publicationIds, {
    required bool included,
  });

  Future<void> removePublication(
    String collectionId,
    PublicationId publicationId,
  );

  Stream<List<BookCollection>> watchCollections();

  Stream<List<PublicationId>> watchPublicationIds(String collectionId);
}
