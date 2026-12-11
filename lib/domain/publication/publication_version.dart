import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

class PublicationVersion {
  const PublicationVersion({
    required this.id,
    required this.publicationId,
    required this.format,
    required this.sha256,
    required this.fileName,
    required this.byteLength,
    required this.createdAt,
    this.location,
    this.sourceLocation,
    this.structureJson = '{}',
    this.retained = false,
    this.sequence = 0,
  });

  final String id;
  final String publicationId;
  final PublicationFormat format;
  final String sha256;
  final Uri? location;
  final String fileName;
  final int byteLength;
  final Uri? sourceLocation;
  final String structureJson;
  final bool retained;
  final int sequence;
  final DateTime createdAt;
}

class PublicationVersionHead {
  const PublicationVersionHead(this.versionId, this.generation);
  final String versionId;
  final int generation;
}

class PublicationVersionConflict implements Exception {
  const PublicationVersionConflict();
  @override
  String toString() => 'Publication version changed; reopen the preview';
}

class AnnotationVersionBinding {
  const AnnotationVersionBinding({
    required this.id,
    required this.annotationId,
    required this.publicationId,
    required this.versionId,
    required this.locator,
    required this.quote,
    required this.anchorProof,
    required this.originalJson,
    required this.createdAt,
    this.previousId,
    this.revokedAt,
  });
  final String id;
  final String annotationId;
  final String publicationId;
  final String versionId;
  final ReadingLocator locator;
  final String quote;
  final String anchorProof;
  final String originalJson;
  final String? previousId;
  final DateTime createdAt;
  final DateTime? revokedAt;

  ReadingAnnotation project(ReadingAnnotation original) => ReadingAnnotation(
    id: original.id,
    publicationId: original.publicationId,
    locator: locator,
    quote: quote,
    anchorProof: anchorProof,
    color: original.color,
    note: original.note,
    createdAt: original.createdAt,
    updatedAt: original.updatedAt,
  );
}

class AnnotationMigrationPreview {
  const AnnotationMigrationPreview({
    required this.binding,
    required this.generation,
  });
  final AnnotationVersionBinding binding;
  final int generation;
}

class PublicationVersionOperation {
  const PublicationVersionOperation({
    required this.id,
    required this.publicationId,
    required this.kind,
    required this.state,
    required this.payloadJson,
    required this.createdAt,
  });
  final String id;
  final String publicationId;
  final String kind;
  final String state;
  final String payloadJson;
  final DateTime createdAt;
}

abstract interface class PublicationVersionRepository {
  Future<List<PublicationVersion>> list(String publicationId);
  Future<PublicationVersionHead?> head(String publicationId);
  Future<void> recordOperation(PublicationVersionOperation operation);
  Future<List<PublicationVersionOperation>> unfinishedOperations();
  Future<void> finishOperation(String id, String state);

  /// 新版本、可读资产和当前指针在同一事务发布；null 代次仅允许首次纳管。
  Future<void> publish(
    PublicationVersion version, {
    required int? expectedGeneration,
    required String operationId,
  });
  Future<void> select(
    String publicationId,
    String versionId, {
    required int expectedGeneration,
  });
  Future<void> retain(String publicationId, String versionId, bool retained);
  Future<void> forgetOriginal(
    String publicationId,
    String versionId, {
    required int expectedGeneration,
    required String operationId,
  });
  Future<String> annotationStamp(String publicationId, String annotationId);
  Future<void> confirm(AnnotationMigrationPreview preview);

  /// 同一书的全部绑定与差异依据在一个事务提交，任一冲突全部回滚。
  Future<void> confirmBatch(
    List<AnnotationMigrationPreview> previews,
    PublicationVersionOperation operation, {
    void Function()? checkCancelled,
  });
  Future<void> revoke(String bindingId, {required int expectedGeneration});
  Future<void> revokeBatch(
    List<String> bindingIds, {
    required int expectedGeneration,
  });
  Future<List<AnnotationVersionBinding>> bindings(String publicationId);
}

bool supportsPublicationVersions(PublicationFormat format) => switch (format) {
  PublicationFormat.epub ||
  PublicationFormat.text ||
  PublicationFormat.mobi ||
  PublicationFormat.fb2 ||
  PublicationFormat.markdown ||
  PublicationFormat.html ||
  PublicationFormat.pdf => true,
  _ => false,
};
