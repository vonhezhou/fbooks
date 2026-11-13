import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/managed_asset_store.dart';
import 'package:fbooks/data/reader/local_document_bundle.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:logging/logging.dart';

final _logger = Logger('library.document_bundle');

class LocalDocumentAssetWriter implements LocalPublicationAssetWriter {
  LocalDocumentAssetWriter(
    this.store, {
    Future<Directory> Function()? temporary,
  }) : _temporary = temporary ?? (() async => Directory.systemTemp);
  final ManagedAssetStore store;
  final Future<Directory> Function() _temporary;

  @override
  Future<Uri> save({
    required String assetId,
    required LocalPublicationCandidate candidate,
    required PublicationFormat format,
  }) async {
    if ((format != PublicationFormat.markdown &&
            format != PublicationFormat.html) ||
        candidate.resourceRoot == null) {
      return store.save(
        assetId: assetId,
        fileName: candidate.fileName,
        bytes: File.fromUri(candidate.location)
            .openRead()
            .map(Uint8List.fromList),
      );
    }
    final rootPath = candidate.resourceRoot!.toFilePath();
    final entryPath = candidate.location.toFilePath();
    final temporary = await (await _temporary()).createTemp('fbooks-document-');
    final temporaryPath = temporary.path;
    try {
      final bundle = await Isolate.run(
        () => createLocalDocumentBundle(
          rootPath: rootPath,
          entryPath: entryPath,
          temporaryPath: temporaryPath,
        ),
      );
      return await store.save(
        assetId: assetId,
        fileName: 'document.fbooksdoc',
        bytes: File(bundle).openRead().map(Uint8List.fromList),
      );
    } finally {
      try {
        await temporary.delete(recursive: true);
      } catch (error) {
        _logger.warning(
          'Document temporary cleanup failed: errorType=${error.runtimeType}.',
        );
      }
    }
  }
}
