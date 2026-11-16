import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/publication_url_importer.dart';
import 'package:fbooks/application/opds/opds_acquisition_importer.dart';
import 'package:fbooks/application/opds/opds_credentials.dart';
import 'package:fbooks/data/opds/http_remote_asset_fetcher.dart';
import 'package:fbooks/data/import/web_article.dart';
import 'package:fbooks/data/reader/local_svg_image.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as image;

class HttpWebArticleClipper {
  HttpWebArticleClipper({
    required this.client,
    required this.cancellation,
    required this.authenticationOrigin,
    this.credentials,
    this.onProgress,
  });

  final http.Client client;
  final UrlImportCancellation cancellation;
  final Uri authenticationOrigin;
  final OpdsCredentials? credentials;
  final void Function(UrlImportProgress)? onProgress;

  static const _pageLimit = 8 * 1024 * 1024;
  static const _imageLimit = 16 * 1024 * 1024;
  static const _totalLimit = 64 * 1024 * 1024;
  var _received = 0;
  final _images = <Uri, Uint8List>{};
  final _imageSources = <Uri, Uri>{};

  Future<LocalPublicationCandidate> clip({
    required RemoteAssetResponse response,
    required Uri source,
    required Uri sourceKey,
    required Directory directory,
  }) async {
    final bytes = await _read(response.bytes, _pageLimit);
    final article = await _extract(
      bytes,
      response.effectiveUri ?? source,
      response.charset,
    );
    _checkCancelled();
    if (article.images.length > 100) {
      throw const FormatException(
        'An article can contain up to 100 distinct images',
      );
    }
    var index = 0;
    for (final entry in article.images.entries) {
      _checkCancelled();
      var imageBytes = await _loadImage(entry.key);
      final String extension;
      if (looksLikeSvg(imageBytes) ||
          entry.key.path.endsWith('.svg') ||
          entry.key.scheme == 'data' &&
              entry.key.data?.mimeType == 'image/svg+xml') {
        final svgBytes = imageBytes;
        final references = await _svgReferences(svgBytes);
        final resources = <String, Uint8List>{};
        for (final reference in references) {
          if (entry.key.scheme == 'data') {
            throw const FormatException(
              'Inline SVG must embed its raster images',
            );
          }
          final base = _imageSources[entry.key] ?? entry.key;
          final bytes = await _loadImage(base.resolve(reference));
          await _imageExtension(bytes);
          resources[reference] = bytes;
        }
        imageBytes = await _prepareSvg(svgBytes, resources);
        extension = 'svg';
      } else {
        extension = await _imageExtension(imageBytes);
      }
      _checkCancelled();
      final name = 'image-${index++}.$extension';
      await File('${directory.path}/$name').writeAsBytes(imageBytes);
      for (final element in entry.value) {
        element.attributes['src'] = name;
      }
    }
    final file = await File('${directory.path}/article.html')
        .writeAsString(article.document.outerHtml);
    _checkCancelled();
    return LocalPublicationCandidate(
      fileName: 'article.html',
      location: file.uri,
      sourceLocation: sourceKey,
      resourceRoot: directory.uri,
    );
  }

  Future<Uint8List> _loadImage(Uri uri) async {
    if (_images[uri] case final existing?) return existing;
    if (_images.length >= 100) {
      throw const FormatException(
        'An article can contain up to 100 distinct images',
      );
    }
    final Uint8List bytes;
    if (uri.scheme == 'data') {
      final data = uri.data;
      if (data == null || !data.mimeType.startsWith('image/')) {
        throw const FormatException('Invalid inline article image');
      }
      bytes = await _read(Stream.value(data.contentAsBytes()), _imageLimit);
    } else {
      bytes = await _downloadImage(uri);
    }
    _images[uri] = bytes;
    return bytes;
  }

  Future<Uint8List> _downloadImage(Uri initial) async {
    final response =
        await HttpRemoteAssetFetcher(
          client,
          abortTrigger: cancellation.whenCancelled,
        ).fetch(
          initial,
          credentials: initial.origin == authenticationOrigin.origin
              ? credentials
              : null,
        );
    _imageSources[initial] = response.effectiveUri ?? initial;
    return _read(response.bytes, _imageLimit);
  }

  Future<Uint8List> _read(Stream<List<int>> stream, int limit) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in stream) {
      _checkCancelled();
      _received += chunk.length;
      if (builder.length + chunk.length > limit || _received > _totalLimit) {
        throw const FormatException(
          'Web clipping limit exceeded (page 8 MiB, image 16 MiB, total 64 MiB)',
        );
      }
      builder.add(chunk);
      onProgress?.call(UrlImportProgress(receivedBytes: _received));
    }
    _checkCancelled();
    return builder.takeBytes();
  }

  void _checkCancelled() {
    if (cancellation.isCancelled) throw const UrlImportCancelled();
  }
}

Future<WebArticle> _extract(Uint8List bytes, Uri source, String? charset) =>
    Isolate.run(() => extractWebArticle(bytes, source, charset: charset));

Future<String> _imageExtension(Uint8List bytes) => Isolate.run(() {
  final decoder = image.findDecoderForData(bytes);
  final extension = decoder?.format.name;
  if (!const {'png', 'jpeg', 'gif', 'webp', 'bmp'}.contains(extension)) {
    throw const FormatException(
      'Article images must be PNG, JPEG, GIF, WebP or BMP',
    );
  }
  final info = decoder!.startDecode(bytes);
  if (info == null ||
      info.width <= 0 ||
      info.height <= 0 ||
      info.width * info.height > 40000000 ||
      decoder.decodeFrame(0) == null) {
    throw const FormatException('Invalid or oversized article image');
  }
  return extension!;
});

Future<List<String>> _svgReferences(Uint8List bytes) =>
    Isolate.run(() => LocalSvgImage(bytes).rasterReferences.toSet().toList());

Future<Uint8List> _prepareSvg(
  Uint8List bytes,
  Map<String, Uint8List> resources,
) => Isolate.run(
  () =>
      LocalSvgImage(bytes)
          .prepare(resolveRaster: (reference) => resources[reference])
          .bytes,
);
