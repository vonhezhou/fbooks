import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/local_publication_repairer.dart';
import 'package:fbooks/application/library/publication_url_importer.dart';
import 'package:fbooks/application/library/system_file_open.dart';
import 'package:fbooks/application/opds/opds_credentials.dart';
import 'package:fbooks/data/opds/http_remote_asset_fetcher.dart';
import 'package:fbooks/data/import/http_web_article_clipper.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:path/path.dart' as path;

final _logger = Logger('library.url_import');

class HttpPublicationUrlImporter implements PublicationUrlImporter {
  HttpPublicationUrlImporter({
    required this.opener,
    required this.repository,
    required this.repairer,
    required this.documentImporter,
    http.Client Function()? createClient,
    Future<Directory> Function()? temporary,
  }) : _createClient = createClient ?? http.Client.new,
       _temporary = temporary ?? (() async => Directory.systemTemp);

  final OpenSystemPublications opener;
  final PublicationRepository repository;
  final LocalPublicationRepairer repairer;
  final LocalPublicationImporter documentImporter;
  final http.Client Function() _createClient;
  final Future<Directory> Function() _temporary;

  @override
  Future<LocalPublicationImportResult> import(
    Uri uri, {
    UrlImportCancellation? cancellation,
    void Function(UrlImportProgress)? onProgress,
  }) async {
    final parsed = parsePublicationUrl(uri.toString());
    final source = parsed.replace(userInfo: '');
    final credentials = parsed.userInfo.split(':');
    final username = Uri.decodeComponent(credentials.first);
    final sourceKey = parsed.userInfo.isEmpty
        ? source
        : Uri(
            scheme: 'fbooks-url-account',
            host: 'sha256',
            path: '/${sha256.convert(utf8.encode('$source\n$username'))}',
          );
    final token = cancellation ?? UrlImportCancellation();
    _checkCancelled(token);
    // 帐号通过摘要区分，避免同一 URL 在不同帐号下混用已有文件。
    final existing = await _existing(sourceKey);
    if (existing != null && await _available(existing)) {
      _checkCancelled(token);
      onProgress?.call(const UrlImportProgress(importing: true));
      _checkCancelled(token);
      final cached = await _ensureIdentity(existing);
      await _rememberSource(cached, source, sourceKey);
      return LocalPublicationImportResult(
        imported: [],
        duplicates: [_candidate(source)],
        unsupported: [],
      );
    }
    _checkCancelled(token);
    final client = _createClient();
    Directory? staging;
    var committing = false;
    try {
      final response =
          await HttpRemoteAssetFetcher(
            client,
            abortTrigger: token.whenCancelled,
          ).fetch(
            source,
            credentials: parsed.userInfo.isEmpty
                ? null
                : OpdsCredentials(
                    username: username,
                    password: Uri.decodeComponent(
                      credentials.skip(1).join(':'),
                    ),
                  ),
          );
      _checkCancelled(token);
      final mimeFormat = PublicationFormatDetector.fromMediaType(
        response.mediaType,
      );
      final format = mimeFormat == PublicationFormat.html
          ? mimeFormat
          : PublicationFormatDetector.fromFileName(response.fileName) ??
                mimeFormat;
      if (format == PublicationFormat.markdown) {
        throw const WebDocumentImportRequired();
      }
      if (format == null) {
        throw const FormatException(
          'A supported book-file download is required',
        );
      }
      staging = await (await _temporary()).createTemp('fbooks-url-import-');
      final LocalPublicationCandidate candidate;
      if (format == PublicationFormat.html) {
        candidate =
            await HttpWebArticleClipper(
              client: client,
              cancellation: token,
              authenticationOrigin: source,
              credentials: parsed.userInfo.isEmpty
                  ? null
                  : OpdsCredentials(
                      username: username,
                      password: Uri.decodeComponent(
                        credentials.skip(1).join(':'),
                      ),
                    ),
              onProgress: onProgress,
            ).clip(
              response: response,
              source: source,
              sourceKey: sourceKey,
              directory: staging,
            );
        onProgress?.call(const UrlImportProgress(importing: true));
      } else {
        final name = _safeName(
          response.fileName,
          format,
          response.mediaType,
          source,
        );
        final file = File(path.join(staging.path, name));
        var received = 0;
        await response.bytes
            .map<List<int>>((chunk) {
              _checkCancelled(token);
              received += chunk.length;
              onProgress?.call(
                UrlImportProgress(
                  receivedBytes: received,
                  totalBytes: response.contentLength,
                ),
              );
              return chunk;
            })
            .pipe(file.openWrite());
        candidate = LocalPublicationCandidate(
          fileName: name,
          location: file.uri,
          sourceLocation: sourceKey,
        );
        _checkCancelled(token);
        onProgress?.call(
          UrlImportProgress(
            receivedBytes: received,
            totalBytes: response.contentLength,
            importing: true,
          ),
        );
      }
      _checkCancelled(token);
      committing = true;
      final LocalPublicationImportResult summary;
      Publication? book;
      if (existing != null &&
          existing.source.kind == LibrarySourceKind.local &&
          existing.format == format) {
        book = await repairer.repair(
          publicationId: existing.id,
          replacement: candidate,
        );
        summary = LocalPublicationImportResult(
          imported: [],
          duplicates: [_candidate(source)],
          unsupported: [],
        );
      } else if (format == PublicationFormat.html) {
        summary = await documentImporter.importCandidates([candidate]);
        book = summary.imported.firstOrNull;
      } else {
        final result = await opener.open(
          SystemFileOpenRequest(
            id: staging.path,
            locations: [candidate.location],
            persistent: true,
            sourceLocations: {candidate.location: sourceKey},
          ),
        );
        if (result == null) {
          throw const FormatException('No book was imported');
        }
        summary = result.summary;
        book = result.publication;
        if (book != null &&
            !await _available(book) &&
            book.source.kind == LibrarySourceKind.local) {
          book = await repairer.repair(
            publicationId: book.id,
            replacement: candidate,
          );
        }
      }
      if (book != null) {
        await _rememberSource(book, source, sourceKey);
      }
      return LocalPublicationImportResult(
        imported: summary.imported,
        duplicates: [for (final _ in summary.duplicates) _candidate(source)],
        unsupported: summary.unsupported,
      );
    } catch (error) {
      if (token.isCancelled && !committing) {
        throw const UrlImportCancelled();
      }
      rethrow;
    } finally {
      client.close();
      if (staging != null) {
        try {
          await staging.delete(recursive: true);
        } catch (error) {
          _logger.warning(
            'URL import temporary cleanup failed: ${error.runtimeType}.',
          );
        }
      }
    }
  }

  Future<Publication?> _existing(Uri source) async {
    final first = await repository.findByAssetLocation(source);
    if (first == null || await _available(first)) {
      return first;
    }
    for (final book in await repository.listPublications()) {
      if (book.id != first.id &&
          book.assets.any((asset) => asset.location == source) &&
          await _available(book)) {
        return book;
      }
    }
    return first;
  }

  Future<bool> _available(Publication book) async {
    for (final asset in book.assets.where(
      (asset) =>
          asset.kind.isReadableLocalFile && asset.location.scheme == 'file',
    )) {
      if (await File.fromUri(asset.location).exists()) {
        return true;
      }
    }
    return false;
  }

  Future<Publication> _ensureIdentity(Publication book) async {
    if (book.format == PublicationFormat.html ||
        book.format == PublicationFormat.markdown ||
        book.source.kind != LibrarySourceKind.local ||
        book.assets.any((asset) => asset.location.scheme == 'fbooks-shared')) {
      return book;
    }
    for (final asset in book.assets.where(
      (asset) =>
          asset.kind.isReadableLocalFile && asset.location.scheme == 'file',
    )) {
      if (await File.fromUri(asset.location).exists()) {
        final result = await opener.open(
          SystemFileOpenRequest(
            id: 'url-cache-${book.id}',
            locations: [asset.location],
            persistent: true,
          ),
        );
        return result?.publication ?? book;
      }
    }
    return book;
  }

  Future<void> _rememberSource(
    Publication book,
    Uri source,
    Uri sourceKey,
  ) async {
    final missing = {source, sourceKey}
        .where((uri) => !book.assets.any((asset) => asset.location == uri))
        .toList();
    if (missing.isEmpty) return;
    final sourceMetadata = book.withoutMetadataOverrides();
    await repository.save(
      Publication(
        userMetadata: book.userMetadata,
        publisher: sourceMetadata.publisher,
        language: sourceMetadata.language,
        identifier: sourceMetadata.identifier,
        series: sourceMetadata.series,
        seriesNumber: sourceMetadata.seriesNumber,
        id: book.id,
        source: book.source,
        title: sourceMetadata.title,
        authors: sourceMetadata.authors,
        format: book.format,
        description: sourceMetadata.description,
        coverUri: book.coverUri,
        publishedAt: sourceMetadata.publishedAt,
        tags: sourceMetadata.tags,
        addedAt: book.addedAt,
        lastReadAt: book.lastReadAt,
        assets: [
          ...book.assets,
          for (final uri in missing)
            PublicationAsset(
              id: 'url-source-${book.id}-${sha256.convert(utf8.encode(uri.toString()))}',
              publicationId: book.id,
              kind: uri == source
                  ? PublicationAssetKind.remoteAcquisition
                  : PublicationAssetKind.importedSource,
              location: uri,
              mediaType: PublicationFormatDetector.mediaTypeFor(book.format),
            ),
        ],
      ),
    );
  }

  LocalPublicationCandidate _candidate(Uri source) => LocalPublicationCandidate(
    fileName: path.basename(source.path),
    location: source,
  );

  void _checkCancelled(UrlImportCancellation token) {
    if (token.isCancelled) {
      throw const UrlImportCancelled();
    }
  }

  String _safeName(
    String input,
    PublicationFormat format,
    String? mediaType,
    Uri source,
  ) {
    var name = input
        .replaceAll('\\', '/')
        .split('/')
        .last
        .replaceAll(RegExp(r'[\x00-\x1f<>:"|?*]'), '_')
        .replaceFirst(RegExp(r'[. ]+$'), '');
    if (name.isEmpty) {
      name = 'download';
    }
    if (RegExp(
      r'^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(?:\.|$)',
      caseSensitive: false,
    ).hasMatch(name)) {
      name = 'download-$name';
    }
    if (PublicationFormatDetector.fromFileName(name) != format) {
      name =
          '$name.${PublicationFormatDetector.extensionFor(format, mediaType: mediaType, fileName: source.path)}';
    }
    return name;
  }
}
