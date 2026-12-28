part of 'local_flow_conversion_artifacts.dart';

// 与整书仓储共用路径、门锁、清理规则及定位元数据协议。
class _LocalFlowChapterArtifacts {
  _LocalFlowChapterArtifacts(this.store);
  final LocalFlowConversionArtifacts store;
  final _resourceCache = FlowChapterResourceCache();
  bool _nativeDigests = false;
  Directory get root => store.root;
  static final _hash = RegExp(r'^[a-f0-9]{64}$');

  Future<FlowChapterConversionArtifact?> open(FlowConversionKey key) async {
    if (!await store._isDirectory(root)) return null;
    final lease = await FlowConversionCacheGuard(root).acquire();
    var transferred = false;
    try {
      final result = await lease.run(() => _open(key, lease));
      transferred = result != null;
      return result;
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    } on ArgumentError {
      return null;
    } on FileSystemException catch (error) {
      if (error.osError?.errorCode == 2) return null;
      rethrow;
    } finally {
      if (!transferred) await lease.close();
    }
  }

  Future<FlowChapterConversionArtifact?> _open(
    FlowConversionKey key,
    FlowConversionCacheLease lease,
  ) async {
    store._validateKey(key);
    final directory = store._directory(key);
    if (!await store._isDirectory(directory)) return null;
    final head = await store._read(
      File(path.join(directory.path, 'head')),
      128,
    );
    if (head == null) return null;
    final name = utf8.decode(head);
    if (!LocalFlowConversionArtifacts._snapshotName.hasMatch(name)) return null;
    final snapshot = Directory(path.join(directory.path, name));
    for (final entry in [
      snapshot,
      Directory(path.join(snapshot.path, 'chapters')),
      Directory(path.join(snapshot.path, 'resources')),
    ]) {
      if (!await store._isDirectory(entry)) return null;
    }
    final metadata = await store._read(
      File(path.join(snapshot.path, 'manifest.json')),
      LocalFlowConversionArtifacts.maxManifestBytes,
    );
    final header = await store._read(
      File(path.join(snapshot.path, 'index.json')),
      LocalFlowConversionArtifacts.maxManifestBytes,
    );
    if (metadata == null ||
        header == null ||
        !name.startsWith('${store._bundleDigest(header, metadata)}-')) {
      return null;
    }
    final source = utf8.decode(metadata);
    FlowDocumentCodec.validateJsonNesting(source);
    final decoded = jsonDecode(source) as Map<String, dynamic>;
    store._keys(decoded, {
      'version',
      'key',
      'documentDigest',
      'anchors',
      'footnotes',
      'notices',
      'unavailableResources',
      'chapterKeyPrefixes',
      'canonicalTextDigests',
      'chapterDigests',
      'resources',
      'chapterStorageVersion',
      'chapterWindows',
    });
    if (decoded['version'] != 4 ||
        decoded['chapterStorageVersion'] != 2 ||
        jsonEncode(decoded['key']) !=
            jsonEncode(LocalFlowConversionArtifacts._key(key)) ||
        decoded['documentDigest'] != sha256.convert(header).toString()) {
      return null;
    }
    final book = store._readBook(decoded, FlowDocumentCodec().decode(header));
    final index = ConvertedFlowBookIndex(
      document: book.document,
      anchors: book.anchors,
      footnotes: book.footnotes,
      chapterKeyPrefixes: book.chapterKeyPrefixes,
      canonicalTextDigests: List<String>.unmodifiable(
        (decoded['canonicalTextDigests'] as List).cast<String>(),
      ),
    );
    final result = FlowChapterConversionResult(
      index: index,
      notices: Map.unmodifiable(
        (decoded['notices'] as Map<String, dynamic>).map(
          (name, values) => MapEntry(
            name,
            List<String>.unmodifiable((values as List).cast<String>()),
          ),
        ),
      ),
      unavailableResources: Set<String>.unmodifiable(
        (decoded['unavailableResources'] as List).cast<String>(),
      ),
    );
    _validateResult(key, result);
    final digests = List<String>.unmodifiable(
      (decoded['chapterDigests'] as List).cast<String>(),
    );
    if (digests.length != index.document.chapters.length ||
        digests.any((value) => !_hash.hasMatch(value))) {
      return null;
    }
    final windowEntries = decoded['chapterWindows'] as List;
    if (windowEntries.length != digests.length) return null;
    final windows = <FlowChapterWindowIndex?>[];
    final windowDigests = <List<String>>[];
    for (final (i, entry) in windowEntries.indexed) {
      if (entry == null) {
        windows.add(null);
        windowDigests.add(const []);
        continue;
      }
      final map = entry as Map<String, dynamic>;
      store._keys(map, {'revision', 'ends', 'digests'});
      final windowIndex = FlowChapterWindowIndex(
        chapterIndex: i,
        chapterKey: index.document.chapters[i].sourceKey!,
        revision: map['revision'] as String,
        ends: (map['ends'] as List).cast<int>(),
      );
      final hashes = List<String>.unmodifiable(
        (map['digests'] as List).cast<String>(),
      );
      if (hashes.length != windowIndex.ends.length ||
          hashes.any((hash) => !_hash.hasMatch(hash)) ||
          windowIndex.characterCount !=
              index.document.chapters[i].estimatedCharacterCount) {
        return null;
      }
      windows.add(windowIndex);
      windowDigests.add(hashes);
    }
    final resources = Map<String, int>.unmodifiable(
      (decoded['resources'] as Map<String, dynamic>).cast<String, int>(),
    );
    _validateResources(resources);
    // 一次 worker 完成元数据探测，不构造正文；实际读取仍复核摘要与预算。
    if (!await _snapshotFilesWithin(snapshot.path, [
      for (final index in windows) index?.ends.length ?? 0,
    ], resources)) {
      return null;
    }
    _nativeDigests = index.document.chapters.length > 1;
    return FlowChapterConversionArtifact(
      key: key,
      result: result,
      reader: _LocalFlowChapterReader(
        lease: lease,
        releaseResources: _resourceCache.clear,
        index: index,
        windows: windows,
        readWindow: (i, w) => _readWindow(
          directory,
          snapshot,
          name,
          i,
          w,
          windows[i]!,
          windowDigests[i],
          resources,
        ),
        read: (i) => _readChapter(
          directory,
          snapshot,
          name,
          i,
          index,
          digests,
          resources,
          windows[i],
          windowDigests[i],
        ),
      ),
    );
  }

  // static 参数仅含路径、窗口数量与资源尺寸，不捕获仓储、租约或在途 Future。
  static Future<bool> _snapshotFilesWithin(
    String snapshotPath,
    List<int> windowCounts,
    Map<String, int> resources,
  ) => Isolate.run(() {
    bool within(String relative, int limit, {bool exact = false}) {
      final file = File(path.join(snapshotPath, relative));
      if (FileSystemEntity.typeSync(file.path, followLinks: false) !=
          FileSystemEntityType.file) {
        return false;
      }
      final length = file.lengthSync();
      return exact ? length == limit : length <= limit;
    }

    for (var i = 0; i < windowCounts.length; i++) {
      final count = windowCounts[i];
      if (count == 0) {
        if (!within(
          path.join('chapters', '$i.json'),
          FlowDocumentCodec.maxFileBytes,
        )) {
          return false;
        }
      } else {
        for (var w = 0; w < count; w++) {
          if (!within(
            path.join('chapters', '$i-$w.json'),
            FlowDocumentCodec.maxFileBytes,
          )) {
            return false;
          }
        }
      }
    }
    for (final entry in resources.entries) {
      if (!within(
        path.join('resources', entry.key),
        entry.value,
        exact: true,
      )) {
        return false;
      }
    }
    return true;
  });

  Future<FlowChapter> _readChapter(
    Directory directory,
    Directory snapshot,
    String name,
    int i,
    ConvertedFlowBookIndex index,
    List<String> digests,
    Map<String, int> resources,
    FlowChapterWindowIndex? windows,
    List<String> windowDigests,
  ) async {
    try {
      final FlowChapter chapter;
      if (windows == null) {
        chapter = await _readPart(
          directory,
          snapshot,
          '$i.json',
          digests[i],
          resources,
        );
      } else {
        final parts = <FlowChapter>[];
        for (var w = 0; w < windows.ends.length; w++) {
          parts.add(
            (await _readWindow(
              directory,
              snapshot,
              name,
              i,
              w,
              windows,
              windowDigests,
              resources,
            )).content,
          );
        }
        final first = parts.first;
        chapter = FlowChapter(
          index: i,
          title: first.title,
          sourceKey: first.sourceKey,
          text: parts.map((p) => p.text).join('\n'),
          blocks: List.unmodifiable(parts.expand((p) => p.blocks)),
          embeddedFonts: first.embeddedFonts,
          layoutFeatures: first.layoutFeatures,
          hasMixedImages: first.hasMixedImages,
          requiresSpatialLayout: first.requiresSpatialLayout,
        );
      }
      // 全章修订与正文摘要共用同一次规范化，避免长章再分配一份完整文本。
      final textIndex = FlowTextIndex(chapter);
      if (windows != null && textIndex.revision != windows.revision) {
        throw const FormatException('Invalid full chapter window revision');
      }
      final header = index.document.chapters[i];
      final text = textIndex.text;
      if (chapter.index != i ||
          chapter.sourceKey != header.sourceKey ||
          chapter.title != header.title ||
          text.length != header.estimatedCharacterCount ||
          readerSha256(nativeEligible: _nativeDigests && text.length >= 4096)
                  .convert(utf8.encode(text))
                  .toString() !=
              index.canonicalTextDigests[i] ||
          chapter.hasMixedImages != header.hasMixedImages ||
          chapter.requiresSpatialLayout != header.requiresSpatialLayout ||
          chapter.layoutFeatures.length != header.layoutFeatures.length ||
          !chapter.layoutFeatures.containsAll(header.layoutFeatures)) {
        throw const FormatException('Invalid chapter snapshot identity');
      }
      return chapter;
    } on FormatException {
      await _invalidate(directory, name);
      rethrow;
    } on FileSystemException catch (error) {
      if (error.osError?.errorCode == 2) await _invalidate(directory, name);
      rethrow;
    }
  }

  Future<FlowChapter> _readPart(
    Directory directory,
    Directory snapshot,
    String file,
    String digest,
    Map<String, int> resources,
  ) async {
    if (_snapshotLogger.isLoggable(Level.FINEST)) {
      _snapshotLogger.finest('EPUB snapshot $file read started.');
    }
    final bytes = await readFlowSnapshotFile(
      path.join(snapshot.path, 'chapters', file),
      directories: [
        root.path,
        directory.path,
        snapshot.path,
        path.join(snapshot.path, 'chapters'),
        path.join(snapshot.path, 'resources'),
      ],
      maxBytes: FlowDocumentCodec.maxFileBytes,
    );
    if (bytes == null ||
        readerSha256(nativeEligible: _nativeDigests && bytes.length >= 8192)
                .convert(bytes)
                .toString() !=
            digest) {
      throw const FormatException('Invalid chapter snapshot digest');
    }
    if (_snapshotLogger.isLoggable(Level.FINEST)) {
      _snapshotLogger.finest('EPUB snapshot $file bytes verified.');
    }
    final chapter = await FlowDocumentCodec().decodeChapterParts(
      bytes,
      resourceCache: _resourceCache,
      readResource: (hash, remaining) async {
        final length = resources[hash];
        if (length == null || length > remaining) {
          throw const FormatException('Invalid snapshot resource reference');
        }
        final resource = await store._read(
          File(path.join(snapshot.path, 'resources', hash)),
          length,
        );
        if (resource == null || resource.length != length) {
          throw const FormatException('Missing snapshot resource');
        }
        return resource;
      },
    );
    if (_snapshotLogger.isLoggable(Level.FINEST)) {
      _snapshotLogger.finest('EPUB snapshot $file decoded.');
    }
    return chapter;
  }

  Future<FlowChapterWindow> _readWindow(
    Directory directory,
    Directory snapshot,
    String name,
    int i,
    int w,
    FlowChapterWindowIndex windows,
    List<String> digests,
    Map<String, int> resources,
  ) async {
    try {
      final chapter = await _readPart(
        directory,
        snapshot,
        '$i-$w.json',
        digests[w],
        resources,
      );
      if (chapter.index != i ||
          chapter.sourceKey != windows.chapterKey ||
          FlowTextIndex(chapter).text.length !=
              windows.ends[w] - windows.start(w)) {
        throw const FormatException('Invalid chapter window identity');
      }
      return FlowChapterWindow(index: windows, window: w, content: chapter);
    } on FormatException {
      await _invalidate(directory, name);
      rethrow;
    } on FileSystemException catch (error) {
      if (error.osError?.errorCode == 2) await _invalidate(directory, name);
      rethrow;
    }
  }

  Future<void> _invalidate(Directory directory, String name) async {
    // 只撤销仍指向损坏快照的 head，不影响同时发布的新快照及其他已打开句柄。
    await FlowConversionCacheGuard(root).use(() async {
      final head = File(path.join(directory.path, 'head'));
      final current = await store._read(head, 128);
      if (current != null && utf8.decode(current) == name) await head.delete();
    });
  }

  Future<void> publish(
    FlowConversionKey key, {
    required Future<FlowChapterConversionResult> Function(
      Future<void> Function(FlowChapter),
    )
    produce,
    Future<void> Function()? beforePublish,
    bool Function()? isCancelled,
  }) async {
    store._validateKey(key);
    final type = await FileSystemEntity.type(root.path, followLinks: false);
    if (type != FileSystemEntityType.notFound &&
        type != FileSystemEntityType.directory) {
      throw const FormatException('Invalid conversion directory');
    }
    await root.create(recursive: true);
    await FlowConversionCacheGuard(root).use(() async {
      void check() {
        if (isCancelled?.call() == true) throw const FlowConversionCancelled();
      }

      check();
      final directory = store._directory(key);
      final type = await FileSystemEntity.type(
        directory.path,
        followLinks: false,
      );
      if (type != FileSystemEntityType.notFound &&
          type != FileSystemEntityType.directory) {
        throw const FormatException('Invalid conversion directory');
      }
      await directory.create(recursive: true);
      final stage = await directory.createTemp('.stage-');
      Directory? promoted;
      File? pendingHead;
      var published = false;
      try {
        await Directory(path.join(stage.path, 'chapters')).create();
        await Directory(path.join(stage.path, 'resources')).create();
        final digests = <String>[];
        final chapterWindows = <Map<String, Object>?>[];
        final canonical =
            <({String? key, String title, int characters, String digest})>[];
        final resources = <String, int>{};
        var writing = false;
        var accepting = true;
        Future<void>? pendingWrite;
        Object? writeError;
        StackTrace? writeStack;
        late FlowChapterConversionResult result;
        var unfinished = false;
        try {
          result = await produce((chapter) {
            check();
            if (!accepting || writing || chapter.index != digests.length) {
              throw const FormatException('Invalid chapter output order');
            }
            final operation = () async {
              writing = true;
              try {
                final windows = partitionFlowChapter(chapter);
                final pieces = windows.isEmpty
                    ? [chapter]
                    : [for (final w in windows) w.content];
                final hashes = <String>[];
                for (final (w, piece) in pieces.indexed) {
                  if (_snapshotLogger.isLoggable(Level.FINEST)) {
                    _snapshotLogger.finest(
                      'EPUB output ${chapter.index}-$w encode started.',
                    );
                  }
                  final parts = await _encodeChapter(piece);
                  if (_snapshotLogger.isLoggable(Level.FINEST)) {
                    _snapshotLogger.finest(
                      'EPUB output ${chapter.index}-$w encode finished.',
                    );
                  }
                  check();
                  for (final entry in parts.resources.entries) {
                    if (!resources.containsKey(entry.key)) {
                      resources[entry.key] = entry.value.length;
                      _validateResources(resources);
                      await store._write(
                        File(path.join(stage.path, 'resources', entry.key)),
                        entry.value,
                      );
                      check();
                    }
                  }
                  final file = windows.isEmpty
                      ? '${chapter.index}.json'
                      : '${chapter.index}-$w.json';
                  if (_snapshotLogger.isLoggable(Level.FINEST)) {
                    _snapshotLogger.finest(
                      'EPUB output ${chapter.index}-$w write started.',
                    );
                  }
                  await store._write(
                    File(path.join(stage.path, 'chapters', file)),
                    parts.chapterBytes,
                  );
                  if (_snapshotLogger.isLoggable(Level.FINEST)) {
                    _snapshotLogger.finest(
                      'EPUB output ${chapter.index}-$w write finished.',
                    );
                  }
                  check();
                  hashes.add(sha256.convert(parts.chapterBytes).toString());
                }
                final text = FlowTextIndex(chapter).text;
                digests.add(hashes.first);
                chapterWindows.add(
                  windows.isEmpty
                      ? null
                      : {
                          'revision': windows.first.index.revision,
                          'ends': windows.first.index.ends,
                          'digests': hashes,
                        },
                );
                canonical.add((
                  key: chapter.sourceKey,
                  title: chapter.title,
                  characters: text.length,
                  digest: sha256.convert(utf8.encode(text)).toString(),
                ));
              } finally {
                writing = false;
              }
            }();
            // 同时保留失败和排空信号；生产者意外漏 await 或中途失败也不让写入越过清理。
            pendingWrite = operation.then<void>(
              (_) {},
              onError: (Object error, StackTrace stack) {
                writeError ??= error;
                writeStack ??= stack;
              },
            );
            return operation;
          });
          unfinished = writing;
        } finally {
          accepting = false;
          await pendingWrite;
        }
        if (writeError != null) {
          Error.throwWithStackTrace(writeError!, writeStack!);
        }
        if (unfinished) {
          throw const FormatException('Chapter producer did not await output');
        }
        check();
        _validateResult(key, result);
        final index = result.index;
        if (canonical.length != index.document.chapters.length) {
          throw const FormatException('Incomplete chapter snapshot');
        }
        for (var i = 0; i < canonical.length; i++) {
          final header = index.document.chapters[i];
          if (header.sourceKey != canonical[i].key ||
              header.title != canonical[i].title ||
              header.estimatedCharacterCount != canonical[i].characters ||
              index.canonicalTextDigests[i] != canonical[i].digest) {
            throw const FormatException('Invalid chapter producer index');
          }
        }
        final header = FlowDocumentCodec().encode(index.document);
        if (header.length > LocalFlowConversionArtifacts.maxManifestBytes) {
          throw const FormatException('Chapter index budget exceeded');
        }
        final artifact = FlowConversionArtifact(
          key: key,
          book: _book(index),
          notices: result.notices,
          unavailableResources: result.unavailableResources,
        );
        final decoded = jsonDecode(
          utf8.decode(
            store._manifest(artifact, sha256.convert(header).toString()),
          ),
        ) as Map<String, dynamic>;
        decoded.addAll({
          'version': 4,
          // 分章／窗口布局版本；各章节文件独立携带外置编码版本。
          'chapterStorageVersion': 2,
          'chapterWindows': chapterWindows,
          'canonicalTextDigests': index.canonicalTextDigests,
          'chapterDigests': digests,
          'resources': resources,
        });
        final metadata = Uint8List.fromList(utf8.encode(jsonEncode(decoded)));
        if (metadata.length > LocalFlowConversionArtifacts.maxManifestBytes) {
          throw const FormatException('Chapter metadata budget exceeded');
        }
        FlowDocumentCodec.validateJsonNesting(utf8.decode(metadata));
        await store._write(File(path.join(stage.path, 'index.json')), header);
        await store._write(
          File(path.join(stage.path, 'manifest.json')),
          metadata,
        );
        check();
        await beforePublish?.call();
        check();
        final suffix = path.basename(stage.path).substring('.stage-'.length);
        final name = '${store._bundleDigest(header, metadata)}-$suffix';
        promoted = await stage.rename(path.join(directory.path, name));
        check();
        pendingHead = File(path.join(directory.path, '.head-$suffix'));
        await store._write(pendingHead, Uint8List.fromList(utf8.encode(name)));
        check();
        await pendingHead.rename(path.join(directory.path, 'head'));
        published = true;
      } finally {
        if (await stage.exists()) await stage.delete(recursive: true);
        if (pendingHead != null && await pendingHead.exists()) {
          await pendingHead.delete();
        }
        if (!published && promoted != null && await promoted.exists()) {
          await promoted.delete(recursive: true);
        }
      }
    });
  }

  // 独立作用域只捕获章节，避免嵌套闭包携带发布 Future、仓储及租约。
  static Future<FlowChapterParts> _encodeChapter(FlowChapter chapter) =>
      Isolate.run(
        () => FlowDocumentCodec().encodeChapterParts(
          chapter,
          compact: true,
          deriveChapterText: true,
          shareShapeStyles: true,
        ),
      );

  ConvertedFlowBook _book(ConvertedFlowBookIndex index) => ConvertedFlowBook(
    document: index.document,
    anchors: index.anchors,
    footnotes: index.footnotes,
    chapterKeyPrefixes: index.chapterKeyPrefixes,
  );

  void _validateResult(
    FlowConversionKey key,
    FlowChapterConversionResult result,
  ) {
    final index = result.index;
    final chapters = index.document.chapters;
    if (chapters.isEmpty ||
        index.canonicalTextDigests.length != chapters.length ||
        index.canonicalTextDigests.any((value) => !_hash.hasMatch(value))) {
      throw const FormatException('Invalid chapter index digests');
    }
    for (final (i, chapter) in chapters.indexed) {
      if (chapter.index != i ||
          chapter.sourceKey?.isNotEmpty != true ||
          chapter.estimatedCharacterCount == null ||
          chapter.estimatedCharacterCount! < 0 ||
          chapter.text.isNotEmpty ||
          chapter.blocks.isNotEmpty ||
          chapter.inlines.isNotEmpty ||
          chapter.embeddedFonts.isNotEmpty ||
          chapter.transitionalHtml != null) {
        throw const FormatException('Invalid chapter header');
      }
    }
    store._validateArtifact(
      FlowConversionArtifact(key: key, book: _book(index)),
      headerOnly: true,
    );
  }

  void _validateResources(Map<String, int> resources) {
    if (resources.length > FlowDocumentCodec.maxResources ||
        resources.entries.any(
          (entry) => !_hash.hasMatch(entry.key) || entry.value < 0,
        ) ||
        resources.values.fold<int>(0, (total, length) => total + length) >
            FlowDocumentCodec.maxResourceBytes) {
      throw const FormatException('Chapter snapshot resource budget exceeded');
    }
  }
}

class _LocalFlowChapterReader
    implements FlowChapterReader, FlowChapterWindowReader {
  _LocalFlowChapterReader({
    required this.lease,
    required this.releaseResources,
    required this.index,
    required this.read,
    required this.windows,
    required this.readWindow,
  });
  final FlowConversionCacheLease lease;
  final void Function() releaseResources;
  final ConvertedFlowBookIndex index;
  final Future<FlowChapter> Function(int) read;
  final List<FlowChapterWindowIndex?> windows;
  final Future<FlowChapterWindow> Function(int, int) readWindow;
  final _windowCache = <(int, int), FlowChapterWindow>{};
  final _windowPending = <(int, int), Future<FlowChapterWindow>>{};

  @override
  FlowChapterWindowIndex? chapterWindows(int chapter) {
    if (_closed) throw StateError('Chapter snapshot is closed');
    return windows[chapter];
  }

  @override
  Future<FlowChapterWindow> loadWindow(int chapter, int window) {
    if (_closed) return Future.error(StateError('Chapter snapshot is closed'));
    final index = windows[chapter];
    if (index == null || window < 0 || window >= index.ends.length) {
      return Future.error(RangeError.value(window));
    }
    final key = (chapter, window);
    final cached = _windowCache.remove(key);
    if (cached != null) {
      _windowCache[key] = cached;
      return Future.value(cached);
    }
    return _windowPending.putIfAbsent(
      key,
      () => lease
          .run(() => readWindow(chapter, window))
          .then((value) {
            if (!_closed) {
              _windowCache[key] = value;
              while (_windowCache.length > 3) {
                _windowCache.remove(_windowCache.keys.first);
              }
            }
            return value;
          })
          .whenComplete(() {
            _windowPending.remove(key);
          }),
    );
  }

  final _cache = <int, FlowChapter>{};
  final _pending = <int, Future<FlowChapter>>{};
  var _closed = false;
  Future<void>? _closing;

  @override
  Future<FlowChapter> loadChapter(int i) {
    if (_closed) return Future.error(StateError('Chapter snapshot is closed'));
    if (i < 0 || i >= index.document.chapters.length) {
      return Future.error(RangeError.index(i, index.document.chapters));
    }
    final cached = _cache.remove(i);
    if (cached != null) {
      _cache[i] = cached;
      return Future.value(cached);
    }
    return _pending.putIfAbsent(
      i,
      () => lease
          .run(() => read(i))
          .then((chapter) {
            if (!_closed && windows[i] == null) {
              _cache[i] = chapter;
              while (_cache.length > 2) {
                _cache.remove(_cache.keys.first);
              }
            }
            return chapter;
          })
          .whenComplete(() {
            _pending.remove(i);
          }),
    );
  }

  @override
  Future<void> close() {
    _closed = true;
    _cache.clear();
    _windowCache.clear();
    return _closing ??= lease.close().whenComplete(releaseResources);
  }
}
