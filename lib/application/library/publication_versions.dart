import 'dart:convert';

import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/reader/annotation_resolver.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:fbooks/domain/publication/publication_version.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:uuid/uuid.dart';
import 'package:logging/logging.dart';

abstract interface class PublicationVersionFileLease {
  Future<void> release();
}

abstract interface class PublicationVersionFiles {
  Future<Uri> target(String id, String fileName);
  Future<PublicationVersionFileLease> acquire(String id);
  Future<PublicationVersionFileLease> acquireFor(Uri location);
  Future<({String sha256, int byteLength})> prepare({
    required Uri target,
    required LocalPublicationCandidate input,
    required PublicationFormat format,
    void Function()? checkCancelled,
  });
  Future<bool> verify(PublicationVersion version);
  Future<bool> owns(Uri location);
  Future<void> remove(Uri location);
}

/// 同一书的操作串行；跨窗口竞争仍由持久指针代次在事务中拒绝。
class PublicationVersions {
  PublicationVersions({
    required this.repository,
    required this.publications,
    required this.files,
    required this.sessions,
    this.readStructure,
    this.discardDuplicateManagedFile,
    this.uuid = const Uuid(),
  });

  final PublicationVersionRepository repository;
  final PublicationRepository publications;
  final PublicationVersionFiles files;
  final PublicationVersionSessions sessions;
  final Future<String> Function(Publication publication, Uri original)?
  readStructure;
  final Future<void> Function(Uri location)? discardDuplicateManagedFile;
  final Uuid uuid;
  bool _busy = false;

  Future<T> _exclusive<T>(Future<T> Function() action) async {
    if (_busy) throw const PublicationVersionConflict();
    _busy = true;
    try {
      return await action();
    } finally {
      _busy = false;
    }
  }

  Future<PublicationVersionHead> ensureCurrent(String publicationId) =>
      _exclusive(() async {
        final current = await repository.head(publicationId);
        if (current != null) return current;
        final publication = await publications.findById(publicationId);
        if (publication == null ||
            !supportsPublicationVersions(publication.format)) {
          throw StateError('Publication does not support versions');
        }
        final asset = publication.assets
            .where((a) => a.kind.isReadableLocalFile)
            .firstOrNull;
        if (asset == null || asset.location.scheme != 'file') {
          throw StateError('A local readable original is required');
        }
        await sessions.suspend(publicationId);
        final origin = publication.assets
            .where(
              (a) =>
                  a.kind == PublicationAssetKind.importedSource ||
                  a.kind == PublicationAssetKind.remoteAcquisition,
            )
            .firstOrNull;
        await _add(
          publication,
          LocalPublicationCandidate(
            fileName: asset.location.pathSegments.last,
            location: asset.location,
            sourceLocation: origin?.location,
          ),
          null,
          duplicateManagedLocation: asset.kind.isManagedByFbooks
              ? asset.location
              : null,
          displayName: publication.title,
        );
        return (await repository.head(publicationId))!;
      });

  Future<void> add({
    required String publicationId,
    required LocalPublicationCandidate input,
    void Function()? checkCancelled,
  }) =>
      _exclusive(() async {
        checkCancelled?.call();
        final publication = await publications.findById(publicationId);
        if (publication == null ||
            !supportsPublicationVersions(publication.format)) {
          throw StateError('Publication does not support versions');
        }
        final current = await repository.head(publicationId);
        if (current == null) {
          throw StateError(
            'Enroll the current original before adding a version',
          );
        }
        final isBundle =
            input.fileName.toLowerCase().endsWith('.fbooksdoc') &&
            (publication.format == PublicationFormat.markdown ||
                publication.format == PublicationFormat.html);
        if (PublicationFormatDetector.fromFileName(input.fileName) !=
                publication.format &&
            !isBundle) {
          throw const FormatException('Replacement must have the same format');
        }
        if (input.sourceLocation?.userInfo.isNotEmpty == true) {
          throw const FormatException('Store credentials separately');
        }
        await sessions.suspend(publicationId);
        checkCancelled?.call();
        await _add(
          publication,
          input,
          current.generation,
          checkCancelled: checkCancelled,
        );
      }).whenComplete(() async {
        await input.access?.release();
      });

  Future<void> _add(
    Publication publication,
    LocalPublicationCandidate input,
    int? generation, {
    void Function()? checkCancelled,
    Uri? duplicateManagedLocation,
    String? displayName,
  }) async {
    final id = uuid.v4();
    final fileName = input.resourceRoot == null
        ? input.fileName
        : 'document.fbooksdoc';
    final target = await files.target(id, fileName);
    final lease = await files.acquire(id);
    try {
      await repository.recordOperation(
        PublicationVersionOperation(
          id: id,
          publicationId: publication.id,
          kind: 'publish',
          state: 'prepared',
          payloadJson: jsonEncode({
            'versionId': id,
            'location': target.toString(),
            if (duplicateManagedLocation != null)
              'duplicateManagedLocation': duplicateManagedLocation.toString(),
          }),
          createdAt: DateTime.now(),
        ),
      );
      try {
        final prepared = await files.prepare(
          target: target,
          input: input,
          format: publication.format,
          checkCancelled: checkCancelled,
        );
        checkCancelled?.call();
        final structure =
            await readStructure?.call(publication, target) ?? '{}';
        final structureSource = (jsonDecode(structure) as Map)['sourceSha256'];
        if (structureSource != null && structureSource != prepared.sha256) {
          throw const FormatException(
            'Version structure does not match the original',
          );
        }
        checkCancelled?.call();
        final duplicate = (await repository.list(publication.id))
            .where((v) => v.sha256 == prepared.sha256)
            .firstOrNull;
        if (duplicate != null) {
          if (generation == null) throw const PublicationVersionConflict();
          if (duplicate.location == null || !await files.verify(duplicate)) {
            final previous = duplicate.location;
            final canClean = previous != null && await files.owns(previous);
            final restoreId = uuid.v4();
            await repository.recordOperation(
              PublicationVersionOperation(
                id: restoreId,
                publicationId: publication.id,
                kind: 'restore',
                state: 'prepared',
                payloadJson: jsonEncode({
                  'versionId': duplicate.id,
                  'location': target.toString(),
                  if (previous != null) 'previousLocation': previous.toString(),
                  if (canClean) 'unavailableLocation': previous.toString(),
                }),
                createdAt: DateTime.now(),
              ),
            );
            await repository.publish(
              PublicationVersion(
                id: duplicate.id,
                publicationId: publication.id,
                format: publication.format,
                sha256: prepared.sha256,
                location: target,
                fileName: duplicate.fileName,
                byteLength: prepared.byteLength,
                createdAt: duplicate.createdAt,
                structureJson: structure,
              ),
              expectedGeneration: generation,
              operationId: restoreId,
            );
            await repository.finishOperation(id, 'committed');
            if (canClean) {
              try {
                await _discardDuplicate(duplicate.location!, versionFile: true);
                await repository.finishOperation(restoreId, 'committed');
              } catch (error) {
                Logger('library.versions').warning(
                  'Unavailable original cleanup remains pending: ${error.runtimeType}',
                );
              }
            }
            return;
          }
          await repository.select(
            publication.id,
            duplicate.id,
            expectedGeneration: generation,
          );
          await files.remove(target);
          await repository.finishOperation(id, 'aborted');
          return;
        }
        await repository.publish(
          PublicationVersion(
            id: id,
            publicationId: publication.id,
            format: publication.format,
            sha256: prepared.sha256,
            location: target,
            fileName: displayName ?? input.fileName,
            byteLength: prepared.byteLength,
            structureJson: structure,
            sourceLocation: _safeSource(input.sourceLocation ?? input.location),
            createdAt: DateTime.now(),
          ),
          expectedGeneration: generation,
          operationId: id,
        );
        if (duplicateManagedLocation != null) {
          try {
            await _discardDuplicate(duplicateManagedLocation);
            await repository.finishOperation(id, 'committed');
          } catch (error) {
            Logger('library.versions').warning(
              'Duplicate managed file cleanup remains pending: ${error.runtimeType}',
            );
          }
        }
      } catch (_) {
        // 事务可能已经提交；先核引用，绝不能把已发布原件当残片删除。
        final referenced = (await repository.list(publication.id))
            .any((v) => v.location == target);
        if (!referenced) {
          await files.remove(target);
          await repository.finishOperation(id, 'aborted');
        }
        rethrow;
      }
    } finally {
      await lease.release();
    }
  }

  Future<void> select(
    String publicationId,
    String versionId,
    int expectedGeneration,
  ) => _exclusive(() async {
    final version = (await repository.list(publicationId))
        .singleWhere((v) => v.id == versionId);
    if (!await files.verify(version)) {
      throw StateError('Original is missing or changed');
    }
    await sessions.suspend(publicationId);
    await repository.select(
      publicationId,
      versionId,
      expectedGeneration: expectedGeneration,
    );
  });

  /// 只能由明确确认过空间和撤销后果的清理入口调用。
  Future<void> clearOriginal(
    String publicationId,
    String versionId,
    int expectedGeneration,
  ) => _exclusive(() async {
    if (sessions.hasReaders(publicationId)) {
      throw StateError('Close readers before clearing an original');
    }
    final version = (await repository.list(publicationId))
        .singleWhere((v) => v.id == versionId);
    final location = version.location;
    if (location == null) return;
    final owned = await files.owns(location);
    final lease = owned
        ? await files.acquireFor(location)
        : await files.acquire(versionId);
    try {
      final id = uuid.v4();
      await repository.recordOperation(
        PublicationVersionOperation(
          id: id,
          publicationId: publicationId,
          kind: 'clear',
          state: 'prepared',
          payloadJson: jsonEncode({
            'versionId': versionId,
            'location': location.toString(),
          }),
          createdAt: DateTime.now(),
        ),
      );
      await repository.forgetOriginal(
        publicationId,
        versionId,
        expectedGeneration: expectedGeneration,
        operationId: id,
      );
      if (owned) await files.remove(location);
      await repository.finishOperation(id, 'completed');
    } finally {
      await lease.release();
    }
  });

  Future<void> recover() => _exclusive(() async {
    for (final operation in await repository.unfinishedOperations()) {
      final payload = jsonDecode(operation.payloadJson) as Map;
      final location = Uri.parse(payload['location'] as String);
      final owned = await files.owns(location);
      PublicationVersionFileLease lease;
      try {
        lease = owned
            ? await files.acquireFor(location)
            : await files.acquire(payload['versionId'] as String);
      } on Exception {
        continue;
      }
      try {
        final referenced = (await repository.list(operation.publicationId))
            .any((v) => v.location == location);
        final duplicate = payload['duplicateManagedLocation'];
        if (referenced && duplicate is String) {
          await _discardDuplicate(Uri.parse(duplicate));
        }
        final unavailable = payload['unavailableLocation'];
        if (referenced && unavailable is String) {
          await _discardDuplicate(Uri.parse(unavailable), versionFile: true);
        }
        if (!referenced && owned) await files.remove(location);
        await repository.finishOperation(
          operation.id,
          operation.kind == 'clear'
              ? (referenced ? 'aborted' : 'completed')
              : (referenced ? 'committed' : 'aborted'),
        );
      } finally {
        await lease.release();
      }
    }
  });

  Future<void> _discardDuplicate(
    Uri location, {
    bool versionFile = false,
  }) async {
    for (final publication in await publications.listPublications()) {
      if (publication.assets.any(
            (a) =>
                a.location == location &&
                (a.kind.isReadableLocalFile || a.kind.isManagedByFbooks),
          ) ||
          (await repository.list(publication.id))
              .any((v) => v.location == location)) {
        throw StateError('The managed file is still referenced');
      }
    }
    if (versionFile) {
      if (!await files.owns(location)) return;
      final lease = await files.acquireFor(location);
      try {
        await files.remove(location);
      } finally {
        await lease.release();
      }
    } else {
      final discard = discardDuplicateManagedFile;
      if (discard == null) {
        throw StateError('Managed file cleanup is unavailable');
      }
      await discard(location);
    }
  }

  Uri _safeSource(Uri source) {
    if (source.userInfo.isNotEmpty) {
      throw const FormatException('Credential-bearing source');
    }
    return source.scheme == 'http' || source.scheme == 'https'
        ? source.replace(query: '', fragment: '')
        : source;
  }
}

/// 停止播放、保存位置并封住旧展示。保存失败抛出，指针保持不变。
class PublicationVersionSessions {
  PublicationVersionSessions({this.beforeSuspend});
  final Future<void> Function(String publicationId)? beforeSuspend;
  final _readers = <String, Map<Object, Future<void> Function()>>{};
  void Function() register(
    String publicationId,
    Future<void> Function() suspend,
  ) {
    final key = Object();
    (_readers[publicationId] ??= {})[key] = suspend;
    return () {
      _readers[publicationId]?.remove(key);
      if (_readers[publicationId]?.isEmpty == true) {
        _readers.remove(publicationId);
      }
    };
  }

  bool hasReaders(String publicationId) =>
      _readers[publicationId]?.isNotEmpty == true;
  Future<void> suspend(String publicationId) async {
    await beforeSuspend?.call(publicationId);
    for (final suspend in [...?_readers[publicationId]?.values]) {
      await suspend();
    }
  }
}

class AnnotationVersionMigration {
  const AnnotationVersionMigration(this.repository);
  final PublicationVersionRepository repository;

  Future<AnnotationMigrationPreview> preview({
    required ReadingAnnotation original,
    required ReadingLocator target,
    required AnnotationResolver resolver,
  }) async {
    final head = await repository.head(original.publicationId);
    if (head == null) throw StateError('The target version is not enrolled');
    final stamp = await repository.annotationStamp(
      original.publicationId,
      original.id,
    );
    final proof = await resolver.capture(
      publicationId: original.publicationId,
      locator: target,
    );
    if (proof == null) throw StateError('Target range cannot be verified');
    final bindings = await repository.bindings(original.publicationId);
    final superseded = bindings
        .where((b) => b.revokedAt == null)
        .map((b) => b.previousId)
        .toSet();
    final previous = bindings
        .where(
          (b) =>
              b.revokedAt == null &&
              !superseded.contains(b.id) &&
              b.annotationId == original.id &&
              b.versionId == head.versionId,
        )
        .firstOrNull;
    return AnnotationMigrationPreview(
      generation: head.generation,
      binding: AnnotationVersionBinding(
        id: const Uuid().v4(),
        annotationId: original.id,
        publicationId: original.publicationId,
        versionId: head.versionId,
        locator: target,
        quote: proof.quote,
        anchorProof: proof.anchorProof,
        originalJson: stamp,
        previousId: previous?.id,
        createdAt: DateTime.now(),
      ),
    );
  }

  Future<void> confirm(
    AnnotationMigrationPreview preview,
    ReadingAnnotation original,
    AnnotationResolver resolver,
  ) async {
    final resolution = await resolver.resolve(
      preview.binding.project(original),
    );
    if (!resolution.isValid) throw StateError('Migration target changed');
    await repository.confirm(preview);
  }
}
