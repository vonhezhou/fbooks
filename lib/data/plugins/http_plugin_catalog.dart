import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_token_repository.dart';
import 'package:fbooks/application/plugins/plugin_source_manager.dart';
import 'package:fbooks/application/plugins/source_plugin.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/application/sources/source_catalog_registry.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/application/opds/opds_catalog.dart';
import 'package:http/http.dart' as http;

class PluginRequestException implements Exception {
  const PluginRequestException(this.status);
  final int status;
  @override
  String toString() => 'Plugin request failed (HTTP $status)';
}

class HttpPluginCatalog extends SourceCatalogAdapter {
  HttpPluginCatalog(this.client, this.tokens, this.sourceRepository);
  final http.Client client;
  final MansouTokenRepository tokens;
  final Future<List<LibrarySource>> Function() sourceRepository;
  @override
  Set<SourceCatalogCapability> get capabilities => const {
    SourceCatalogCapability.search,
    SourceCatalogCapability.details,
  };

  Future<SourcePlugin> configured(LibrarySource source) async {
    final current = (await sourceRepository())
        .where((s) => s.id == source.id)
        .firstOrNull;
    if (source.kind != LibrarySourceKind.plugin ||
        current?.kind != source.kind ||
        current?.endpoint != source.endpoint ||
        current?.pluginManifest != source.pluginManifest) {
      throw StateError('Plugin connection changed or removed');
    }
    final plugin = SourcePlugin.parse(source.pluginManifest!);
    if (plugin.endpoint(source.endpoint.toString()) != source.endpoint) {
      throw const FormatException('Invalid plugin endpoint');
    }
    return plugin;
  }

  Future<http.StreamedResponse> _send(
    LibrarySource source,
    Uri uri,
    MansouImportCancellation cancellation,
    Future<void> abort,
  ) async {
    cancellation.check();
    final plugin = await configured(source);
    plugin.checkUri(uri);
    final request = http.AbortableRequest('GET', uri, abortTrigger: abort)
      ..followRedirects = false;
    if (plugin.bearer && uri.origin == source.endpoint!.origin) {
      final token = await tokens.load(pluginCredentialKey(source));
      if (token == null ||
          token.isEmpty ||
          token.contains(RegExp(r'[\x00-\x20\x7f]'))) {
        throw const PluginRequestException(401);
      }
      request.headers['Authorization'] = 'Bearer $token';
    }
    cancellation.check();
    final response = await client.send(request);
    if (cancellation.isCancelled) {
      await response.stream.listen((_) {}).cancel();
      cancellation.check();
    }
    if (response.statusCode != 200) {
      await response.stream.listen((_) {}).cancel();
      throw PluginRequestException(response.statusCode);
    }
    return response;
  }

  Future<Object?> _json(
    LibrarySource source,
    Uri uri,
    MansouImportCancellation cancellation,
  ) async {
    final abort = Completer<void>();
    void stop() {
      if (!abort.isCompleted) abort.complete();
    }

    final timer = Timer(const Duration(seconds: 30), stop);
    unawaited(cancellation.whenCancelled.then((_) => stop()));
    try {
      final response = await _send(source, uri, cancellation, abort.future);
      const max = 2 * 1024 * 1024;
      if ((response.contentLength ?? 0) > max) {
        await response.stream.listen((_) {}).cancel();
        throw const FormatException('Plugin response exceeds budget');
      }
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response.stream) {
        cancellation.check();
        if (bytes.length + chunk.length > max) {
          throw const FormatException('Plugin response exceeds budget');
        }
        bytes.add(chunk);
      }
      cancellation.check();
      return jsonDecode(utf8.decode(bytes.takeBytes()));
    } catch (_) {
      cancellation.check();
      rethrow;
    } finally {
      timer.cancel();
      stop();
    }
  }

  @override
  Stream<CatalogSearchGroup> search(
    CatalogSearchRequest request,
    MansouImportCancellation cancellation,
  ) async* {
    try {
      final plugin = await configured(request.source);
      final spec = request.keyword.isEmpty ? plugin.browse : plugin.search;
      final page = request.next == null ? 1 : int.parse(request.next!);
      if (page < 1 || page > 100000 || request.keyword.length > 1024) {
        throw const FormatException();
      }
      final raw = await _json(
        request.source,
        spec.uri(
          request.source.endpoint!,
          keyword: request.keyword,
          page: page,
        ),
        cancellation,
      );
      final entries = pluginPointer(raw, spec.items);
      if (entries is! List || entries.length > 500) {
        throw const FormatException();
      }
      final next = spec.next == null ? null : pluginPointer(raw, spec.next!);
      if (next != null && (next is! int || next <= page || next > 100000)) {
        throw const FormatException();
      }
      final books = entries
          .map((entry) => _book(request.source, plugin, entry))
          .where(
            (b) =>
                (!request.comics || b.isComic) &&
                (!request.novels || !b.isComic),
          )
          .toList();
      if (books.map((b) => b.key).toSet().length != books.length) {
        throw const FormatException();
      }
      cancellation.check();
      yield CatalogSearchGroup(
        id: request.source.id,
        source: request.source,
        label: request.source.name,
        books: books,
        next: next?.toString(),
      );
    } on MansouImportCancelled {
      rethrow;
    } on PluginRequestException {
      rethrow;
    } catch (_) {
      cancellation.check();
      throw const FormatException('Plugin catalog unavailable');
    }
  }

  CatalogBook _book(LibrarySource source, SourcePlugin plugin, Object? entry) {
    Object? field(String name) => plugin.fields[name] == null
        ? null
        : pluginPointer(entry, plugin.fields[name]!);
    String text(String name, int max) {
      final raw = field(name);
      final value = name == 'id' && raw is int ? raw.toString() : raw;
      if (value is! String ||
          value.trim().isEmpty ||
          value.length > max ||
          value.contains(RegExp(r'[\x00-\x1f]'))) {
        throw const FormatException();
      }
      return value;
    }

    final key = text('id', 256), title = text('title', 512);
    final format = PublicationFormatDetector.fromFileName(
      'book.${text('format', 12).toLowerCase()}',
    );
    if (![
      PublicationFormat.epub,
      PublicationFormat.pdf,
      PublicationFormat.comicArchive,
      PublicationFormat.text,
    ].contains(format)) {
      throw const FormatException();
    }
    final download = source.endpoint!.resolve(text('download', 2048));
    plugin.checkUri(download);
    final authors = field('authors');
    if (authors != null &&
        authors is! String &&
        (authors is! List ||
            authors.length > 50 ||
            authors.any((v) => v is! String || v.length > 256))) {
      throw const FormatException();
    }
    final description = field('description');
    if (description != null &&
        (description is! String || description.length > 65536)) {
      throw const FormatException();
    }
    return CatalogBook(
      source: source,
      key: key,
      title: title,
      format: format!,
      authors: authors is String
          ? [authors]
          : (authors as List?)?.cast<String>() ?? [],
      description: description as String?,
      acquisitions: [OpdsAcquisition(href: download)],
    );
  }

  @override
  Future<CatalogBook> details(
    CatalogBook book,
    MansouImportCancellation cancellation,
  ) async {
    final plugin = await configured(book.source);
    if (plugin.details == null) return book;
    try {
      final spec = plugin.details!;
      final raw = await _json(
        book.source,
        spec.uri(book.source.endpoint!, id: book.key),
        cancellation,
      );
      final result = _book(book.source, plugin, pluginPointer(raw, spec.items));
      if (result.key != book.key || result.format != book.format) {
        throw const FormatException();
      }
      return result;
    } on MansouImportCancelled {
      rethrow;
    } on PluginRequestException {
      rethrow;
    } catch (_) {
      cancellation.check();
      throw const FormatException('Plugin details unavailable');
    }
  }

  /// 下载URL仅在内存中解析；书库持久身份使用连接与作品ID。
  Stream<Uint8List> downloadFile(
    CatalogBook book,
    MansouImportCancellation cancellation, {
    void Function(double)? onProgress,
  }) async* {
    final abort = Completer<void>();
    void stop() {
      if (!abort.isCompleted) abort.complete();
    }

    final timer = Timer(const Duration(minutes: 5), stop);
    unawaited(cancellation.whenCancelled.then((_) => stop()));
    try {
      final latest = await details(book, cancellation);
      final response = await _send(
        book.source,
        latest.acquisitions.single.href,
        cancellation,
        abort.future,
      );
      const limit = 512 * 1024 * 1024;
      if ((response.contentLength ?? 0) > limit) {
        await response.stream.listen((_) {}).cancel();
        throw const FormatException('Plugin file exceeds budget');
      }
      var received = 0;
      await for (final chunk in response.stream) {
        cancellation.check();
        received += chunk.length;
        if (received > limit) {
          throw const FormatException('Plugin file exceeds budget');
        }
        if (response.contentLength case final total? when total > 0) {
          onProgress?.call((received / total).clamp(0, .99));
        }
        yield Uint8List.fromList(chunk);
      }
      if (received == 0 ||
          (response.contentLength != null &&
              received != response.contentLength)) {
        throw const FormatException('Incomplete plugin file');
      }
      cancellation.check();
    } finally {
      timer.cancel();
      stop();
    }
  }
}
