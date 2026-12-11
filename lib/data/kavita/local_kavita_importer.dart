import 'package:fbooks/application/library/publication_versions.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/data/persistence/drift_library_source_repository.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/kavita/kavita_client.dart';
import 'package:fbooks/application/library/publication_cover_store.dart';
import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/catalog_library.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/data/kavita/kavita_original_files.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:fbooks/domain/publication/publication_version.dart';
import 'package:logging/logging.dart';
import 'package:uuid/uuid.dart';

final _logger = Logger('kavita.import');

class LocalKavitaImporter implements KavitaImporter {
  LocalKavitaImporter({
    required this.client,
    required this.database,
    required this.publications,
    required this.assets,
    required this.versions,
    required this.versionFiles,
    this.inspector,
    this.covers,
  });
  final KavitaClient client;
  final LocalDatabase database;
  final PublicationRepository publications;
  final ManagedAssetStore assets;
  final PublicationVersionRepository versions;
  final PublicationVersionFiles versionFiles;
  final PublicationFormatInspector? inspector;
  final PublicationCoverStore? covers;
  final _active = <Uri>{};

  Future<bool> available(Publication publication) async {
    for (final asset in publication.assets.where(
      (a) => a.kind.isReadableLocalFile && a.location.scheme == 'file',
    )) {
      if (await File.fromUri(asset.location).exists()) return true;
    }
    return false;
  }

  Future<String?> _digest(Publication publication) async {
    final head = await versions.head(publication.id);
    if (head != null) {
      return (await versions.list(publication.id))
          .singleWhere((v) => v.id == head.versionId)
          .sha256;
    }
    return publication.assets
        .where(
          (a) =>
              a.kind == PublicationAssetKind.importedSource &&
              a.location.scheme == 'fbooks-kavita-original' &&
              a.location.host == 'sha256',
        )
        .firstOrNull
        ?.location
        .pathSegments
        .last;
  }

  @override
  Future<Publication> acquire(
    CatalogBook book,
    MansouImportCancellation cancellation, {
    void Function(double)? onProgress,
  }) async {
    cancellation.check();
    if (!_active.add(book.identity)) {
      throw StateError('Kavita original transfer already active');
    }
    final staged = <Uri>[];
    Directory? temporary;
    Uri? recoveredVersion;
    PublicationVersionFileLease? lease;
    final transfer = MansouImportCancellation();
    cancellation.whenCancelled.then((_) => transfer.isCancelled = true);
    try {
      final existing = await publications.findByAssetLocation(book.identity);
      cancellation.check();
      if (existing != null && await available(existing)) return existing;
      final details = await client.details(book, cancellation);
      final original = details.originalFile;
      if (original == null ||
          original.byteLength <= 0 ||
          original.transportBytes <= 0 ||
          original.transportBytes > 4 * 1024 * 1024 * 1024) {
        throw const FormatException(
          'Kavita original unavailable or transfer budget exceeded',
        );
      }
      final publication = await database.transaction(() async {
        final configured = (await DriftLibrarySourceRepository(
          database,
        ).listSources()).where((s) => s.id == details.source.id).firstOrNull;
        if (configured?.kind != details.source.kind ||
            configured?.endpoint != details.source.endpoint) {
          throw StateError('Kavita source changed during preparation');
        }
        if (existing != null) {
          final current = await publications.findById(existing.id);
          if (current == null ||
              _assetStamp(current) != _assetStamp(existing)) {
            throw StateError('Kavita publication changed during preparation');
          }
        }
        return CatalogLibrary(publications).add(details);
      });
      final expectedAssets = _assetStamp(publication);
      final expectedHead = await versions.head(publication.id);
      final expectedDigest = await _digest(publication);
      if (existing != null &&
          existing.assets.any((a) => a.kind.isReadableLocalFile) &&
          expectedDigest == null) {
        throw const KavitaOriginalChanged();
      }
      temporary = await Directory.systemTemp.createTemp('fbooks-kavita-');
      final response = await client.download(details, transfer);
      final transport = File('${temporary.path}/transport');
      final sink = transport.openWrite();
      var received = 0;
      final limit = original.packaged
          ? original.transportBytes + 16 * 1024 * 1024
          : original.byteLength;
      try {
        await for (final bytes in response.bytes) {
          cancellation.check();
          received += bytes.length;
          if (received > limit) {
            throw const FormatException(
              'Kavita download exceeds expected size',
            );
          }
          sink.add(bytes);
          onProgress?.call(
            response.contentLength == null
                ? 0
                : (received / response.contentLength!).clamp(0, 1),
          );
        }
      } finally {
        await sink.close();
      }
      if ((response.contentLength != null &&
              received != response.contentLength) ||
          (!original.packaged && received != original.byteLength)) {
        throw const FormatException('Incomplete Kavita download');
      }
      cancellation.check();
      final file = original.packaged
          ? await extractKavitaOriginal(
              transport,
              original,
              temporary,
              cancellation,
            )
          : transport;
      cancellation.check();
      final digest = (await sha256.bind(file.openRead()).first).toString();
      if (expectedDigest != null && expectedDigest != digest) {
        throw const KavitaOriginalChanged();
      }
      await validateKavitaOriginal(details, file, cancellation);
      cancellation.check();
      final assetId = const Uuid().v4();
      final Uri location;
      if (expectedHead != null) {
        final version = (await versions.list(publication.id))
            .singleWhere((v) => v.id == expectedHead.versionId);
        final target = version.location;
        if (target == null) throw const KavitaOriginalChanged();
        lease = await versionFiles.acquireFor(target);
        if (await File.fromUri(target).exists()) {
          throw StateError('Version original was already repaired');
        }
        recoveredVersion = target;
        final proof = await versionFiles.prepare(
          target: target,
          input: LocalPublicationCandidate(
            fileName: original.fileName,
            location: file.uri,
          ),
          format: details.format,
          checkCancelled: cancellation.check,
        );
        if (proof.sha256 != expectedDigest ||
            proof.byteLength != original.byteLength) {
          throw const KavitaOriginalChanged();
        }
        location = target;
      } else {
        location = await assets.save(
          assetId: assetId,
          fileName: original.fileName,
          bytes: file.openRead().map((chunk) {
            cancellation.check();
            return Uint8List.fromList(chunk);
          }),
        );
        staged.add(location);
      }
      PublicationAsset? cover;
      if (covers != null &&
          !publication.assets.any(
            (a) => a.kind == PublicationAssetKind.coverImage,
          )) {
        // 封面失败不阻止已验证原件发布；优先保留可离线使用的内嵌封面。
        try {
          final payload = (await inspector?.inspect(
            format: details.format,
            location: location,
          ))?.cover;
          if (payload != null) {
            cover = await covers!.save(
              publication: publication,
              payload: payload,
            );
            staged.add(cover.location);
          }
        } catch (_) {
          cancellation.check();
        }
      }
      await database.transaction(() async {
        cancellation.check();
        final current = await publications.findById(publication.id);
        final head = await versions.head(publication.id);
        if (current == null ||
            current.source.endpoint != details.source.endpoint ||
            current.format != details.format ||
            _assetStamp(current) != expectedAssets ||
            head?.versionId != expectedHead?.versionId ||
            head?.generation != expectedHead?.generation) {
          throw StateError('Kavita publication changed during transfer');
        }
        final metadata = current.withoutMetadataOverrides();
        await publications.save(
          Publication(
            id: current.id,
            source: current.source,
            title: metadata.title,
            authors: metadata.authors,
            format: current.format,
            description: metadata.description,
            coverUri: current.coverUri,
            series: metadata.series,
            seriesNumber: metadata.seriesNumber,
            publishedAt: metadata.publishedAt,
            tags: metadata.tags,
            publisher: metadata.publisher,
            language: metadata.language,
            identifier: metadata.identifier,
            userMetadata: current.userMetadata,
            addedAt: current.addedAt,
            lastReadAt: current.lastReadAt,
            assets: [
              ...current.assets.where((a) => !a.kind.isReadableLocalFile),
              ?cover,
              if (expectedDigest == null)
                PublicationAsset(
                  id: '${current.id}:original-sha256',
                  publicationId: current.id,
                  kind: PublicationAssetKind.importedSource,
                  location: Uri(
                    scheme: 'fbooks-kavita-original',
                    host: 'sha256',
                    path: '/$digest',
                  ),
                ),
              PublicationAsset(
                id: assetId,
                publicationId: current.id,
                kind: PublicationAssetKind.managedFile,
                location: location,
                mediaType: details.acquisitions.single.mediaType,
              ),
            ],
          ),
        );
        cancellation.check();
      });
      staged.clear();
      recoveredVersion = null;
      onProgress?.call(1);
      return (await publications.findById(publication.id))!;
    } finally {
      transfer.isCancelled = true;
      _active.remove(book.identity);
      for (final location in staged) {
        try {
          await assets.delete(location);
        } catch (error) {
          _logger.warning(
            'Staged original cleanup failed: ${error.runtimeType}',
          );
        }
      }
      if (recoveredVersion != null) {
        try {
          await versionFiles.remove(recoveredVersion);
        } catch (error) {
          _logger.warning(
            'Recovered original cleanup failed: ${error.runtimeType}',
          );
        }
      }
      await lease?.release();
      if (temporary != null) {
        try {
          await temporary.delete(recursive: true);
        } catch (error) {
          _logger.warning(
            'Temporary original cleanup failed: ${error.runtimeType}',
          );
        }
      }
    }
  }

  String _assetStamp(Publication publication) {
    final entries = [...publication.assets]
      ..sort((a, b) => a.id.compareTo(b.id));
    return jsonEncode([
      for (final a in entries)
        [a.id, a.kind.name, a.location.toString(), a.mediaType],
    ]);
  }
}
