import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:fbooks/application/kavita/kavita_client.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_token_repository.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:http/http.dart' as http;

class HttpKavitaClient implements KavitaClient {
  const HttpKavitaClient(this.httpClient, this.tokens);
  final http.Client httpClient;
  final MansouTokenRepository tokens;

  Uri endpoint(
    LibrarySource source,
    String path, [
    Map<String, String>? query,
  ]) {
    if (source.kind != LibrarySourceKind.kavita || source.endpoint == null) {
      throw const FormatException('Invalid Kavita source');
    }
    return normalizeKavitaEndpoint(source.endpoint.toString()).replace(
      path:
          '${normalizeKavitaEndpoint(source.endpoint.toString()).path}api/$path',
      queryParameters: query,
    );
  }

  // 请求和响应体共享截止时间；重定向不携带认证，异常不附加带地址的底层消息。
  Future<({Uint8List bytes, Map<String, String> headers})> _request(
    LibrarySource source,
    Uri uri,
    MansouImportCancellation cancellation, {
    Map<String, Object?>? body,
    int maxBytes = 8 * 1024 * 1024,
  }) async {
    cancellation.check();
    final token = await tokens.load(source.id);
    cancellation.check();
    if (token == null ||
        token.trim().isEmpty ||
        token.contains('\r') ||
        token.contains('\n')) {
      throw const KavitaRequestException(401);
    }
    final abort = Completer<void>();
    final timer = Timer(const Duration(seconds: 30), () => abort.complete());
    try {
      final request = http.AbortableRequest(
        body == null ? 'GET' : 'POST',
        uri,
        abortTrigger: Future.any([cancellation.whenCancelled, abort.future]),
      )..followRedirects = false;
      request.headers['x-api-key'] = token;
      if (body != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(body);
      }
      final response = await httpClient.send(request);
      if (response.statusCode != 200) {
        // 释放响应订阅，不消费不可信错误正文，也不将其写入日志。
        await response.stream.listen(null).cancel();
        throw KavitaRequestException(response.statusCode);
      }
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response.stream) {
        cancellation.check();
        if (bytes.length + chunk.length > maxBytes) {
          throw const FormatException('Kavita response too large');
        }
        bytes.add(chunk);
      }
      cancellation.check();
      return (bytes: bytes.takeBytes(), headers: response.headers);
    } on http.RequestAbortedException {
      cancellation.check();
      throw TimeoutException('Kavita request timed out');
    } on http.ClientException {
      throw const KavitaConnectionException();
    } finally {
      timer.cancel();
    }
  }

  Future<dynamic> _json(
    LibrarySource source,
    String path,
    MansouImportCancellation cancellation, {
    Map<String, String>? query,
  }) async {
    final response = await _request(
      source,
      endpoint(source, path, query),
      cancellation,
    );
    return _decode(response.bytes);
  }

  dynamic _decode(Uint8List bytes) {
    try {
      return jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw const FormatException('Invalid Kavita response');
    }
  }

  String _id(Object? value) {
    final id = int.tryParse(value.toString());
    if (id == null || id <= 0) throw const FormatException('Invalid Kavita ID');
    return '$id';
  }

  @override
  Future<List<KavitaLibrary>> libraries(
    LibrarySource source,
    MansouImportCancellation cancellation,
  ) async {
    final rows = await _json(source, 'Library/libraries', cancellation) as List;
    return [
      for (final row in rows)
        KavitaLibrary(id: _id(row['id']), name: row['name'] as String),
    ];
  }

  Future<KavitaPage> _series(
    LibrarySource source,
    MansouImportCancellation cancellation, {
    required int page,
    String? libraryId,
    String? keyword,
  }) async {
    if (page < 1) throw ArgumentError.value(page, 'page');
    final response = await _request(
      source,
      endpoint(source, 'Series/all-v2', {
        'PageNumber': '$page',
        'PageSize': '30',
      }),
      cancellation,
      body: {
        'statements': [
          if (libraryId != null)
            {'field': 19, 'comparison': 0, 'value': _id(libraryId)},
          if (keyword != null && keyword.trim().isNotEmpty)
            // 0.9.1.4 的名称子串比较为 Matches，Contains 仅用于列表。
            {'field': 1, 'comparison': 7, 'value': keyword.trim()},
        ],
        'combination': 0,
        'sortOptions': {'sortField': 1, 'isAscending': true},
      },
    );
    final rows = _decode(response.bytes) as List;
    int? next;
    final pagination = response.headers['pagination'];
    if (pagination != null) {
      final values = jsonDecode(pagination) as Map<String, dynamic>;
      if (values['currentPage'] != page ||
          values['itemsPerPage'] != 30 ||
          values['totalPages'] is! int ||
          (values['totalPages'] as int) < 0) {
        throw const FormatException('Invalid Kavita pagination');
      }
      next = page < (values['totalPages'] as int) ? page + 1 : null;
    } else {
      next = rows.length == 30 ? page + 1 : null;
    }
    final books = <CatalogBook>[];
    for (final row in rows) {
      final book = _book(source, row as Map<String, dynamic>);
      if (book == null) continue;
      if (libraryId != null && book.sourceKey != _id(libraryId)) {
        throw const FormatException('Kavita returned another library');
      }
      books.add(book);
    }
    return KavitaPage(books, next: next);
  }

  CatalogBook? _book(
    LibrarySource source,
    Map<String, dynamic> row, {
    Map<String, dynamic>? metadata,
    List<CatalogChapter> chapters = const [],
  }) {
    final format = switch (row['format']) {
      1 => PublicationFormat.comicArchive,
      3 => PublicationFormat.epub,
      4 => PublicationFormat.pdf,
      _ => null,
    };
    if (format == null) return null;
    return CatalogBook(
      source: source,
      key: _id(row['id']),
      sourceKey: _id(row['libraryId']),
      title: row['name'] as String,
      format: format,
      cover: endpoint(source, 'Image/series-cover', {
        'seriesId': _id(row['id']),
      }),
      description: metadata?['summary'] as String?,
      authors: [
        for (final person in metadata?['writers'] as List? ?? [])
          person['name'] as String,
      ],
      tags: [
        for (final tag in metadata?['tags'] as List? ?? [])
          tag['title'] as String,
      ],
      chapters: chapters,
    );
  }

  @override
  Future<KavitaPage> browse(
    LibrarySource source,
    String libraryId,
    MansouImportCancellation cancellation, {
    int page = 1,
  }) => _series(source, cancellation, page: page, libraryId: libraryId);

  @override
  Future<KavitaPage> search(
    LibrarySource source,
    String keyword,
    MansouImportCancellation cancellation, {
    int page = 1,
  }) => _series(source, cancellation, page: page, keyword: keyword);

  @override
  Future<CatalogBook> details(
    CatalogBook book,
    MansouImportCancellation cancellation,
  ) async {
    final id = _id(book.key);
    final row = await _json(
      book.source,
      'Series/$id',
      cancellation,
    ) as Map<String, dynamic>;
    if (_id(row['id']) != id || _id(row['libraryId']) != book.sourceKey) {
      throw const FormatException('Kavita series identity changed');
    }
    final metadata = await _json(
      book.source,
      'Series/metadata',
      cancellation,
      query: {'seriesId': id},
    ) as Map<String, dynamic>;
    if (_id(metadata['seriesId']) != id) {
      throw const FormatException('Kavita metadata identity changed');
    }
    final volumes = await _json(
      book.source,
      'Series/volumes',
      cancellation,
      query: {'seriesId': id},
    ) as List;
    final chapters = <CatalogChapter>[];
    final identities = <String>{};
    for (final volume in volumes) {
      if (_id(volume['seriesId']) != id) {
        throw const FormatException('Kavita volume identity changed');
      }
      for (final chapter in volume['chapters'] as List? ?? []) {
        if (_id(chapter['volumeId']) != _id(volume['id'])) {
          throw const FormatException('Kavita chapter identity changed');
        }
        final key = _id(chapter['id']);
        if (!identities.add(key)) {
          throw const FormatException('Duplicate Kavita chapter');
        }
        // 目标版本使用 ±100000 表示散篇／特别篇容器，不向用户展示内部卷号。
        final volumeName = '${volume['name'] ?? volume['minNumber'] ?? ''}';
        final chapterTitle =
            [chapter['titleName'], chapter['title'], chapter['range']]
                .whereType<String>()
                .where((value) => value.trim().isNotEmpty && value != '-100000')
                .firstOrNull ??
            book.title;
        chapters.add(
          CatalogChapter(
            key: key,
            title: [
              if (volumeName.isNotEmpty &&
                  !['-100000', '100000'].contains(volumeName))
                volumeName,
              chapterTitle,
            ].join(' · '),
          ),
        );
      }
    }
    final result = _book(
      book.source,
      row,
      metadata: metadata,
      chapters: chapters,
    );
    if (result == null) {
      throw const FormatException('Unsupported Kavita format');
    }
    return result;
  }

  @override
  Future<Uint8List> cover(
    LibrarySource source,
    Uri location,
    MansouImportCancellation cancellation,
  ) async {
    final id = _id(location.queryParameters['seriesId']);
    if (location != endpoint(source, 'Image/series-cover', {'seriesId': id})) {
      throw const FormatException('Invalid Kavita cover');
    }
    return (await _request(
      source,
      location,
      cancellation,
      maxBytes: 16 * 1024 * 1024,
    )).bytes;
  }
}
