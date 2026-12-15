import 'dart:io';

import 'package:fbooks/application/audiobookshelf/audiobookshelf_ebook.dart';
import 'package:fbooks/application/remote_files/remote_file_importer.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';

import 'dart:async';
import 'dart:convert';

import 'package:fbooks/application/audiobookshelf/audiobookshelf_sessions.dart';
import 'package:crypto/crypto.dart';
import 'package:fbooks/application/audiobookshelf/audiobookshelf_progress_sync.dart';
import 'package:fbooks/domain/audio/audio_playback.dart';
import 'package:fbooks/application/audiobookshelf/audiobookshelf_client.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/mansou/mansou_token_repository.dart';
import 'package:fbooks/application/opds/opds_catalog.dart';
import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:http/http.dart' as http;

class HttpAudiobookshelfClient
    implements
        AudiobookshelfEbookClient,
        AudiobookshelfClient,
        AudiobookshelfProgressClient,
        ListeningClient {
  const HttpAudiobookshelfClient(this.httpClient, this.tokens);
  final http.Client httpClient;
  final MansouTokenRepository tokens;

  Uri endpoint(
    LibrarySource source,
    List<String> segments, {
    Map<String, String>? query,
  }) {
    if (segments.any(
      (segment) => segment.isEmpty || segment == '.' || segment == '..',
    )) {
      throw const FormatException('Invalid Audiobookshelf identifier');
    }
    final base = normalizeAudiobookshelfEndpoint(source.endpoint.toString());
    return base.replace(
      pathSegments: [
        ...base.pathSegments.where((s) => s.isNotEmpty),
        'api',
        ...segments,
      ],
      queryParameters: query,
    );
  }

  Future<http.StreamedResponse> request(
    LibrarySource source,
    Uri uri,
    MansouImportCancellation cancellation,
  ) => _send(source, uri, cancellation);

  Future<http.StreamedResponse> _send(
    LibrarySource source,
    Uri uri,
    MansouImportCancellation cancellation, {
    String? credentialDigest,
    Map<String, Object>? body,
    String method = 'GET',
  }) async {
    cancellation.check();
    final base = normalizeAudiobookshelfEndpoint(source.endpoint.toString());
    if (uri.origin != base.origin ||
        !uri.path.startsWith('${base.path}api/') ||
        uri.userInfo.isNotEmpty ||
        uri.hasFragment) {
      throw const FormatException('Invalid Audiobookshelf resource');
    }
    final token = await tokens.load(source.id);
    cancellation.check();
    if (credentialDigest != null && _digest(token) != credentialDigest) {
      throw AudioSyncFailure.changed;
    }
    final timeoutAbort = Completer<void>();
    final request =
        http.AbortableRequest(
            method,
            uri,
            abortTrigger: Future.any([
              cancellation.whenCancelled,
              timeoutAbort.future,
            ]),
          )
          ..followRedirects = false
          ..headers['Authorization'] = 'Bearer ${token ?? ''}';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    try {
      final response = await httpClient
          .send(request)
          .timeout(
            const Duration(seconds: 30),
            onTimeout: () {
              timeoutAbort.complete();
              throw TimeoutException('Audiobookshelf request timed out');
            },
          );
      if (response.statusCode != 200) {
        await response.stream.drain<void>().timeout(
          const Duration(seconds: 30),
        );
        throw MansouRequestException(response.statusCode);
      }
      return response;
    } on http.RequestAbortedException {
      throw const MansouImportCancelled();
    }
  }

  Future<Map<String, dynamic>> _json(
    LibrarySource source,
    List<String> segments,
    MansouImportCancellation cancellation, {
    Map<String, String>? query,
    String? credentialDigest,
  }) async {
    final response = await _send(
      source,
      endpoint(source, segments, query: query),
      cancellation,
      credentialDigest: credentialDigest,
    );
    final bytes = await response.stream
        .timeout(const Duration(seconds: 30))
        .transform(utf8.decoder)
        .join();
    cancellation.check();
    return jsonDecode(bytes) as Map<String, dynamic>;
  }

  @override
  Future<void> submitSession(
    CatalogBook book,
    String digest,
    Map<String, Object> payload,
    MansouImportCancellation cancel,
  ) async {
    final response = await _send(
      book.source,
      endpoint(book.source, ['session', 'local-all']),
      cancel,
      credentialDigest: digest,
      method: 'POST',
      body: {
        'deviceInfo': {'clientName': 'Fbooks'},
        'sessions': [payload],
      },
    );
    final body = await response.stream
        .timeout(const Duration(seconds: 30))
        .transform(utf8.decoder)
        .join();
    cancel.check();
    final results = jsonDecode(body)['results'];
    if (results is! List ||
        results.length != 1 ||
        results.single['id'] != payload['id'] ||
        results.single['success'] != true) {
      throw const FormatException('Listening session not acknowledged');
    }
  }

  String _digest(String? token) {
    if (token == null || token.isEmpty) throw AudioSyncFailure.changed;
    return sha256.convert(utf8.encode(token)).toString();
  }

  @override
  Future<PreparedDownload> prepareEbook(
    CatalogBook book,
    MansouImportCancellation cancel,
    void Function(int, int) progress,
  ) async {
    final source = book.source;
    final digest = _digest(await tokens.load(source.id));
    Future<
      ({String ino, String name, int size, Object? updated, Object? modified})
    >
    describe() async {
      final item = await _json(
        source,
        ['items', book.key],
        cancel,
        query: {'expanded': '1'},
        credentialDigest: digest,
      );
      final details = _book(source, item);
      if (details == null ||
          details.identity != book.identity ||
          details.audioTracks.isEmpty) {
        throw RemoteFileFailure.changed;
      }
      final file = item['media']['ebookFile'];
      if (file == null) throw EbookFailure.absent;
      final metadata = file['metadata'];
      final name = metadata?['filename'];
      final size = metadata?['size'];
      final ino = file['ino']?.toString();
      if (ino == null ||
          !validRemoteSegment(ino) ||
          details.audioTracks.any((t) => t.key == ino) ||
          size is! int ||
          size <= 0 ||
          name is! String ||
          !supportedRemoteFile(name) ||
          PublicationFormatDetector.fromFileName(name) ==
              PublicationFormat.audio ||
          file['ebookFormat'] != name.split('.').last.toLowerCase()) {
        throw EbookFailure.unsupported;
      }
      return (
        ino: ino,
        name: name,
        size: size,
        updated: file['updatedAt'],
        modified: metadata['mtimeMs'],
      );
    }

    final file = await describe();
    return (
      name: file.name,
      size: file.size,
      download: (String path) async {
        final response = await _send(
          source,
          endpoint(source, ['items', book.key, 'file', file.ino, 'download']),
          cancel,
          credentialDigest: digest,
        );
        var received = 0;
        final sink = File(path).openWrite();
        try {
          await sink.addStream(
            response.stream.timeout(const Duration(seconds: 30)).map((chunk) {
              cancel.check();
              received += chunk.length;
              if (received > file.size) throw RemoteFileFailure.changed;
              progress(received, file.size);
              return chunk;
            }),
          );
        } finally {
          await sink.close();
        }
        cancel.check();
        if (received != file.size || await describe() != file) {
          throw RemoteFileFailure.changed;
        }
      },
      verify: () async {
        if (_digest(await tokens.load(source.id)) != digest) {
          throw RemoteFileFailure.changed;
        }
      },
    );
  }

  int _ms(Object? seconds) {
    if (seconds is! num || !seconds.isFinite || seconds < 0) {
      throw AudioSyncFailure.unsupported;
    }
    return (seconds * 1000).round();
  }

  @override
  Future<AudioSyncRemote> readSessionProgress(
    CatalogBook book,
    String grant,
    MansouImportCancellation cancel,
  ) => readProgress(book, cancel, grant: grant);

  @override
  Future<AudioSyncRemote> readProgress(
    CatalogBook book,
    MansouImportCancellation cancel, {
    String? grant,
  }) async {
    final source = book.source;
    final token = await tokens.load(source.id);
    final digest = _digest(token);
    if (grant != null && listeningGrant(source, token!) != grant) {
      throw AudioSyncFailure.changed;
    }
    final item = await _json(
      source,
      ['items', book.key],
      cancel,
      query: {'expanded': '1'},
      credentialDigest: digest,
    );
    final details = _book(source, item);
    final timeline = item['media']['tracks'] as List?;
    if (details == null ||
        details.identity != book.identity ||
        timeline == null ||
        timeline.isEmpty ||
        timeline.length != details.audioTracks.length) {
      throw AudioSyncFailure.unsupported;
    }
    final tracks = <ServerTrack>[];
    var end = 0;
    for (final (i, t) in timeline.indexed) {
      final audio = details.audioTracks[i];
      final start = _ms(t['startOffset']);
      if (start != end ||
          t['ino'] == null ||
          t['ino'].toString() != audio.key) {
        throw AudioSyncFailure.unsupported;
      }
      // 使用累计边界取整，避免长书每轨舍入误差相加。
      final duration = t['duration'];
      if (duration is! num || duration <= 0) throw AudioSyncFailure.unsupported;
      end = _ms((t['startOffset'] as num) + duration);
      tracks.add((file: audio.acquisition.href, durationMs: end - start));
    }
    ServerPosition? progress;
    try {
      final data = await _json(
        source,
        ['me', 'progress', book.key],
        cancel,
        credentialDigest: digest,
      );
      if (data['libraryItemId'] != book.key ||
          data['episodeId'] != null ||
          data['mediaItemType'] != 'book' ||
          data['id'] is! String ||
          data['lastUpdate'] is! int ||
          data['isFinished'] is! bool ||
          (_ms(data['duration']) - end).abs() > 1) {
        throw AudioSyncFailure.unsupported;
      }
      progress = (
        id: data['id'] as String,
        updated: data['lastUpdate'] as int,
        timeMs: _ms(data['currentTime']),
        finished: data['isFinished'] as bool,
      );
    } on MansouRequestException catch (e) {
      if (e.statusCode != 404) rethrow;
    }
    return (tracks: tracks, progress: progress, credentialDigest: digest);
  }

  @override
  Future<void> verifyTracks(
    CatalogBook book,
    List<AudioTrack> tracks,
    String credentialDigest,
    MansouImportCancellation cancel,
  ) async {
    for (final track in tracks) {
      cancel.check();
      final response = await _send(
        book.source,
        track.sourceLocation!,
        cancel,
        credentialDigest: credentialDigest,
      );
      final digest = await sha256
          .bind(response.stream.timeout(const Duration(seconds: 30)))
          .first;
      cancel.check();
      if (digest.toString() != track.revision) throw AudioSyncFailure.changed;
    }
  }

  @override
  Future<void> uploadProgress(
    CatalogBook book,
    String credentialDigest,
    int timeMs,
    int totalMs,
    MansouImportCancellation cancel,
  ) async {
    if (totalMs <= 0 || timeMs < 0 || timeMs > totalMs) {
      throw AudioSyncFailure.unsupported;
    }
    final response = await _send(
      book.source,
      endpoint(book.source, ['me', 'progress', book.key]),
      cancel,
      credentialDigest: credentialDigest,
      method: 'PATCH',
      body: {
        'duration': totalMs / 1000,
        'currentTime': timeMs / 1000,
        'progress': timeMs / totalMs,
        // ABS 取消完读时显式传 false 会清零 currentTime。按精确位置更新，禁用默认十秒提前完读。
        if (timeMs == totalMs) 'isFinished': true,
        'markAsFinishedTimeRemaining': timeMs == totalMs ? 1 : 0,
      },
    );
    await response.stream.drain<void>().timeout(const Duration(seconds: 30));
    cancel.check();
  }

  @override
  Future<List<AudiobookshelfLibrary>> libraries(
    LibrarySource source,
    MansouImportCancellation cancellation,
  ) async {
    final json = await _json(source, ['libraries'], cancellation);
    return [
      for (final row in json['libraries'] as List)
        if (row['mediaType'] == 'book')
          AudiobookshelfLibrary(
            id: row['id'] as String,
            name: row['name'] as String,
          ),
    ];
  }

  @override
  Future<AudiobookshelfPage> browse(
    LibrarySource source,
    String libraryId,
    MansouImportCancellation cancellation, {
    int page = 0,
  }) async {
    if (page < 0) throw ArgumentError.value(page);
    final json = await _json(
      source,
      ['libraries', libraryId, 'items'],
      cancellation,
      query: {
        'page': '$page',
        'limit': '30',
        'expanded': '1',
        'sort': 'media.metadata.title',
      },
    );
    final books = <CatalogBook>[];
    for (final row in json['results'] as List) {
      final book = _book(source, row as Map<String, dynamic>);
      if (book != null) books.add(book);
    }
    final total = (json['total'] as num).toInt();
    return AudiobookshelfPage(
      books,
      next: (page + 1) * 30 < total ? page + 1 : null,
    );
  }

  @override
  Future<List<CatalogBook>> search(
    LibrarySource source,
    String keyword,
    MansouImportCancellation cancellation,
  ) async {
    final books = <CatalogBook>[];
    for (final library in await libraries(source, cancellation)) {
      final json = await _json(
        source,
        ['libraries', library.id, 'search'],
        cancellation,
        query: {'q': keyword, 'limit': '100'},
      );
      for (final row in json['book'] as List? ?? const []) {
        final book = _book(source, row['libraryItem'] as Map<String, dynamic>);
        if (book != null) books.add(book);
      }
    }
    return books;
  }

  @override
  Future<CatalogBook> details(
    CatalogBook book,
    MansouImportCancellation cancellation,
  ) async {
    final json = await _json(
      book.source,
      ['items', book.key],
      cancellation,
      query: {'expanded': '1'},
    );
    final result = _book(book.source, json);
    if (result == null ||
        result.key != book.key ||
        result.sourceKey != book.sourceKey) {
      throw const FormatException(
        'Audiobook unavailable or unsupported audio format',
      );
    }
    return result;
  }

  CatalogBook? _book(LibrarySource source, Map<String, dynamic> item) {
    if (item['mediaType'] != 'book' ||
        item['isMissing'] == true ||
        item['isInvalid'] == true) {
      return null;
    }
    final media = item['media'] as Map<String, dynamic>;
    final metadata = media['metadata'] as Map<String, dynamic>;
    final rawFiles = media['audioFiles'] as List?;
    final files = rawFiles?.where((f) => f['exclude'] != true).toList();
    if ((files != null && files.isEmpty) ||
        (files == null && (media['numAudioFiles'] as num? ?? 0) <= 0)) {
      return null;
    }
    files?.sort((a, b) => (a['index'] as num).compareTo(b['index'] as num));
    final tracks = <CatalogAudioTrack>[];
    if (files != null) {
      for (final file in files) {
        final fileMetadata = file['metadata'] as Map<String, dynamic>?;
        // 搜索接口可能仅返回 inode 与序号，详情请求再获取完整文件信息。
        if (fileMetadata == null) continue;
        final name = fileMetadata['filename'] as String;
        if (PublicationFormatDetector.fromFileName(name) !=
                PublicationFormat.audio ||
            file['error'] != null) {
          return null;
        }
        final key = file['ino'].toString();
        if (tracks.any((t) => t.key == key)) {
          throw const FormatException('Duplicate audio file');
        }
        tracks.add(
          CatalogAudioTrack(
            key: key,
            fileName: name,
            acquisition: OpdsAcquisition(
              href: endpoint(source, [
                'items',
                item['id'] as String,
                'file',
                key,
                'download',
              ]),
              mediaType: PublicationFormatDetector.mediaTypeFor(
                PublicationFormat.audio,
                fileName: name,
              ),
            ),
          ),
        );
      }
    }
    final authors = metadata['authors'] as List?;
    final series = (metadata['series'] as List? ?? const [])
        .whereType<Map>()
        .where(
          (s) => s['name'] is String && (s['name'] as String).trim().isNotEmpty,
        )
        .firstOrNull;
    return CatalogBook(
      source: source,
      key: item['id'] as String,
      sourceKey: item['libraryId'] as String,
      title: metadata['title'] as String,
      series: series?['name'] as String? ?? metadata['seriesName'] as String?,
      seriesNumber: series?['sequence']?.toString(),
      format: PublicationFormat.audio,
      authors: authors == null
          ? [
              if (metadata['authorName'] is String)
                metadata['authorName'] as String,
            ]
          : [for (final author in authors) author['name'] as String],
      description: metadata['description'] as String?,
      cover: media['coverPath'] == null
          ? null
          : endpoint(source, ['items', item['id'] as String, 'cover']),
      tags: (media['tags'] as List? ?? const []).cast<String>(),
      acquisitions: tracks.map((t) => t.acquisition).toList(),
      audioTracks: tracks,
    );
  }
}
