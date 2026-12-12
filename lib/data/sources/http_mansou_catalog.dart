import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:fbooks/application/sources/source_catalog_registry.dart';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_token_repository.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:http/http.dart' as http;

class HttpMansouCatalog extends SourceCatalogAdapter {
  @override
  Set<SourceCatalogCapability> get capabilities => const {
    SourceCatalogCapability.search,
    SourceCatalogCapability.sources,
    SourceCatalogCapability.details,
    SourceCatalogCapability.comicPages,
    SourceCatalogCapability.text,
    SourceCatalogCapability.serverDownloads,
  };
  HttpMansouCatalog(this._client, this._tokens);
  final http.Client _client;
  final MansouTokenRepository _tokens;

  Future<http.StreamedResponse> request(
    LibrarySource source,
    String path, {
    Map<String, String>? query,
    Object? body,
    String? method,
    MansouImportCancellation? cancellation,
  }) async {
    cancellation?.check();
    final token = await _tokens.load(source.id);
    cancellation?.check();
    final abort = Completer<void>();
    void cancel() {
      if (!abort.isCompleted) abort.complete();
    }

    cancellation?.whenCancelled.then((_) => cancel());
    final uri = source.endpoint!.resolve('api/v1/$path');
    final request = http.AbortableRequest(
      method ?? (body == null ? 'GET' : 'POST'),
      query == null ? uri : uri.replace(queryParameters: query),
      abortTrigger: abort.future,
    )..followRedirects = false;
    if (token?.isNotEmpty == true) {
      request.headers['Authorization'] = 'Bearer $token';
    }
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    try {
      final response = await _client
          .send(request)
          .timeout(
            const Duration(seconds: 125),
            onTimeout: () {
              cancel();
              throw TimeoutException('Source request timed out');
            },
          );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        // 仅保留可安全映射的业务码；不把服务器消息、URL 或凭据带入诊断。
        final bytes = BytesBuilder(copy: false);
        var complete = true;
        await for (final chunk in response.stream.timeout(
          const Duration(seconds: 30),
        )) {
          if (bytes.length + chunk.length > 65536) {
            complete = false;
            break;
          }
          bytes.add(chunk);
        }
        String? code;
        if (complete) {
          try {
            final body = jsonDecode(utf8.decode(bytes.takeBytes()));
            final value = body is Map && body['error'] is Map
                ? (body['error'] as Map)['code']
                : null;
            if (value is String &&
                RegExp(r'^[A-Z][A-Z0-9_]{0,79}$').hasMatch(value)) {
              code = value;
            }
          } on FormatException {
            // HTML 错误页等仍按真实 HTTP 状态反馈。
          }
        }
        cancellation?.check();
        throw MansouRequestException(response.statusCode, code: code);
      }
      return response;
    } on http.RequestAbortedException {
      throw const MansouImportCancelled();
    }
  }

  Future<dynamic> json(
    LibrarySource source,
    String path, {
    Map<String, String>? query,
    Object? body,
    String? method,
    MansouImportCancellation? cancellation,
  }) async {
    final response = await request(
      source,
      path,
      query: query,
      body: body,
      method: method,
      cancellation: cancellation,
    );
    final text = await response.stream
        .timeout(const Duration(seconds: 125))
        .transform(utf8.decoder)
        .join();
    cancellation?.check();
    return jsonDecode(text);
  }

  @override
  Future<List<CatalogRemoteSource>> sources(
    LibrarySource source, {
    MansouImportCancellation? cancellation,
  }) async {
    final results = await Future.wait([
      json(source, 'sources/installed', cancellation: cancellation),
      json(source, 'novels/sources', cancellation: cancellation),
    ]);
    final comics = (results[0] as List).cast<Map<String, dynamic>>();
    final novels = ((results[1] as Map<String, dynamic>)['sources'] as List)
        .cast<Map<String, dynamic>>();
    return [
      for (final item in comics)
        if (((item['capabilities'] as Map?)?['search'] ?? item['hasSearch']) ==
                true &&
            item['hasComic'] != false)
          CatalogRemoteSource(
            key: item['key'] as String,
            name: item['name'] as String,
            comic: true,
          ),
      for (final item in novels)
        if (item['enabled'] == true &&
            item['searchSupported'] == true &&
            item['downloadSupported'] == true)
          CatalogRemoteSource(
            key: item['id'] as String,
            name: item['name'] as String,
            comic: false,
          ),
    ];
  }

  CatalogBook comic(
    LibrarySource source,
    String sourceKey,
    Map<String, dynamic> item,
  ) => CatalogBook(
    source: source,
    sourceKey: sourceKey,
    key: (item['comicId'] ?? item['id']) as String,
    title: item['title'] as String,
    format: PublicationFormat.comicArchive,
    description: item['description'] as String?,
    cover: item['cover'] is String
        ? imageUri(source, sourceKey, item['cover'] as String, thumbnail: true)
        : null,
    chapters: [
      if (((item['chapters'] as Map?)?.isEmpty ?? true) &&
          item.containsKey('comicId'))
        CatalogChapter(key: '_default', title: item['title'] as String),
      for (final entry
          in ((item['chapters'] as Map<String, dynamic>?) ?? {}).entries)
        CatalogChapter(key: entry.key, title: entry.value as String),
    ],
  );

  CatalogBook novel(
    LibrarySource source,
    String sourceKey,
    Map<String, dynamic> item,
  ) => CatalogBook(
    source: source,
    sourceKey: sourceKey,
    key: item['bookUrl'] as String,
    title: item['name'] as String,
    format: PublicationFormat.text,
    authors: [
      if ((item['author'] as String? ?? '').isNotEmpty)
        item['author'] as String,
    ],
    description: item['intro'] as String?,
    cover: Uri.tryParse(item['coverUrl'] as String? ?? ''),
  );

  @override
  Stream<CatalogSearchGroup> search(
    CatalogSearchRequest request,
    MansouImportCancellation cancellation,
  ) async* {
    final available = await sources(request.source, cancellation: cancellation);
    cancellation.check();
    final selected = available
        .where(
          (item) =>
              (request.sourceKey == null || request.sourceKey == item.key) &&
              (request.selectedSources == null ||
                  request.selectedSources!.contains(
                    '${item.comic ? 'comic' : 'novel'}:${item.key}',
                  )),
        )
        .toList();
    if (selected.isEmpty ||
        !selected.any(
          (item) => request.comics
              ? item.comic
              : request.novels
              ? !item.comic
              : true,
        )) {
      yield CatalogSearchGroup(
        id: request.source.id,
        source: request.source,
        label: request.source.name,
        error:
            selected.isEmpty &&
                (request.sourceKey != null ||
                    request.selectedSources?.isNotEmpty == true)
            ? StateError('Selected source is unavailable')
            : null,
      );
      return;
    }
    final controller = StreamController<CatalogSearchGroup>();
    controller.onCancel = () {
      cancellation.isCancelled = true;
    };
    Future<void> forward(Stream<CatalogSearchGroup> stream) async {
      try {
        await for (final group in stream) {
          if (!cancellation.isCancelled) controller.add(group);
        }
      } catch (error) {
        if (!cancellation.isCancelled) {
          controller.add(
            CatalogSearchGroup(
              id: request.source.id,
              source: request.source,
              label: request.source.name,
              error: error,
            ),
          );
        }
      }
    }

    final operations = [
      if (!request.novels)
        forward(_searchComics(request, selected, cancellation)),
      if (!request.comics)
        forward(_searchNovels(request, selected, cancellation)),
    ];
    unawaited(Future.wait(operations).whenComplete(controller.close));
    yield* controller.stream;
  }

  Stream<CatalogSearchGroup> _searchComics(
    CatalogSearchRequest input,
    List<CatalogRemoteSource> selected,
    MansouImportCancellation cancellation,
  ) async* {
    final source = input.source;
    final comics = selected.where((item) => item.comic).toList();
    if (comics.isEmpty) return;
    final intents = <String, String>{};
    final groups = <String, String>{};
    var scheduled = comics;
    if (input.sourceKey == null) {
      final plan = await json(
        source,
        'search/plan',
        body: {'sourceKeys': comics.map((item) => item.key).toList()},
        cancellation: cancellation,
      ) as Map<String, dynamic>;
      final available = {for (final item in comics) item.key: item};
      scheduled = [];
      for (final row in plan['sources'] as List) {
        final key = row['sourceKey'] as String;
        final intent = row['intent'] as String? ?? 'normal';
        if (!available.containsKey(key) ||
            intents.containsKey(key) ||
            !{'normal', 'probe'}.contains(intent)) {
          throw const FormatException('Invalid Mansou search plan');
        }
        intents[key] = intent;
        groups[key] = row['groupKey'] as String;
        scheduled.add(available[key]!);
      }
      for (final row in plan['skipped'] as List) {
        final key = row['sourceKey'] as String;
        if (!available.containsKey(key) || intents.containsKey(key)) {
          throw const FormatException('Invalid Mansou skipped source');
        }
        yield CatalogSearchGroup(
          id: '${source.id}:comic:$key',
          source: source,
          label: available[key]!.name,
          error: StateError('Source search deferred by server'),
        );
      }
    } else {
      // 用户显式选择单源时允许手动重试；聚合搜索遵守服务端质量计划。
      intents[input.sourceKey!] = 'manual';
    }
    // 各源独立完成，失败项保留错误，单源 cursor 不混用于其他源。
    final controller = StreamController<CatalogSearchGroup>();
    Future<void> searchSource(CatalogRemoteSource item) async {
      try {
        final value = await json(
          source,
          'search/${Uri.encodeComponent(item.key)}',
          query: {
            'keyword': input.keyword,
            'intent': intents[item.key]!,
            if (input.next?.startsWith('cursor:') == true)
              'next': input.next!.substring(7)
            else
              'page': input.next ?? '1',
          },
          cancellation: cancellation,
        ) as Map<String, dynamic>;
        final page = int.tryParse(input.next ?? '1') ?? 1;
        final cursor = value['next'] as String?;
        controller.add(
          CatalogSearchGroup(
            id: '${source.id}:comic:${item.key}',
            source: source,
            label: item.name,
            books: [
              for (final book in value['comics'] as List)
                comic(source, item.key, book as Map<String, dynamic>),
            ],
            next: cursor?.isNotEmpty == true
                ? 'cursor:$cursor'
                : (value['maxPage'] as num? ?? page) > page
                ? '${page + 1}'
                : null,
          ),
        );
      } catch (error) {
        if (!cancellation.isCancelled) {
          controller.add(
            CatalogSearchGroup(
              id: '${source.id}:comic:${item.key}',
              source: source,
              label: item.name,
              error: error,
            ),
          );
        }
      }
    }

    final pending = List.of(scheduled);
    final busyGroups = <String>{};
    Future<void> worker() async {
      while (pending.isNotEmpty && !cancellation.isCancelled) {
        final index = pending.indexWhere(
          (item) => !busyGroups.contains(groups[item.key] ?? item.key),
        );
        if (index < 0) return;
        final item = pending.removeAt(index);
        final group = groups[item.key] ?? item.key;
        busyGroups.add(group);
        try {
          await searchSource(item);
        } finally {
          busyGroups.remove(group);
        }
      }
    }

    final operations = List.generate(
      scheduled.length.clamp(0, 4),
      (_) => worker(),
    );
    unawaited(Future.wait(operations).whenComplete(controller.close));
    yield* controller.stream;
    cancellation.check();
  }

  Stream<CatalogSearchGroup> _searchNovels(
    CatalogSearchRequest input,
    List<CatalogRemoteSource> selected,
    MansouImportCancellation cancellation,
  ) async* {
    final source = input.source;
    final novels = selected.where((item) => !item.comic).toList();
    if (novels.isEmpty) return;
    if (novels.length > 100) {
      for (var offset = 0; offset < novels.length; offset += 100) {
        cancellation.check();
        yield* _searchNovels(
          input,
          novels.sublist(offset, (offset + 100).clamp(0, novels.length)),
          cancellation,
        );
      }
      return;
    }
    final response = await request(
      source,
      'novels/search',
      body: {
        'keyword': input.keyword,
        'page': int.tryParse(input.next ?? '1') ?? 1,
        'sourceIds': novels.map((item) => item.key).toList(),
      },
      cancellation: cancellation,
    );
    if (!(response.headers['content-type'] ?? '').contains(
      'application/x-ndjson',
    )) {
      await response.stream.drain<void>().timeout(const Duration(seconds: 30));
      throw const FormatException('Expected NDJSON');
    }
    var started = false;
    var complete = false;
    var total = 0;
    final received = <String>{};
    await for (final line
        in response.stream
            .timeout(const Duration(seconds: 125))
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
      cancellation.check();
      if (line.trim().isEmpty) continue;
      if (complete) throw const FormatException('Data after completion');
      final event = jsonDecode(line) as Map<String, dynamic>;
      switch (event['type']) {
        case 'start':
          if (started) throw const FormatException('Duplicate search start');
          started = true;
          total = event['totalSources'] as int;
        case 'source':
          if (!started) throw const FormatException('Missing search start');
          final item = event['source'] as Map<String, dynamic>;
          final key = item['sourceId'] as String;
          if (!received.add(key)) {
            throw const FormatException('Duplicate source result');
          }
          final books = [
            for (final book in item['books'] as List)
              novel(source, key, book as Map<String, dynamic>),
          ];
          yield CatalogSearchGroup(
            id: '${source.id}:novel:$key',
            source: source,
            label: item['sourceName'] as String,
            books: books,
            error: item['status'] == 'error'
                ? const FormatException('Source search failed')
                : null,
            next: books.isEmpty
                ? null
                : '${(int.tryParse(input.next ?? '1') ?? 1) + 1}',
          );
        case 'complete':
          if (!started ||
              event['cancelled'] == true ||
              total != received.length) {
            throw const FormatException('Incomplete search');
          }
          complete = true;
        default:
          throw const FormatException('Source search interrupted');
      }
    }
    if (!complete) throw const FormatException('Search stream disconnected');
  }

  @override
  Future<CatalogBook> details(
    CatalogBook book,
    MansouImportCancellation cancellation,
  ) async {
    if (book.isComic) {
      final data = await json(
        book.source,
        'comics/${Uri.encodeComponent(book.sourceKey!)}/detail',
        query: {'comicId': book.key},
        cancellation: cancellation,
      );
      return comic(book.source, book.sourceKey!, data as Map<String, dynamic>);
    }
    final data = await json(
      book.source,
      'novels/catalog',
      body: {'sourceId': book.sourceKey, 'bookUrl': book.key},
      cancellation: cancellation,
    ) as Map<String, dynamic>;
    if (data['tocComplete'] != true) {
      throw const FormatException('Incomplete chapter catalog');
    }
    return CatalogBook(
      source: book.source,
      sourceKey: book.sourceKey,
      key: book.key,
      title: book.title,
      authors: book.authors,
      format: book.format,
      cover: book.cover,
      description: book.description,
      chapters: [
        for (final item in data['chapters'] as List)
          CatalogChapter(
            key: item['url'] as String,
            title: item['title'] as String,
          ),
      ],
    );
  }

  @override
  Future<List<String>> pages(
    CatalogBook book,
    String chapter,
    MansouImportCancellation cancellation,
  ) async {
    final data = await json(
      book.source,
      'comics/${Uri.encodeComponent(book.sourceKey!)}/pages',
      query: {'comicId': book.key, 'episodeId': chapter},
      cancellation: cancellation,
    );
    return (data['images'] as List).cast<String>();
  }

  Future<Uint8List> image(
    CatalogBook book,
    String chapter,
    String key,
    MansouImportCancellation cancellation,
  ) async {
    final response = await request(
      book.source,
      'image',
      query: {
        'sourceKey': book.sourceKey!,
        'imageKey': key,
        'comicId': book.key,
        'episodeId': chapter,
      },
      cancellation: cancellation,
    );
    return response.stream.toBytes().timeout(const Duration(seconds: 60));
  }

  @override
  Future<String> text(
    CatalogBook book,
    String chapter,
    MansouImportCancellation cancellation,
  ) async {
    final data = await json(
      book.source,
      'novels/preview',
      body: {
        'sourceId': book.sourceKey,
        'bookUrl': book.key,
        'chapterUrl': chapter,
      },
      cancellation: cancellation,
    );
    return data['content'] as String;
  }

  @override
  Future<MansouDownload> download(CatalogBook book) async {
    final data = await json(
      book.source,
      book.isComic ? 'downloads' : 'novels/downloads',
      body: book.isComic
          ? {'sourceKey': book.sourceKey, 'comicId': book.key, 'all': true}
          : {
              'sourceId': book.sourceKey,
              'book': {
                'bookUrl': book.key,
                'name': book.title,
                'author': book.authors.join(', '),
              },
              'all': true,
            },
    );
    return MansouDownload(
      id: data['id'] as String,
      title: book.title,
      kind: book.isComic ? MansouDownloadKind.comic : MansouDownloadKind.novel,
      authors: book.authors,
    );
  }

  @override
  Future<CatalogDownloadStatus> downloadStatus(
    CatalogBook book,
    MansouDownload download,
  ) async {
    final data = await json(
      book.source,
      book.isComic ? 'downloads' : 'novels/downloads',
    ) as List;
    final task = data
        .cast<Map<String, dynamic>>()
        .where((item) => item['id'] == download.id)
        .firstOrNull;
    if (task == null) {
      throw const FormatException('Download task no longer exists');
    }
    final completed = task['completed'] as num? ?? 0;
    final total = task['total'] as num? ?? 0;
    return CatalogDownloadStatus(
      status: task['status'] as String,
      fraction: task['totalKnown'] == false || total <= 0
          ? null
          : (completed / total).clamp(0, 1),
    );
  }

  @override
  Future<List<MansouDownload>> existingDownloads(CatalogBook book) async {
    final tasks = await json(
      book.source,
      book.isComic ? 'downloads' : 'novels/downloads',
    ) as List;
    return [
      for (final task in tasks.cast<Map<String, dynamic>>())
        if (task['status'] == 'completed' &&
            task['all'] == true &&
            (book.isComic
                ? task['sourceKey'] == book.sourceKey &&
                      task['comicId'] == book.key
                : task['sourceId'] == book.sourceKey &&
                      task['bookUrl'] == book.key &&
                      (task['start'] ?? 1) == 1))
          MansouDownload(
            id: task['id'] as String,
            title: book.title,
            authors: book.authors,
            kind: book.isComic
                ? MansouDownloadKind.comic
                : MansouDownloadKind.novel,
          ),
    ];
  }

  @override
  Future<void> controlDownload(
    CatalogBook book,
    MansouDownload download,
    String action,
  ) async {
    if (!{'pause', 'resume', 'cancel', 'rerun'}.contains(action)) {
      throw ArgumentError.value(action);
    }
    final category = book.isComic ? 'downloads' : 'novels/downloads';
    final operation = !book.isComic && action == 'rerun' ? 'resume' : action;
    await json(
      book.source,
      '$category/${Uri.encodeComponent(download.id)}/$operation',
      body: {},
    );
  }
}

Uri imageUri(
  LibrarySource source,
  String sourceKey,
  String imageKey, {
  bool thumbnail = false,
}) => source.endpoint!
    .resolve('api/v1/image')
    .replace(
      queryParameters: {
        'sourceKey': sourceKey,
        'imageKey': imageKey,
        if (thumbnail) 'thumbnail': 'true',
      },
    );
