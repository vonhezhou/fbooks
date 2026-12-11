import 'package:crypto/crypto.dart';
import 'package:fbooks/application/kavita/kavita_credentials.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/opds/opds_catalog.dart';
import 'package:fbooks/data/kavita/kavita_page_stream.dart';
import 'package:fbooks/application/kavita/kavita_progress_sync.dart';
import 'package:path/path.dart' as path;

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

class HttpKavitaClient implements KavitaClient, KavitaProgressClient {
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
    Uri Function(String token)? authenticatedUri,
    String? expectedCredential,
  }) async {
    cancellation.check();
    final token = resolveKavitaToken(source, await tokens.load(source.id));
    cancellation.check();
    if (token == null ||
        token.trim().isEmpty ||
        token.contains('\r') ||
        token.contains('\n')) {
      throw const KavitaRequestException(401);
    }
    if (expectedCredential != null &&
        sha256.convert(utf8.encode(token)).toString() != expectedCredential) {
      throw const KavitaSyncChanged();
    }
    final abort = Completer<void>();
    final timer = Timer(const Duration(seconds: 30), () => abort.complete());
    try {
      final request = http.AbortableRequest(
        body == null ? 'GET' : 'POST',
        authenticatedUri?.call(token) ?? uri,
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
      cancellation.check();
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
    final keys = book.key.split(':');
    if (keys.length != 1 && keys.length != 3) {
      throw const FormatException('Invalid Kavita book identity');
    }
    final id = _id(keys.first);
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
            row['name'] as String;
        final originals = chapter['files'] as List? ?? [];
        final fileIds = <String>{};
        final transportBytes = originals.fold<int>(0, (n, f) {
          final size = f['bytes'];
          if (size is! int || size <= 0) {
            throw const FormatException('Invalid Kavita file size');
          }
          return n + size;
        });
        final files = <CatalogBook>[];
        for (final file in originals) {
          final fileId = _id(file['id']);
          if (!fileIds.add(fileId)) {
            throw const FormatException('Duplicate Kavita file');
          }
          final fileName = path.posix.basename(
            (file['filePath'] as String).replaceAll('\\', '/'),
          );
          final format = PublicationFormatDetector.fromFileName(fileName);
          if (!const {
            PublicationFormat.epub,
            PublicationFormat.pdf,
            PublicationFormat.comicArchive,
          }.contains(format)) {
            continue;
          }
          if (file['format'] !=
              switch (format!) {
                PublicationFormat.epub => 3,
                PublicationFormat.pdf => 4,
                _ => 1,
              }) {
            continue;
          }
          final eligible =
              originals.length == 1 &&
              format == PublicationFormat.comicArchive &&
              file['pages'] is int &&
              (file['pages'] as int) > 0 &&
              file['pages'] == chapter['pages'];
          final selected =
              keys.length == 3 && keys[1] == key && keys[2] == fileId;
          CatalogPageStream? stream;
          if (selected && eligible) {
            try {
              stream = await _pageStream(
                book.source,
                id,
                _id(volume['id']),
                key,
                _id(row['libraryId']),
                chapter['pages'],
                cancellation,
              );
            } on KavitaRequestException catch (error) {
              // OPDS 未开放时仍允许原件下载，不伪称该账号具备页流能力。
              if (error.statusCode != 403 && error.statusCode != 404) rethrow;
            }
          }
          files.add(
            CatalogBook(
              source: book.source,
              key: '$id:$key:$fileId',
              sourceKey: _id(row['libraryId']),
              title: chapterTitle == row['name'] && originals.length == 1
                  ? row['name'] as String
                  : originals.length == 1
                  ? chapterTitle
                  : path.basenameWithoutExtension(fileName),
              series: row['name'] as String,
              seriesNumber: ['-100000', '100000'].contains(volumeName)
                  ? null
                  : volumeName,
              format: format,
              onlinePages: eligible && (!selected || stream != null),
              pageStream: stream,
              authors: [
                for (final writer in metadata['writers'] as List? ?? [])
                  writer['name'] as String,
              ],
              description: metadata['summary'] as String?,
              cover: endpoint(book.source, 'Image/series-cover', {
                'seriesId': id,
              }),
              acquisitions: [
                OpdsAcquisition(
                  href: endpoint(book.source, 'Download/chapter', {
                    'chapterId': key,
                  }),
                  mediaType: PublicationFormatDetector.mediaTypeFor(format),
                ),
              ],
              originalFile: CatalogOriginalFile(
                fileName: fileName,
                byteLength: file['bytes'] as int,
                transportBytes: transportBytes,
                packaged: originals.length != 1,
                singleFile: originals.length == 1,
                volumeId: int.parse(_id(volume['id'])),
                pageCount:
                    file['pages'] is int && file['pages'] == chapter['pages']
                    ? file['pages'] as int
                    : null,
              ),
            ),
          );
        }
        chapters.add(
          CatalogChapter(
            books: files,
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
    if (keys.length == 3) {
      final matches = chapters
          .expand((c) => c.books)
          .where((b) => b.key == book.key)
          .toList();
      if (matches.length != 1 || matches.single.format != book.format) {
        throw const FormatException('Kavita original unavailable');
      }
      return matches.single;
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

  Future<CatalogPageStream> _pageStream(
    LibrarySource source,
    String series,
    String volume,
    String chapter,
    String library,
    Object? pages,
    MansouImportCancellation cancellation,
  ) async {
    final response = await _request(
      source,
      endpoint(source, 'opds'),
      cancellation,
      authenticatedUri: (token) => endpoint(
        source,
        'opds/${Uri.encodeComponent(token)}/series/$series/volume/$volume/chapter/$chapter',
      ),
    );
    cancellation.check();
    final token = resolveKavitaToken(source, await tokens.load(source.id));
    cancellation.check();
    if (token == null) throw const KavitaRequestException(401);
    return parseKavitaPageStream(
      response.bytes,
      chapter: chapter,
      expectedPages: pages,
      expectedTemplate: endpoint(
        source,
        'opds/${Uri.encodeComponent(token)}/image',
        {
          'libraryId': library,
          'seriesId': series,
          'volumeId': volume,
          'chapterId': chapter,
          'pageNumber': '{pageNumber}',
        },
      ),
    );
  }

  @override
  Future<Uint8List> readPage(
    CatalogBook book,
    int pageIndex,
    MansouImportCancellation cancellation,
  ) async {
    final stream = book.pageStream;
    if (!book.onlinePages ||
        book.format != PublicationFormat.comicArchive ||
        stream == null ||
        book.key.split(':').length != 3) {
      throw const FormatException('Kavita page stream unavailable');
    }
    RangeError.checkValueInInterval(
      pageIndex,
      0,
      stream.pageCount - 1,
      'pageIndex',
    );
    final chapter = _id(book.key.split(':')[1]);
    for (final key in book.key.split(':')) {
      _id(key);
    }
    final uri = endpoint(book.source, 'Reader/image', {
      'chapterId': chapter,
      'page': '$pageIndex',
    });
    // 目标版 OPDS/image 的 saveProgress=false 仍进入保存分支；只走实测无写入的 Reader/image。
    final response = await _request(
      book.source,
      uri,
      cancellation,
      maxBytes: 32 * 1024 * 1024,
      authenticatedUri: (token) => uri.replace(
        queryParameters: {...uri.queryParameters, 'apiKey': token},
      ),
    );
    if (!isKavitaPageImage(response.bytes, response.headers['content-type'])) {
      throw const FormatException('Invalid Kavita page image');
    }
    return response.bytes;
  }

  @override
  Future<KavitaRemoteProgress> readProgress(
    Publication publication,
    KavitaProgressTarget target,
    MansouImportCancellation cancellation,
  ) async {
    final response = await _request(
      publication.source,
      endpoint(publication.source, 'Reader/get-progress', {
        'chapterId': '${target.chapter}',
      }),
      cancellation,
      expectedCredential: target.credentialDigest,
    );
    final row = _decode(response.bytes) as Map<String, dynamic>;
    final page = row['pageNum'];
    final empty =
        page == 0 &&
        row['volumeId'] == 0 &&
        row['seriesId'] == 0 &&
        row['libraryId'] == 0;
    if (page is! int ||
        page < 0 ||
        page > target.pages ||
        row['chapterId'] != target.chapter ||
        (!empty &&
            (row['volumeId'] != target.volume ||
                row['seriesId'] != target.series ||
                row['libraryId'] != target.library)) ||
        row['lastModifiedUtc'] is! String ||
        (row['bookScrollId'] != null && row['bookScrollId'] is! String)) {
      throw const FormatException('Invalid Kavita progress');
    }
    return KavitaRemoteProgress(
      page,
      row['lastModifiedUtc'] as String,
      scrollId: row['bookScrollId'] as String?,
    );
  }

  @override
  Future<void> writeProgress(
    Publication publication,
    KavitaProgressTarget target,
    int page,
    MansouImportCancellation cancellation,
  ) async {
    RangeError.checkValueInInterval(page, 0, target.pages);
    await _request(
      publication.source,
      endpoint(publication.source, 'Reader/progress'),
      cancellation,
      expectedCredential: target.credentialDigest,
      body: {
        'libraryId': target.library,
        'seriesId': target.series,
        'volumeId': target.volume,
        'chapterId': target.chapter,
        'pageNum': page,
        'bookScrollId': null,
      },
    );
  }

  @override
  Future<KavitaDownload> download(
    CatalogBook book,
    MansouImportCancellation cancellation,
  ) async {
    final keys = book.key.split(':');
    if (keys.length != 3) {
      throw const FormatException('A Kavita original is required');
    }
    for (final id in keys) {
      _id(id);
    }
    cancellation.check();
    final token = resolveKavitaToken(
      book.source,
      await tokens.load(book.source.id),
    );
    cancellation.check();
    if (token == null ||
        token.trim().isEmpty ||
        token.contains('\r') ||
        token.contains('\n')) {
      throw const KavitaRequestException(401);
    }
    final abort = Completer<void>();
    final request =
        http.AbortableRequest(
            'GET',
            endpoint(book.source, 'Download/chapter', {'chapterId': keys[1]}),
            abortTrigger: Future.any([
              cancellation.whenCancelled,
              abort.future,
            ]),
          )
          ..followRedirects = false
          ..headers['x-api-key'] = token;
    try {
      final response = await httpClient
          .send(request)
          .timeout(
            const Duration(seconds: 30),
            onTimeout: () {
              if (!abort.isCompleted) abort.complete();
              throw TimeoutException('Kavita download timed out');
            },
          );
      if (response.statusCode != 200) {
        await response.stream.listen(null).cancel();
        throw KavitaRequestException(response.statusCode);
      }
      Stream<Uint8List> bytes() async* {
        try {
          await for (final chunk in response.stream.timeout(
            const Duration(seconds: 30),
          )) {
            cancellation.check();
            yield Uint8List.fromList(chunk);
          }
          cancellation.check();
        } on http.RequestAbortedException {
          cancellation.check();
          throw const KavitaConnectionException();
        } on http.ClientException {
          cancellation.check();
          throw const KavitaConnectionException();
        } finally {
          if (!abort.isCompleted) abort.complete();
        }
      }

      return KavitaDownload(
        bytes: bytes(),
        contentLength: response.contentLength,
      );
    } on http.RequestAbortedException {
      cancellation.check();
      throw const KavitaConnectionException();
    } on http.ClientException {
      cancellation.check();
      throw const KavitaConnectionException();
    }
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
