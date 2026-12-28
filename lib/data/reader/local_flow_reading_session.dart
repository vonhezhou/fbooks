import 'package:crypto/crypto.dart';
import 'package:archive/archive_io.dart';
import 'package:fbooks/data/reader/epub_source_snapshots.dart';
import 'package:fbooks/data/reader/epub_media_overlays.dart';
import 'package:fbooks/domain/audio/media_overlay.dart';

import 'dart:async';

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:fbooks/data/reader/epub_resource_path.dart';
import 'package:fbooks/data/reader/local_svg_image.dart';
import 'package:fbooks/application/reader/flow_formula_codec.dart';
import 'package:fbooks/data/reader/mathml_formula.dart';
import 'package:fbooks/data/reader/packaged_flow_reading_session.dart';
import 'package:fbooks/data/reader/epub_style_resolver.dart';
import 'package:fbooks/data/fonts/runtime_font_loader.dart';

import 'package:fbooks/application/reader/flow_link_resolver.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:epub_pro/epub_pro.dart';
import 'package:fbooks/data/reader/epub_book_opener.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:fbooks/data/reader/epub_reading_direction.dart';
import 'package:fbooks/data/reader/epub_layout_features.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;
import 'package:logging/logging.dart';
import 'package:path/path.dart' as path;

final _logger = Logger('reader.flow');

class LocalFlowReadingSessionFactory implements FlowReadingSessionFactory {
  LocalFlowReadingSessionFactory({
    Future<void> Function(FlowEmbeddedFont)? registerFont,
    EpubSourceSnapshots? sourceSnapshots,
  }) : _registerFont = registerFont ?? _loadFont,
       sourceSnapshots = sourceSnapshots ?? EpubSourceSnapshots.temporary();
  final EpubSourceSnapshots sourceSnapshots;
  final Future<void> Function(FlowEmbeddedFont) _registerFont;
  static Future<void> _loadFont(FlowEmbeddedFont font) =>
      loadRuntimeFont(font.family, font.faces);

  @override
  Future<FlowReadingSession> open(Publication publication) async {
    if (publication.format != PublicationFormat.markdown &&
        publication.format != PublicationFormat.html &&
        publication.format != PublicationFormat.fb2 &&
        publication.format != PublicationFormat.mobi &&
        publication.format != PublicationFormat.epub &&
        publication.format != PublicationFormat.text) {
      throw UnsupportedError(
        '${publication.format.name} is not reflowable text',
      );
    }

    final asset = publication.assets
        .where((asset) => asset.kind.isReadableLocalFile)
        .firstOrNull;
    if (asset == null || asset.location.scheme != 'file') {
      throw UnsupportedError('A local text asset is required');
    }

    final filePath = asset.location.toFilePath();
    final file = File(filePath);
    if (!await file.exists()) {
      throw FileSystemException('The imported file no longer exists', filePath);
    }

    return switch (publication.format) {
      PublicationFormat.mobi ||
      PublicationFormat.fb2 ||
      PublicationFormat.markdown ||
      PublicationFormat.html => await PackagedFlowReadingSession.open(
        format: publication.format,
        publicationId: publication.id,
        filePath: filePath,
        registerFont: _registerFont,
      ),
      PublicationFormat.epub => await _openEpub(publication.id, filePath),
      PublicationFormat.text => await _openText(publication, filePath),
      _ => throw UnimplementedError(),
    };
  }

  Future<FlowReadingSession> _openText(
    Publication publication,
    String filePath,
  ) async {
    final input = await Isolate.run(() async {
      final bytes = await File(filePath).readAsBytes();
      return (
        text: utf8.decode(bytes),
        digest: sha256.convert(bytes).toString(),
      );
    });
    return _LocalFlowReadingSession(
      FlowDocument(
        publicationId: publication.id,
        chapters: [
          FlowChapter(
            index: 0,
            sourceKey: 'text:body',
            title: publication.title,
            text: input.text,
          ),
        ],
      ),
      AnnotationSourceIdentity(scope: 'original-file', sha256: input.digest),
    );
  }

  Future<FlowReadingSession> _openEpub(
    String publicationId,
    String filePath,
  ) async {
    final opened = await _EpubWorkerClient.open(
      publicationId,
      filePath,
      sourceSnapshots,
    );
    _logger.info('EPUB reader session opened.');
    return _LazyEpubFlowReadingSession(
      document: opened.index.document,
      chapters: opened.index.chapters,
      hasMediaOverlay: opened.index.hasMediaOverlay,
      worker: opened.worker,
      registerFont: _registerFont,
    );
  }
}

class _EpubDocumentIndex {
  const _EpubDocumentIndex({
    required this.document,
    required this.chapters,
    required this.hasMediaOverlay,
  });

  final FlowDocument document;
  final List<_EpubChapterReference> chapters;
  final bool hasMediaOverlay;
}

class _EpubChapterReference {
  const _EpubChapterReference({required this.index, required this.title});

  final int index;
  final String title;
}

class _OpenedEpubWorker {
  const _OpenedEpubWorker({required this.worker, required this.index});

  final _EpubWorkerClient worker;
  final _EpubDocumentIndex index;
}

class _LazyEpubFlowReadingSession
    implements
        FlowReadingSession,
        FlowFixedLayoutSource,
        FlowAnnotationEvidenceReadingSession,
        FlowSearchReadingSession,
        FlowLinkReadingSession,
        FlowAnchorReadingSession,
        FlowMediaOverlayReadingSession {
  _LazyEpubFlowReadingSession({
    required this.document,
    required this.chapters,
    required this.worker,
    required this.registerFont,
    required this.hasMediaOverlay,
  });

  @override
  final FlowDocument document;
  final List<_EpubChapterReference> chapters;
  final _EpubWorkerClient worker;
  @override
  String get sourceDigest => worker._snapshot.digest;
  @override
  AnnotationSourceIdentity? get annotationSourceIdentity => _closed
      ? null
      : AnnotationSourceIdentity(scope: 'original-file', sha256: sourceDigest);
  @override
  final bool hasMediaOverlay;
  final Future<void> Function(FlowEmbeddedFont) registerFont;
  @override
  Future<String?> loadFixedLayoutHtml(int index, {bool vertical = false}) {
    if (_closed) throw StateError('The EPUB reader session is closed');
    return worker.loadFixedLayoutHtml(index, vertical: vertical);
  }

  @override
  Future<FixedSpreadPartner?> fixedSpreadPartner(int index) {
    if (_closed) throw StateError('The EPUB reader session is closed');
    return worker.fixedSpreadPartner(index);
  }

  final _chapterCache = <int, FlowChapter>{};
  final _pendingChapters = <int, Future<FlowChapter>>{};
  final _fonts = <String, Future<FlowEmbeddedFont>>{};
  var _closed = false;

  @override
  Future<FlowChapter> loadChapter(int index) {
    if (_closed) {
      throw StateError('The EPUB reader session is closed');
    }
    if (index < 0 || index >= chapters.length) {
      throw RangeError.index(index, chapters, 'index');
    }
    final cached = _chapterCache.remove(index);
    if (cached != null) {
      _chapterCache[index] = cached;
      return Future.value(cached);
    }
    // 在途请求独立合并，不随已完成正文的淘汰重复读取。
    return _pendingChapters.putIfAbsent(index, () async {
      try {
        final chapter = await worker.loadChapter(index);
        final fonts = <FlowEmbeddedFont>[];
        for (final font in chapter.embeddedFonts) {
          if (_closed) {
            fonts.add(font);
            continue;
          }
          fonts.add(
            await _fonts.putIfAbsent(font.family, () async {
              try {
                await registerFont(font);
              } catch (_) {
                _logger.warning(
                  'EPUB embedded font unavailable; using font fallback.',
                );
              }
              return font;
            }),
          );
        }
        // 多章共用同一字体字节，避免章节缓存重复持有传入的完整字体副本。
        final loaded = FlowChapter(
          index: chapter.index,
          title: chapter.title,
          text: chapter.text,
          inlines: chapter.inlines,
          blocks: chapter.blocks,
          sourceKey: chapter.sourceKey,
          estimatedCharacterCount: chapter.estimatedCharacterCount,
          transitionalHtml: chapter.transitionalHtml,
          layoutFeatures: chapter.layoutFeatures,
          embeddedFonts: List.unmodifiable(fonts),
          hasMixedImages: chapter.hasMixedImages,
          requiresSpatialLayout: chapter.requiresSpatialLayout,
        );
        if (!_closed) {
          _chapterCache[index] = loaded;
          while (_chapterCache.length > 2) {
            _chapterCache.remove(_chapterCache.keys.first);
          }
        }
        return loaded;
      } finally {
        _pendingChapters.remove(index);
      }
    });
  }

  @override
  Future<FlowChapter> loadSearchChapter(int index) {
    if (_closed) throw StateError('The EPUB reader session is closed');
    return worker.loadChapter(index, textOnly: true);
  }

  @override
  Future<FlowLinkContent?> loadLinkContent(FlowLinkTarget target) {
    if (_closed) throw StateError('The EPUB reader session is closed');
    return worker.loadLinkContent(target);
  }

  @override
  Future<Map<String, int>> loadUniqueAnchors(int chapterIndex) {
    if (_closed) throw StateError('The EPUB reader session is closed');
    return worker.loadUniqueAnchors(chapterIndex);
  }

  @override
  Future<bool> isMediaOverlayCurrent() => worker.isMediaOverlayCurrent();

  @override
  Future<MediaOverlayPlan?> loadMediaOverlay() => worker.loadMediaOverlay();

  @override
  Future<Uri> prepareOverlayAudio(String resource, Uri cacheRoot) =>
      worker.prepareOverlayAudio(resource, cacheRoot);

  Future<void>? _closing;
  @override
  Future<void> close() {
    _closed = true;
    _chapterCache.clear();
    _fonts.clear();
    return _closing ??= worker.close();
  }
}

class _EpubWorkerClient {
  _EpubWorkerClient(this._isolate, this._events, this._snapshot) {
    _events.listen(_event);
  }

  final Isolate _isolate;
  final ReceivePort _events;
  final EpubSourceSnapshot _snapshot;
  final _ready = Completer<SendPort>();
  final _exited = Completer<void>();
  final _pending = <int, Completer<Object?>>{};
  SendPort? _commandPort;
  var _nextId = 0;
  var _closed = false;
  Future<void>? _closing;
  late Future<void> _release;
  Object? _releaseError;
  StackTrace? _releaseStack;

  void _event(Object? event) {
    if (event is SendPort) {
      _commandPort = event;
      _ready.complete(event);
    } else if (event is (int, Object?)) {
      _pending.remove(event.$1)?.complete(event.$2);
    } else if (event == null) {
      // 结果和退出共用端口，处理所有已发送的应答后才释放输入。
      _closed = true;
      final error = StateError('The EPUB worker exited without a response');
      if (!_ready.isCompleted) _ready.completeError(error);
      for (final request in _pending.values) {
        request.completeError(error);
      }
      _pending.clear();
      _release = _snapshot.close().then<void>(
        (_) {},
        onError: (Object error, StackTrace stack) {
          _releaseError = error;
          _releaseStack = stack;
        },
      );
      _exited.complete();
      _events.close();
    }
  }

  static Future<_OpenedEpubWorker> open(
    String publicationId,
    String filePath,
    EpubSourceSnapshots snapshots,
  ) async {
    // 兼容阅读既有输入范围不因正式转换的 64 MiB 预算收窄。
    _logger.fine('EPUB legacy input snapshot opening.');
    final snapshot = await snapshots.open(
      File(filePath),
      maxArchiveBytes: null,
    );
    _logger.fine('EPUB legacy input snapshot ready.');
    final events = ReceivePort();
    _EpubWorkerClient? worker;
    try {
      final isolate = await Isolate.spawn<SendPort>(
        _runEpubWorker,
        events.sendPort,
        onExit: events.sendPort,
        onError: events.sendPort,
        debugName: 'epub-reader',
      );
      worker = _EpubWorkerClient(isolate, events, snapshot);
      await worker._ready.future;
      _logger.fine('EPUB legacy worker ready.');
      final index = await worker._request<_EpubDocumentIndex>(
        _OpenEpubWorkerRequest(
          publicationId: publicationId,
          filePath: filePath,
          inputPath: snapshot.file.path,
          digest: snapshot.digest,
        ),
      );
      _logger.fine('EPUB legacy document index ready.');
      return _OpenedEpubWorker(worker: worker, index: index);
    } catch (_) {
      if (worker != null) {
        await worker.close();
      } else {
        events.close();
        await snapshot.close();
      }
      rethrow;
    }
  }

  Future<FixedSpreadPartner?> fixedSpreadPartner(int index) =>
      _request<FixedSpreadPartner?>(_FixedSpreadRequest(index));

  Future<String?> loadFixedLayoutHtml(int index, {bool vertical = false}) =>
      _request<String?>(_LoadFixedLayoutRequest(index, vertical));

  Future<FlowChapter> loadChapter(int index, {bool textOnly = false}) =>
      _request<FlowChapter>(
        _LoadEpubChapterWorkerRequest(index, textOnly: textOnly),
      );

  Future<FlowLinkContent?> loadLinkContent(FlowLinkTarget target) =>
      _request<FlowLinkContent?>(_LoadEpubLinkWorkerRequest(target));

  Future<Map<String, int>> loadUniqueAnchors(int index) =>
      _request<Map<String, int>>(_LoadEpubAnchorsWorkerRequest(index));

  Future<bool> isMediaOverlayCurrent() =>
      _request<bool>(const _CheckOverlayRevisionWorkerRequest());
  Future<MediaOverlayPlan?> loadMediaOverlay() =>
      _request<MediaOverlayPlan?>(const _LoadMediaOverlayWorkerRequest());
  Future<Uri> prepareOverlayAudio(String resource, Uri cacheRoot) =>
      _request<Uri>(_PrepareOverlayAudioWorkerRequest(resource, cacheRoot));

  Future<void> close() => _closing ??= _close();

  Future<void> _close() async {
    _closed = true;
    try {
      if (!_exited.isCompleted) {
        await _request<Object?>(const _CloseEpubWorkerRequest(), closing: true);
      }
    } finally {
      _isolate.kill(priority: Isolate.beforeNextEvent);
      await _exited.future;
      await _release;
      if (_releaseError != null) {
        Error.throwWithStackTrace(_releaseError!, _releaseStack!);
      }
    }
  }

  Future<T> _request<T>(
    _EpubWorkerRequest request, {
    bool closing = false,
  }) async {
    if (_closed && !closing) throw StateError('The EPUB worker is closed');
    final id = _nextId++;
    final response = Completer<Object?>();
    _pending[id] = response;
    _commandPort!.send(_EpubWorkerCommand(request, _events.sendPort, id));
    return switch (await response.future) {
      _EpubWorkerSuccess(:final value) => value as T,
      _EpubWorkerFailure(:final error) => _workerFailure(error),
      _ => throw StateError('The EPUB worker returned an invalid response'),
    };
  }

  T _workerFailure<T>(FormatException error) {
    _logger.severe(
      'EPUB worker request failed: errorType=${error.runtimeType}.',
    );
    throw error;
  }
}

sealed class _EpubWorkerRequest {
  const _EpubWorkerRequest();
}

class _OpenEpubWorkerRequest extends _EpubWorkerRequest {
  const _OpenEpubWorkerRequest({
    required this.publicationId,
    required this.filePath,
    required this.inputPath,
    required this.digest,
  });

  final String publicationId;
  final String filePath;
  final String inputPath;
  final String digest;
}

class _FixedSpreadRequest extends _EpubWorkerRequest {
  const _FixedSpreadRequest(this.index);
  final int index;
}

class _LoadFixedLayoutRequest extends _EpubWorkerRequest {
  const _LoadFixedLayoutRequest(this.index, this.vertical);
  final bool vertical;
  final int index;
}

class _LoadEpubChapterWorkerRequest extends _EpubWorkerRequest {
  const _LoadEpubChapterWorkerRequest(this.index, {this.textOnly = false});

  final bool textOnly;

  final int index;
}

class _LoadEpubLinkWorkerRequest extends _EpubWorkerRequest {
  const _LoadEpubLinkWorkerRequest(this.target);
  final FlowLinkTarget target;
}

class _LoadEpubAnchorsWorkerRequest extends _EpubWorkerRequest {
  const _LoadEpubAnchorsWorkerRequest(this.index);
  final int index;
}

class _CheckOverlayRevisionWorkerRequest extends _EpubWorkerRequest {
  const _CheckOverlayRevisionWorkerRequest();
}

class _LoadMediaOverlayWorkerRequest extends _EpubWorkerRequest {
  const _LoadMediaOverlayWorkerRequest();
}

class _PrepareOverlayAudioWorkerRequest extends _EpubWorkerRequest {
  const _PrepareOverlayAudioWorkerRequest(this.resource, this.cacheRoot);
  final String resource;
  final Uri cacheRoot;
}

class _CloseEpubWorkerRequest extends _EpubWorkerRequest {
  const _CloseEpubWorkerRequest();
}

class _EpubWorkerCommand {
  const _EpubWorkerCommand(this.request, this.responsePort, this.id);

  final _EpubWorkerRequest request;
  final SendPort responsePort;
  final int id;
  void respond(Object? response) => responsePort.send((id, response));
}

class _EpubWorkerSuccess {
  const _EpubWorkerSuccess(this.value);

  final Object? value;
}

class _EpubWorkerFailure {
  const _EpubWorkerFailure(this.error);

  final FormatException error;
}

Future<void> _runEpubWorker(SendPort controlPort) async {
  final commands = ReceivePort();
  controlPort.send(commands.sendPort);
  EpubBookRef? book;
  InputFileStream? input;
  Archive? archive;
  var chapters = const <EpubChapterRef>[];
  String? packageRevision;
  String? openedFilePath;
  MediaOverlayPlan? overlayPlan;
  dom.Document? pendingAnchorDocument;
  int? pendingAnchorIndex;
  var pendingAnchorsEmpty = false;
  try {
    await for (final command in commands) {
      if (command is! _EpubWorkerCommand) {
        continue;
      }
      final request = command.request;
      final anchorDocument =
          request is _LoadEpubAnchorsWorkerRequest &&
              request.index == pendingAnchorIndex
          ? pendingAnchorDocument
          : null;
      final anchorsEmpty =
          request is _LoadEpubAnchorsWorkerRequest &&
          request.index == pendingAnchorIndex &&
          pendingAnchorsEmpty;
      // 只供紧接着的同章锚点请求消费；任何其他命令都会释放这个私有副本。
      pendingAnchorDocument = null;
      pendingAnchorIndex = null;
      pendingAnchorsEmpty = false;
      try {
        switch (request) {
          case _OpenEpubWorkerRequest(
            :final publicationId,
            :final filePath,
            :final inputPath,
            :final digest,
          ):
            openedFilePath = filePath;
            packageRevision = digest;
            input = InputFileStream(inputPath);
            archive = ZipDecoder().decodeStream(input);
            book = await openEpubArchive(archive);
            chapters = _flattenChapters(book.getChapters()).toList();
            if (book.schema!.navigation == null) {
              final opened = book;
              chapters.removeWhere(
                (chapter) => !hasEpubChapter(opened, chapter.contentFileName),
              );
            }
            if (chapters.isEmpty) {
              throw FormatException(
                'The EPUB contains no readable spine content',
              );
            }
            command.respond(
              _EpubWorkerSuccess(
                _buildEpubDocumentIndex(
                  publicationId,
                  chapters,
                  epubReadingDirection(book),
                  book.schema?.package?.manifest?.items.any(
                        (item) => item.mediaOverlay?.isNotEmpty == true,
                      ) ??
                      false,
                ),
              ),
            );
          case _FixedSpreadRequest(:final index):
            final package = readEpubPackageXml(book!);
            command.respond(
              _EpubWorkerSuccess(
                package == null
                    ? null
                    : epubFixedSpreadPartner(
                        package,
                        chapters.map((c) => c.contentFileName).toList(),
                        index,
                      ),
              ),
            );
          case _LoadFixedLayoutRequest(:final index, :final vertical):
            command.respond(
              _EpubWorkerSuccess(
                await _fixedPageMarkup(book!, chapters[index], vertical),
              ),
            );
          case _LoadEpubChapterWorkerRequest(:final index, :final textOnly):
            final openedBook = book;
            if (openedBook == null) {
              throw StateError('The EPUB worker has not opened a publication');
            }
            if (index < 0 || index >= chapters.length) {
              throw RangeError.index(index, chapters, 'index');
            }
            dom.Document? sourceDocument;
            if (textOnly) {
              final markup = await chapters[index].readHtmlContent();
              sourceDocument = html.parse(markup);
              if (!_hasEpubAnchorCandidates(sourceDocument)) {
                // 原始树没有候选时，后续清洗只会删除／复制已有id，不会生成锚点。
                pendingAnchorsEmpty = true;
                pendingAnchorIndex = index;
              } else if (markup.length <= 32768) {
                // 在正文清洗前克隆，保留锚点独立的标题／SVG／MathML处理语义。
                pendingAnchorDocument = sourceDocument.clone(true);
                pendingAnchorIndex = index;
              }
            }
            final loadedChapter = await _readEpubChapter(
              openedBook,
              chapters,
              index,
              textOnly: textOnly,
              sourceDocument: sourceDocument,
            );
            command.respond(_EpubWorkerSuccess(loadedChapter));
          case _LoadEpubLinkWorkerRequest(:final target):
            if (book == null) {
              throw StateError('The EPUB worker has not opened a publication');
            }
            command.respond(
              _EpubWorkerSuccess(await _readEpubLink(chapters, target)),
            );
          case _LoadEpubAnchorsWorkerRequest(:final index):
            if (book == null || index < 0 || index >= chapters.length) {
              throw const FormatException('EPUB anchor chapter is unavailable');
            }
            final document = anchorsEmpty
                ? null
                : anchorDocument ??
                      html.parse(await chapters[index].readHtmlContent());
            if (anchorsEmpty || !_hasEpubAnchorCandidates(document!)) {
              command.respond(_EpubWorkerSuccess(<String, int>{}));
            } else {
              final projection = await _readEpubAnchorRanges(
                chapters[index],
                index,
                sourceDocument: document,
              );
              command.respond(
                _EpubWorkerSuccess({
                  for (final entry in projection.targets.entries)
                    if (entry.value.length == 1)
                      entry.key: entry.value.single.start,
                }),
              );
            }
          case _CheckOverlayRevisionWorkerRequest():
            if (openedFilePath == null || packageRevision == null) {
              throw StateError('EPUB session is closed');
            }
            final file = File(openedFilePath);
            final current =
                await file.exists() &&
                (await sha256.bind(file.openRead()).first).toString() ==
                    packageRevision;
            command.respond(_EpubWorkerSuccess(current));
          case _LoadMediaOverlayWorkerRequest():
            if (book == null || packageRevision == null) {
              throw StateError('EPUB session is closed');
            }
            final links = <int, Future<Map<String?, FlowLinkContent>>>{};
            overlayPlan ??= await readEpubMediaOverlays(
              book,
              chapters,
              packageRevision,
              (target) async {
                final chapterLinks = await links.putIfAbsent(
                  target.chapterIndex,
                  () => _readEpubOverlayLinks(
                    chapters[target.chapterIndex],
                    target.chapterIndex,
                  ),
                );
                return chapterLinks[target.anchor?.isEmpty == true
                    ? null
                    : target.anchor];
              },
            );
            command.respond(_EpubWorkerSuccess(overlayPlan));
          case _PrepareOverlayAudioWorkerRequest(
            :final resource,
            :final cacheRoot,
          ):
            if (book == null ||
                packageRevision == null ||
                overlayPlan == null ||
                !overlayPlan.cues.any((cue) => cue.audioResource == resource) ||
                cacheRoot.scheme != 'file') {
              throw StateError('Media Overlay resource is unavailable');
            }
            final content = epubOverlayResources(book)[resource];
            if (content == null) {
              throw const FormatException('Missing Media Overlay audio');
            }
            final directory = await Directory.fromUri(
              cacheRoot.resolve('$packageRevision/'),
            ).create(recursive: true);
            final name = sha256.convert(utf8.encode(resource)).toString();
            final extension = path.posix.extension(resource);
            final destination = File('${directory.path}/$name$extension');
            // 可丢弃缓存由包内资源重建，通过唯一临时文件原子替换。
            final audioBytes = await content.read();
            final expected = sha256.convert(audioBytes).toString();
            final valid =
                await destination.exists() &&
                (await sha256.bind(destination.openRead()).first).toString() ==
                    expected;
            if (!valid) {
              final stagingDirectory = await directory.createTemp('overlay-');
              final staging = File('${stagingDirectory.path}/audio.tmp');
              try {
                await staging.writeAsBytes(audioBytes, flush: true);
                await staging.rename(destination.path);
              } finally {
                await stagingDirectory.delete(recursive: true);
              }
            }
            command.respond(_EpubWorkerSuccess(destination.uri));
          case _CloseEpubWorkerRequest():
            await archive?.clear();
            archive = null;
            await input?.close();
            input = null;
            command.respond(const _EpubWorkerSuccess(null));
            commands.close();
            return;
        }
      } catch (error) {
        command.respond(
          _EpubWorkerFailure(
            error is EpubNavigationException
                ? error
                : FormatException(error.toString()),
          ),
        );
      }
    }
  } finally {
    try {
      await archive?.clear();
    } finally {
      await input?.close();
      commands.close();
    }
  }
}

_EpubDocumentIndex _buildEpubDocumentIndex(
  String publicationId,
  List<EpubChapterRef> chapters,
  FlowReadingDirection direction,
  bool hasMediaOverlay,
) {
  final characterCounts = <int>[];
  for (final chapter in chapters) {
    try {
      // 只读 ZIP 目录中的未压缩大小，避免为了估算页数预先解压全书。
      // UTF-8 多字节与标记开销按两字节估算，后续由实测分页校准。
      final bytes =
          chapter.epubTextContentFileRef?.getContentFileEntry().size ?? 0;
      characterCounts.add(bytes ~/ 2);
    } catch (_) {
      // 某章损坏不影响其他章节打开，实际访问时仍会显示加载错误。
      characterCounts.add(0);
    }
  }
  final references = [
    for (final (index, chapter) in chapters.indexed)
      _EpubChapterReference(index: index, title: _chapterTitle(chapter, index)),
  ];
  return _EpubDocumentIndex(
    hasMediaOverlay: hasMediaOverlay,
    document: FlowDocument(
      publicationId: publicationId,
      pageDirection: direction,
      chapters: [
        for (final reference in references)
          FlowChapter(
            index: reference.index,
            title: reference.title,
            text: '',
            sourceKey: _epubChapterKey(chapters[reference.index]),
            estimatedCharacterCount: characterCounts[reference.index],
          ),
      ],
      tableOfContents: [
        for (final reference in references)
          FlowTableOfContentsEntry(
            title: reference.title,
            chapterIndex: reference.index,
          ),
      ],
    ),
    chapters: references,
  );
}

Iterable<EpubChapterRef> _flattenChapters(
  Iterable<EpubChapterRef> chapters,
) sync* {
  for (final chapter in chapters) {
    yield chapter;
    yield* _flattenChapters(chapter.subChapters);
  }
}

String _epubChapterKey(EpubChapterRef chapter) =>
    'epub:${normalizeEpubPath(chapter.contentFileName ?? '')}#${chapter.anchor ?? ''}';

String _chapterTitle(EpubChapterRef chapter, int index) {
  final title = chapter.title?.trim();
  if (title != null && title.isNotEmpty) {
    return title;
  }
  return path.posix.basenameWithoutExtension(
    chapter.contentFileName ?? 'Chapter ${index + 1}',
  );
}

Future<FlowChapter> _readEpubChapter(
  EpubBookRef book,
  List<EpubChapterRef> chapters,
  int index, {
  bool textOnly = false,
  dom.Document? sourceDocument,
}) async {
  final chapter = chapters[index];
  final document =
      sourceDocument ?? html.parse(await chapter.readHtmlContent());
  document.querySelectorAll('script').forEach((element) => element.remove());
  if (!textOnly) indexFlowMedia(document);
  _prepareMathMl(document, textOnly: textOnly);
  _moveBodyStyleSheets(document);
  final heading = document.querySelector('h1, h2, h3');
  final title = heading?.text.trim();
  if (heading?.querySelector(flowFormulaTag) == null) heading?.remove();
  _wrapBodyInlineRuns(document.body);

  final sourceFileName = chapter.contentFileName;
  var fonts = const <FlowEmbeddedFont>[];
  if (!textOnly) {
    fonts = await _inlineStyleSheets(document, sourceFileName, book);
    await _inlineImages(document, sourceFileName, book);
    _rewriteInternalLinks(document, sourceFileName, chapters);
  } else {
    // 标题去留已按原始树决定；纯文本副本不再呈现，可直接清空SVG而无需再次克隆。
    for (final svg
        in document.body?.querySelectorAll('svg') ?? <dom.Element>[]) {
      svg.nodes.clear();
    }
  }

  final layout = textOnly ? null : flowHtmlLayout(document);
  return FlowChapter(
    index: index,
    sourceKey: _epubChapterKey(chapter),
    title: title == null || title.isEmpty
        ? _chapterTitle(chapter, index)
        : title,
    text: textOnly ? document.body?.text.trim() ?? '' : _epubBodyText(document),
    transitionalHtml: textOnly ? null : document.outerHtml,
    hasMixedImages: !textOnly && flowHasMixedImages(document),
    requiresSpatialLayout: layout?.spatial ?? false,
    embeddedFonts: fonts,
    layoutFeatures: textOnly
        ? const {}
        : {
            if (epubUsesFixedLayout(book, sourceFileName))
              FlowLayoutFeature.fixedLayout,
            ...layout!.features,
          },
  );
}

// 自定义呈现标签仅由本适配器生成，原书中的同名标签先展开为普通内容。
void _prepareMathMl(dom.Document document, {required bool textOnly}) {
  for (final element in document.querySelectorAll(flowFormulaTag)) {
    element.replaceWith(dom.Text(element.text));
  }
  final roots = document.querySelectorAll('*').where(isMathMlRoot).toList();
  for (final root in roots) {
    final replacement = dom.Element.tag(flowFormulaTag);
    if (root.id.isNotEmpty) replacement.id = root.id;
    final display =
        root.attributes['display'] == 'block' ||
        root.attributes['displaystyle'] == 'true';
    if (display) {
      replacement.attributes.addAll({
        'style': 'display: block',
        'data-display': 'true',
      });
    }
    if (!textOnly) {
      replacement.attributes.addAll(
        encodeFlowFormula(parseMathMlFormula(root)),
      );
    }
    root.replaceWith(replacement);
  }
}

String _epubBodyText(dom.Document document) {
  final body = document.body?.clone(true);
  if (body == null) return '';
  for (final svg in body.querySelectorAll('svg')) {
    svg.nodes.clear();
  }
  return body.text.trim();
}

void _moveBodyStyleSheets(dom.Document document) {
  final head = document.head;
  if (head == null) return;
  for (final style
      in document.body?.querySelectorAll('style, link[rel]') ??
          <dom.Element>[]) {
    style.remove();
    head.append(style);
  }
}

void _wrapBodyInlineRuns(dom.Element? body) {
  if (body == null) return;
  const blocks = {
    'address',
    'article',
    'aside',
    'blockquote',
    'div',
    'dl',
    'figure',
    'footer',
    'h1',
    'h2',
    'h3',
    'h4',
    'h5',
    'h6',
    'header',
    'hr',
    'main',
    'nav',
    'ol',
    'p',
    'pre',
    'section',
    'table',
    'ul',
  };
  bool isBlock(dom.Element element) =>
      blocks.contains(element.localName) ||
      element.localName == flowFormulaTag &&
          element.attributes['data-display'] == 'true';
  if (!body.children.any(isBlock)) {
    return;
  }
  dom.Element? paragraph;
  for (final node in body.nodes.toList()) {
    if (node is dom.Element && isBlock(node)) {
      paragraph = null;
      continue;
    }
    if (paragraph == null && node.text?.trim().isEmpty == true) continue;
    // 混合块级与根行内内容时，统一成连续正文段，避免渲染器把孤立锚点移到章首。
    if (paragraph == null) {
      paragraph = dom.Element.tag('p');
      body.insertBefore(paragraph, node);
    }
    node.remove();
    paragraph.append(node);
  }
}

// 预览不能复用会跳过缺失规则的正文样式展开流程。只内联一份包内原始 CSS，
// 不跟随导入、不加载附加资源，留给版式预览逐条核对。
Future<String?> _fixedPageMarkup(
  EpubBookRef book,
  EpubChapterRef chapter,
  bool vertical,
) async {
  const limit = 256 * 1024;
  final markup = await chapter.readHtmlContent();
  if (markup.length > limit) return null;
  if (!markup.toLowerCase().contains('<link')) return markup;
  final document = html.parse(markup);
  if (vertical) {
    // 备用横排样式与授权链接不参与默认竖排级联。
    for (final link in document.querySelectorAll('link')) {
      if (const {
        'alternate stylesheet',
        'license',
      }.contains(link.attributes['rel'])) {
        link.remove();
      }
    }
  }
  final links = document.querySelectorAll('link');
  final images = document.querySelectorAll('img, svg');
  final layered = !vertical &&
      images.length > 1 &&
      images.length <= fixedLayerLimit &&
      markup.length <= 16 * 1024 &&
      document.querySelectorAll('body > div > img').length == images.length;
  if (links.length != 1 ||
      document.querySelector('script, base, head style') != null ||
      (images.length > 1 && !layered) ||
      (!vertical &&
          images.isEmpty &&
          document.querySelector('body > div.page')?.nodes.isEmpty != true &&
          document.querySelector(
            'body > div > div > p, body > section > div > p',
          ) == null)) {
    return null;
  }
  final link = links.single;
  if (link.parent != document.head ||
      link.attributes['rel'] != 'stylesheet' ||
      (link.attributes['type'] ?? 'text/css') != 'text/css' ||
      link.attributes.keys.any(
        (key) => !const {'rel', 'type', 'href'}.contains(key) &&
            !(vertical && (key == 'class' || key == 'title')),
      )) {
    return null;
  }
  final target = resolveEpubPath(chapter.contentFileName, link.attributes['href']);
  if (target == null) return null;
  final file = _findByNormalizedPath(book.content?.css ?? const {}, target);
  final cssLimit = layered ? fixedLayerCssLimit : 16384;
  if (file == null || file.getContentFileEntry().size > cssLimit) return null;
  final css = await file.readContentAsText();
  if (css.length > cssLimit || css.contains('<')) return null;
  link.replaceWith(dom.Element.tag('style')..text = css);
  final result = document.outerHtml;
  return result.length <= (layered ? fixedLayerMarkupLimit : limit) ? result : null;
}

Future<List<FlowEmbeddedFont>> _inlineStyleSheets(
  dom.Document document,
  String? sourceFileName,
  EpubBookRef book,
) async {
  if (sourceFileName == null) return const [];
  return EpubStyleResolver(
    readCss: (target) async {
      final file = _findByNormalizedPath(book.content?.css ?? const {}, target);
      return file == null ? null : await file.readContentAsText();
    },
    readResource: (target) async {
      final files = book.content?.allFiles;
      final file = files == null ? null : _findByNormalizedPath(files, target);
      if (file == null) return null;
      return (
        bytes: Uint8List.fromList(await file.readContentAsBytes()),
        mimeType: file.contentMimeType ?? 'application/octet-stream',
      );
    },
  ).resolve(document, sourceFileName);
}

Future<void> _inlineImages(
  dom.Document document,
  String? sourceFileName,
  EpubBookRef book,
) async {
  for (final image in document.querySelectorAll('img[src]')) {
    final source = image.attributes['src']!;
    if (source.toLowerCase().startsWith('data:image/svg+xml')) {
      try {
        final data = Uri.parse(source).data!;
        await _setEpubSvg(image, data.contentAsBytes(), sourceFileName, book);
      } on FormatException {
        await _setEpubSvg(image, Uint8List(0), sourceFileName, book);
      }
      continue;
    }
    final imagePath = resolveEpubPath(sourceFileName, image.attributes['src']);
    if (imagePath == null) {
      continue;
    }
    final resource = _findByNormalizedPath(
      book.content?.images ?? const {},
      imagePath,
    );
    if (resource == null) {
      continue;
    }
    final bytes = Uint8List.fromList(await resource.readContent());
    final mimeType = resource.contentMimeType ?? 'application/octet-stream';
    if (mimeType == 'image/svg+xml' || looksLikeSvg(bytes)) {
      await _setEpubSvg(image, bytes, imagePath, book);
      continue;
    }
    image.attributes['src'] = 'data:$mimeType;base64,${base64Encode(bytes)}';
  }
  for (final svg in document.querySelectorAll('svg')) {
    final replacement = dom.Element.tag('img');
    replacement.attributes['alt'] = svg.querySelector('title')?.text ?? '';
    if (svg.id.isNotEmpty) replacement.id = svg.id;
    await _setEpubSvg(
      replacement,
      Uint8List.fromList(utf8.encode(svg.outerHtml)),
      sourceFileName,
      book,
    );
    svg.replaceWith(replacement);
  }
}

Future<void> _setEpubSvg(
  dom.Element image,
  Uint8List bytes,
  String? source,
  EpubBookRef book,
) async {
  try {
    final svg = LocalSvgImage(bytes);
    final resources = <String, Uint8List>{};
    for (final reference in svg.rasterReferences.toSet()) {
      final target = resolveEpubPath(source, reference);
      if (target == null) continue;
      final file = _findByNormalizedPath(
        book.content?.images ?? const {},
        target,
      );
      if (file != null) {
        resources[reference] = Uint8List.fromList(await file.readContent());
      }
    }
    final prepared = svg.prepare(
      resolveRaster: (reference) => resources[reference],
    );
    image.attributes.addAll({
      'src': 'data:image/svg+xml;base64,${base64Encode(prepared.bytes)}',
      'data-fbooks-width': '${prepared.width}',
      'data-fbooks-height': '${prepared.height}',
    });
  } on FormatException {
    image.attributes.addAll({
      'src': 'data:image/svg+xml;base64,',
      'data-fbooks-width': '24',
      'data-fbooks-height': '24',
    });
  }
}

void _rewriteInternalLinks(
  dom.Document document,
  String? sourceFileName,
  List<EpubChapterRef> chapters,
) {
  for (final link in document.querySelectorAll('a[href]')) {
    final href = link.attributes['href'];
    final uri = href == null ? null : Uri.tryParse(href);
    if (uri == null || uri.hasScheme || uri.hasAuthority) continue;
    final targetPath = resolveEpubPath(sourceFileName, href);
    final candidates = chapters.indexed
        .where(
          (entry) =>
              normalizeEpubPath(entry.$2.contentFileName ?? '') == targetPath,
        )
        .toList();
    final fragment = uri.fragment.isEmpty
        ? null
        : Uri.decodeComponent(uri.fragment);
    final matched =
        candidates.where((entry) => entry.$2.anchor == fragment).firstOrNull ??
        candidates
            .where((entry) => entry.$2.anchor?.isNotEmpty != true)
            .firstOrNull ??
        candidates.firstOrNull;
    final note =
        (link.attributes['epub:type'] ?? '')
            .split(RegExp(r'\s+'))
            .contains('noteref') ||
        link.attributes['role'] == 'doc-noteref' ||
        link.attributes['rel'] == 'footnote';
    link.attributes['href'] = encodeFlowLink(
      FlowLinkTarget(
        chapterIndex: matched?.$1 ?? -1,
        anchor: fragment,
        isFootnote: note,
      ),
    );
  }
}

typedef _EpubAnchorProjection = ({
  FlowTextIndex index,
  String text,
  Map<String, List<({int start, int end, String text})>> targets,
});

// 只有完整原始DOM中不存在候选，才能证明清洗后的唯一锚点集合为空。
// 有候选时仍执行原路径，保留标题、SVG、MathML和重名锚点的独立清洗规则。
bool _hasEpubAnchorCandidates(dom.Document document) => document
    .querySelectorAll('[id], a[name]')
    .any(
      (element) =>
          element.id.isNotEmpty ||
          element.localName == 'a' &&
              element.attributes['name']?.isNotEmpty == true,
    );

// 预检与配音共用清洗及范围规则；仅在真正需要链接时计算章节revision。
Future<_EpubAnchorProjection> _readEpubAnchorRanges(
  EpubChapterRef chapter,
  int chapterIndex, {
  dom.Document? sourceDocument,
}) async {
  final document =
      sourceDocument ?? html.parse(await chapter.readHtmlContent());
  document.querySelectorAll('script').forEach((element) => element.remove());
  _prepareMathMl(document, textOnly: true);
  _moveBodyStyleSheets(document);
  for (final svg in document.querySelectorAll('svg')) {
    svg.nodes.clear();
  }
  Set<String> anchors(dom.Element element) => {
    if (element.id.isNotEmpty) element.id,
    if (element.localName == 'a' &&
        element.attributes['name']?.isNotEmpty == true)
      element.attributes['name']!,
  };
  final targets = <String, List<({int start, int end, String text})>>{};
  final heading = document.querySelector('h1,h2,h3');
  if (heading != null && heading.querySelector(flowFormulaTag) == null) {
    for (final element in [heading, ...heading.querySelectorAll('*')]) {
      for (final anchor in anchors(element)) {
        (targets[anchor] ??= []).add((
          start: 0,
          end: 0,
          text: element.text.trim(),
        ));
      }
    }
    heading.remove();
  }
  final body = document.body;
  final text = body?.text.trim() ?? '';
  final index = FlowTextIndex(
    FlowChapter(
      index: chapterIndex,
      sourceKey: _epubChapterKey(chapter),
      title: '',
      // 本函数上方已经清空全部SVG，直接取文本与原克隆后的结果相同。
      text: text,
    ),
  );
  var offset = 0;
  void visit(dom.Node node) {
    final start = offset;
    if (node is dom.Text) offset += FlowTextIndex.normalize(node.text).length;
    for (final child in node.nodes) {
      visit(child);
    }
    if (node is dom.Element) {
      for (final anchor in anchors(node)) {
        (targets[anchor] ??= []).add((
          start: start,
          end: offset,
          text: node.text.trim(),
        ));
      }
    }
  }

  if (body != null) visit(body);
  if (offset != index.text.length) {
    throw const FormatException('Media Overlay canonical text mismatch');
  }
  return (index: index, text: text, targets: targets);
}

/// 一次遍历建立整章锚点范围，配音的逐词映射无需反复解析同一份 XHTML。
Future<Map<String?, FlowLinkContent>> _readEpubOverlayLinks(
  EpubChapterRef chapter,
  int chapterIndex, {
  dom.Document? sourceDocument,
}) async {
  final projection = await _readEpubAnchorRanges(
    chapter,
    chapterIndex,
    sourceDocument: sourceDocument,
  );
  final index = projection.index;
  FlowLinkContent content(int start, int end, String text) => FlowLinkContent(
    text: text,
    locator: TextOffsetLocator(
      chapterIndex: chapterIndex,
      offset: 0,
      chapterId: index.chapterKey,
      textRange: index.range(start, end),
    ),
  );
  return {
    null: content(0, index.text.length, projection.text),
    for (final entry in projection.targets.entries)
      if (entry.value.length == 1)
        entry.key: content(
          entry.value.single.start,
          entry.value.single.end,
          entry.value.single.text,
        ),
  };
}

Future<FlowLinkContent?> _readEpubLink(
  List<EpubChapterRef> chapters,
  FlowLinkTarget target,
) async {
  if (target.chapterIndex < 0 || target.chapterIndex >= chapters.length) {
    return null;
  }
  final chapter = chapters[target.chapterIndex];
  final document = html.parse(await chapter.readHtmlContent());
  document.querySelectorAll('script').forEach((element) => element.remove());
  _prepareMathMl(document, textOnly: true);
  _moveBodyStyleSheets(document);
  for (final svg in document.querySelectorAll('svg')) {
    svg.nodes.clear();
  }
  final heading = document.querySelector('h1, h2, h3');
  final fragment = target.anchor?.isNotEmpty == true ? target.anchor : null;
  bool matches(dom.Element element) =>
      fragment != null &&
      (element.id == fragment ||
          (element.localName == 'a' && element.attributes['name'] == fragment));
  final removeHeading = heading?.querySelector(flowFormulaTag) == null;
  final headingMatches = heading == null || !removeHeading
      ? 0
      : [heading, ...heading.querySelectorAll('*')].where(matches).length;
  if (removeHeading) heading?.remove();
  final body = document.body;
  if (body == null) return null;
  var offset = 0;
  int? anchorOffset;
  dom.Element? selected;
  var matchCount = headingMatches;
  if (headingMatches == 1) anchorOffset = 0;
  void visit(dom.Node node) {
    if (node is dom.Element && matches(node)) {
      matchCount++;
      anchorOffset = offset;
      selected = node;
    }
    if (node is dom.Text) offset += FlowTextIndex.normalize(node.text).length;
    for (final child in node.nodes) {
      visit(child);
    }
  }

  visit(body);
  if (fragment != null && fragment.isNotEmpty && matchCount != 1) return null;
  if (target.isFootnote && selected == null) return null;
  final text = body.text.trim();
  final index = FlowTextIndex(
    FlowChapter(
      index: target.chapterIndex,
      sourceKey: _epubChapterKey(chapter),
      title: '',
      text: text,
    ),
  );
  final position = (anchorOffset ?? 0).clamp(0, index.text.length);
  FlowFootnote? footnote;
  final element = selected;
  final type = (element?.attributes['epub:type'] ?? '').split(RegExp(r'\s+'));
  final isNote =
      target.isFootnote ||
      type.contains('footnote') ||
      type.contains('endnote') ||
      element?.attributes['role'] == 'doc-footnote' ||
      element?.attributes['role'] == 'doc-endnote';
  if (isNote && element != null) {
    _rewriteInternalLinks(document, chapter.contentFileName, chapters);
    footnote = FlowFootnote(
      text: element.text.trim(),
      links: [
        for (final link in element.querySelectorAll('a[href]'))
          if (decodeFlowLink(link.attributes['href']) case final target?)
            FlowFootnoteLink(label: link.text.trim(), target: target),
      ],
    );
  }
  return FlowLinkContent(
    locator: TextOffsetLocator(
      chapterIndex: target.chapterIndex,
      offset: 0,
      chapterId: index.chapterKey,
      textRange: index.range(position, position),
    ),
    footnote: footnote,
  );
}

T? _findByNormalizedPath<T>(Map<String, T> resources, String targetPath) {
  for (final entry in resources.entries) {
    if (normalizeEpubPath(entry.key) == targetPath) {
      return entry.value;
    }
  }
  return null;
}

class _LocalFlowReadingSession
    implements FlowReadingSession, FlowAnnotationEvidenceReadingSession {
  _LocalFlowReadingSession(this.document, this._sourceIdentity);
  final AnnotationSourceIdentity _sourceIdentity;
  var _closed = false;
  @override
  AnnotationSourceIdentity? get annotationSourceIdentity =>
      _closed ? null : _sourceIdentity;

  @override
  final FlowDocument document;

  @override
  Future<FlowChapter> loadChapter(int index) async {
    if (_closed) throw StateError('Text session is closed');
    if (index < 0 || index >= document.chapters.length) {
      throw RangeError.index(index, document.chapters, 'index');
    }
    return document.chapters[index];
  }

  @override
  Future<void> close() async => _closed = true;
}
