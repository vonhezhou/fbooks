import 'dart:io';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/data/kavita/kavita_original_files.dart';
import 'package:fbooks/data/plugins/http_plugin_catalog.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:uuid/uuid.dart';

class LocalPluginImporter {
  LocalPluginImporter(
    this.catalog,
    this.database,
    this.publications,
    this.assets,
  );
  final HttpPluginCatalog catalog;
  final LocalDatabase database;
  final PublicationRepository publications;
  final ManagedAssetStore assets;
  final _active = <Uri>{};

  Future<Publication> acquire(
    CatalogBook book,
    MansouImportCancellation cancellation, {
    void Function(double)? onProgress,
  }) async {
    cancellation.check();
    if (!_active.add(book.identity)) {
      throw StateError('Plugin download already active');
    }
    Uri? staged;
    try {
      await catalog.configured(book.source);
      final existing = await publications.findByAssetLocation(book.identity);
      if (existing != null) {
        for (final asset in existing.assets.where(
          (a) => a.kind.isReadableLocalFile && a.location.scheme == 'file',
        )) {
          if (await File.fromUri(asset.location).exists()) return existing;
        }
        // 已有原件或版本历史的修复不能静默接受远端变化。
        if (existing.assets.any((a) => a.kind.isReadableLocalFile)) {
          throw StateError('Original repair requires version verification');
        }
      }
      final assetId = const Uuid().v4();
      const extensions = {
        PublicationFormat.epub: 'epub',
        PublicationFormat.pdf: 'pdf',
        PublicationFormat.comicArchive: 'cbz',
        PublicationFormat.text: 'txt',
      };
      final extension = extensions[book.format];
      if (extension == null) {
        throw const FormatException('Unsupported plugin file');
      }
      staged = await assets.save(
        assetId: assetId,
        fileName: 'original.$extension',
        bytes: catalog.downloadFile(book, cancellation, onProgress: onProgress),
      );
      cancellation.check();
      if (book.format != PublicationFormat.text) {
        await validateKavitaOriginal(book, File.fromUri(staged), cancellation);
      }
      final digest = (await sha256.bind(File.fromUri(staged).openRead()).first)
          .toString();
      cancellation.check();
      final id =
          existing?.id ??
          const Uuid().v5(Namespace.url.value, book.identity.toString());
      final result = await database.transaction(() async {
        cancellation.check();
        await catalog.configured(book.source);
        final current = await publications.findByAssetLocation(book.identity);
        if (_stamp(current) != _stamp(existing)) {
          throw StateError('Publication changed during plugin transfer');
        }
        final publication =
            current ??
            Publication(
              id: id,
              source: book.source,
              title: book.title,
              authors: book.authors,
              format: book.format,
              description: book.description,
              assets: [
                PublicationAsset(
                  id: '$id:identity',
                  publicationId: id,
                  kind: PublicationAssetKind.importedSource,
                  location: book.identity,
                ),
              ],
            );
        final saved = publication.withAssets([
          ...publication.assets,
          PublicationAsset(
            id: assetId,
            publicationId: id,
            kind: PublicationAssetKind.managedFile,
            location: staged!,
          ),
          PublicationAsset(
            id: '$id:digest',
            publicationId: id,
            kind: PublicationAssetKind.importedSource,
            location: Uri(
              scheme: 'fbooks-plugin-original',
              host: 'sha256',
              path: '/$digest',
            ),
          ),
        ]);
        await publications.save(saved);
        cancellation.check();
        return saved;
      });
      staged = null;
      onProgress?.call(1);
      return result;
    } finally {
      _active.remove(book.identity);
      if (staged != null) await assets.delete(staged);
    }
  }

  String? _stamp(Publication? p) => p == null
      ? null
      : jsonEncode([
          p.id,
          p.source.endpoint.toString(),
          p.source.pluginManifest,
          for (final asset in p.assets)
            [asset.id, asset.kind.name, asset.location.toString()],
        ]);
}
