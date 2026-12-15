import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/publication_import_coordinator.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/application/reader/comic_reader_session.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/data/remote_files/remote_cbz.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_repository.dart';
import 'package:fbooks/domain/reading/comic_archive_file_name_encoding.dart';
import 'package:fbooks/domain/reading/comic_archive_file_name_encoding_repository.dart';
import 'package:fbooks/domain/reading/comic_document.dart';
import 'package:path/path.dart' as path;
import 'package:uuid/uuid.dart';

class RemoteComicReader {
  RemoteComicReader(
    this.sources,
    this.books,
    this.coordinator,
    this.encodings,
    this.cache,
  );
  final RemoteFileSources sources;
  final PublicationRepository books;
  final PublicationImportCoordinator coordinator;
  final ComicArchiveFileNameEncodingRepository encodings;
  final RemotePageCache cache;

  // 浏览入口已读取目录。首次建立会话时复用一次，只保留最近一次结果。
  (Uri, RemoteCbz)? _prepared;

  static Uri? identity(Publication book) {
    if (book.format != PublicationFormat.comicArchive ||
        book.source.kind != LibrarySourceKind.local ||
        book.assets.any((a) => a.kind.isReadableLocalFile)) {
      return null;
    }
    return book.assets
        .where(
          (a) =>
              a.kind == PublicationAssetKind.importedSource &&
              a.location.scheme == 'fbooks-direct',
        )
        .firstOrNull
        ?.location;
  }

  Future<_Slices> _reader(
    LibrarySource source,
    RemoteFileEntry entry,
    MansouImportCancellation token, {
    bool persistent = false,
  }) async {
    final client = sources.client;
    if (client is! RemoteRangeClient || !entry.canStream(source.kind)) {
      throw RemoteFileFailure.invalidFile;
    }
    final login = await sources.login(source);
    token.check();
    return _Slices(client, source.endpoint!, login, entry, token, persistent);
  }

  Future<Publication> prepare(
    LibrarySource source,
    RemoteFileEntry entry,
    MansouImportCancellation token,
  ) async {
    final read = await _reader(source, entry, token);
    final archive = await RemoteCbz.open(entry.size!, read.call);
    final uri = entry.comicIdentity(source, archive.digest);
    return coordinator.run(() async {
      final previous = await books.findByAssetLocation(uri);
      token.check();
      _prepared = (uri, archive);
      if (previous != null) return previous;
      final id = const Uuid().v4();
      final book = Publication(
        id: id,
        source: LocalPublicationImporter.localSource,
        title: path.posix.basenameWithoutExtension(entry.name),
        format: PublicationFormat.comicArchive,
        assets: [
          PublicationAsset(
            id: const Uuid().v4(),
            publicationId: id,
            kind: PublicationAssetKind.importedSource,
            location: uri,
          ),
        ],
      );
      await books.save(book);
      return book;
    });
  }

  Future<ComicReaderSession> open(
    Publication book,
    MansouImportCancellation token,
  ) async {
    final uri = identity(book)!;
    final parts = uri.pathSegments;
    if (parts.length < 2 ||
        uri.host != sources.kind.name ||
        !parts.skip(1).every(validRemoteSegment)) {
      throw RemoteFileFailure.invalidFile;
    }
    final source = (await sources.repository.listSources())
        .where((s) => s.id == parts.first && s.kind == sources.kind)
        .firstOrNull;
    if (source == null) throw RemoteFileFailure.credentials;
    final list = await sources.browse(
      source,
      parts.sublist(1, parts.length - 1),
      token,
    );
    final entry = list.where((e) => e.name == parts.last).firstOrNull;
    if (entry == null || !entry.canStream(source.kind)) {
      throw RemoteFileFailure.changed;
    }
    final slices = await _reader(source, entry, token, persistent: true);
    try {
      final encoding = ComicArchiveFileNameEncodingX.fromStorageName(
        await encodings.load(book.id),
      );
      final prepared = _prepared;
      _prepared = null;
      final archive =
          prepared != null &&
              prepared.$1 == uri &&
              encoding == ComicArchiveFileNameEncoding.auto
          ? prepared.$2
          : await RemoteCbz.open(entry.size!, slices.call, encoding: encoding);
      if (entry.comicIdentity(source, archive.digest) != uri) {
        throw RemoteFileFailure.changed;
      }
      return RemoteComicSession(
        archive,
        archive.document(book.id),
        slices.call,
        token,
        cache,
        uri,
        release: slices.close,
      );
    } catch (_) {
      await slices.close();
      rethrow;
    }
  }
}

// 一个会话内并发翻页共享正在建立的连接。只在缓存未命中时连接。
class _Slices {
  _Slices(
    this.client,
    this.endpoint,
    this.login,
    this.entry,
    this.token,
    this.persistent,
  ) {
    token.whenCancelled.then((_) async {
      for (final request in _active) {
        request.isCancelled = true;
      }
      await close();
    });
  }
  final RemoteRangeClient client;
  final Uri endpoint;
  final RemoteFileLogin login;
  final RemoteFileEntry entry;
  final MansouImportCancellation token;
  final bool persistent;
  final _active = <MansouImportCancellation>{};
  Future<RemoteRangeConnection>? _connection;
  Future<void>? _disconnecting;

  Future<Uint8List> call(int offset, int length) async {
    token.check();
    final request = MansouImportCancellation();
    _active.add(request);
    final transport = client;
    Future<RemoteRangeConnection>? pending;
    try {
      late Uint8List bytes;
      if (persistent && transport is PersistentRangeClient) {
        pending = _connection ??= transport.connectRanges(
          endpoint,
          login,
          entry,
        );
        final connection = await pending;
        token.check();
        bytes = await connection.read(offset, length, request);
      } else {
        bytes = await client.readRange(
          endpoint,
          login,
          entry,
          offset,
          length,
          request,
        );
      }
      token.check();
      if (bytes.length != length) throw RemoteFileFailure.changed;
      return bytes;
    } on RemoteFileFailure {
      if (pending != null && identical(pending, _connection)) await close();
      token.check();
      rethrow;
    } finally {
      _active.remove(request);
    }
  }

  Future<void> close() {
    final pending = _connection;
    if (pending == null) return _disconnecting ?? Future.value();
    _connection = null;
    return _disconnecting = _release(pending);
  }

  Future<void> _release(Future<RemoteRangeConnection> pending) async {
    late RemoteRangeConnection connection;
    try {
      connection = await pending;
    } on RemoteFileFailure {
      // 建连失败已由读取方报告，没有待释放的连接。
      return;
    }
    await connection.close();
  }
}

class RemoteComicSession implements PrefetchingComicSession {
  RemoteComicSession(
    this.archive,
    this.document,
    this.read,
    this.token,
    this.cache,
    Uri identity, {
    this.release,
  }) : _key = sha256.convert(utf8.encode(identity.toString())).toString();
  final Future<void> Function()? release;
  final RemoteCbz archive;
  @override
  final ComicDocument document;
  final ReadSlice read;
  final MansouImportCancellation token;
  final RemotePageCache cache;
  final String _key;
  final _pending = <int, Future<Uint8List>>{};
  // 只保留一张已校验的小图，翻到该页时直接交给阅读器，不重复读盘和算 CRC。
  (int, Uint8List)? _prefetched;
  bool _changed = false;

  void _check() {
    if (_changed) throw RemoteFileFailure.changed;
    token.check();
  }

  @override
  Future<Uint8List> readPage(int pageIndex) async {
    _check();
    RangeError.checkValidIndex(pageIndex, document.pages);
    final ready = _prefetched;
    if (ready != null && ready.$1 == pageIndex) {
      _prefetched = null;
      return ready.$2;
    }
    return _pending.putIfAbsent(
      pageIndex,
      () => _load(pageIndex).whenComplete(() {
        _pending.remove(pageIndex);
      }),
    );
  }

  @override
  Future<void> prefetch(int pageIndex) async {
    if (pageIndex >= document.pages.length ||
        _pending.isNotEmpty ||
        _prefetched?.$1 == pageIndex) {
      return;
    }
    try {
      _prefetched = null;
      final bytes = await readPage(pageIndex);
      _check();
      if (bytes.length <= 1 << 20) _prefetched = (pageIndex, bytes);
    } on RemoteFileFailure {
      // 非当前页的断网错误留给实际翻页时重试；版本变化仍会阻断会话。
    } on MansouImportCancelled {
      return;
    } on Exception {
      return;
    }
  }

  Future<Uint8List> _load(int index) async {
    final name = document.pages[index].name;
    final key = '$_key-$index';
    try {
      final cached = await cache.get(key);
      _check();
      if (cached != null && archive.valid(name, cached)) return cached;
      final bytes = await archive.page(name, read);
      _check();
      await cache.put(key, bytes, _check);
      _check();
      return bytes;
    } on RemoteFileFailure catch (e) {
      if (e == RemoteFileFailure.changed) _changed = true;
      rethrow;
    }
  }

  @override
  Future<void> close() async {
    _prefetched = null;
    token.isCancelled = true;
    await release?.call();
  }
}

// 所有在线会话共享磁盘上限。缓存被系统回收或写入失败时仍可在线阅读。
class RemotePageCache {
  RemotePageCache(this.directory, {this.limit = 512 << 20});
  final Future<Directory> Function() directory;
  final int limit;
  final _io = PublicationImportCoordinator();
  final _sizes = <String, int>{};
  int _total = 0;
  Directory? _root;

  // 首次访问时恢复淘汰顺序，避免每次翻页都扫描所有缓存文件。
  Future<Directory> _initialize() async {
    if (_root case final root?) return root;
    final root = await directory();
    await root.create(recursive: true);
    final files = <(String, FileStat)>[];
    await for (final file in root.list(followLinks: false)) {
      if (file is! File) continue;
      final name = path.basename(file.path);
      if (name.endsWith('.part')) {
        await file.delete();
      } else {
        files.add((name, await file.stat()));
      }
    }
    files.sort((a, b) => a.$2.modified.compareTo(b.$2.modified));
    for (final (name, stat) in files) {
      _sizes[name] = stat.size;
      _total += stat.size;
    }
    return _root = root;
  }

  void _forget(String key) {
    _total -= _sizes.remove(key) ?? 0;
  }

  Future<Uint8List?> get(String key) => _io.run(() async {
    try {
      final root = await _initialize();
      final size = _sizes[key];
      if (size == null || size > 64 << 20) return null;
      final file = File(path.join(root.path, key));
      final bytes = await file.readAsBytes();
      await file.setLastModified(DateTime.now());
      _sizes.remove(key);
      _sizes[key] = size;
      return bytes;
    } on FileSystemException {
      _forget(key);
      return null;
    }
  });

  Future<void> put(String key, Uint8List bytes, void Function() check) =>
      _io.run(() async {
        if (bytes.length > limit) return;
        try {
          final root = await _initialize();
          check();
          while (_total - (_sizes[key] ?? 0) + bytes.length > limit) {
            final oldest = _sizes.keys.firstWhere((k) => k != key);
            final file = File(path.join(root.path, oldest));
            if (await file.exists()) await file.delete();
            _forget(oldest);
          }
          final temp = File(path.join(root.path, '$key.part'));
          try {
            await temp.writeAsBytes(bytes);
            check();
            await temp.rename(path.join(root.path, key));
            _forget(key);
            _sizes[key] = bytes.length;
            _total += bytes.length;
          } finally {
            if (await temp.exists()) await temp.delete();
          }
        } on FileSystemException {
          _root = null;
          _sizes.clear();
          _total = 0;
        }
      });
}
