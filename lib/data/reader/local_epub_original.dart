import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:fbooks/application/reader/epub_original.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:fbooks/data/reader/epub_source_snapshots.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';

class LocalEpubOriginal
    implements EpubOriginal, EpubChapterMedia, EpubChapterImages {
  LocalEpubOriginal._(this._snapshot);
  final EpubSourceSnapshot _snapshot;
  final _events = ReceivePort();
  final _ready = Completer<void>();
  final _exited = Completer<void>();
  final _pending = <int, Completer<OriginalResource?>>{};
  @override
  List<EpubMediaItem> media = const [];
  @override
  int imageCount = 0;
  static int _nextHost = 0;
  SendPort? _commands;
  List<FlowLinkTarget> _links = const [];

  @override
  FlowLinkTarget? linkAt(int id) =>
      _closing == null && !_exited.isCompleted && id >= 0 && id < _links.length
      ? _links[id]
      : null;

  var _next = 0;
  Future<void>? _closing;
  @override
  late final Uri location;
  @override
  late final bool fixed;

  static Future<EpubOriginal> open(
    EpubSourceSnapshots snapshots,
    Publication publication,
    FlowReadingSession session,
    int index,
    bool Function() cancelled,
  ) async {
    final document = session.document;
    final identity = session is FlowAnnotationEvidenceReadingSession
        ? (session as FlowAnnotationEvidenceReadingSession)
              .annotationSourceIdentity
        : null;
    final asset = publication.assets
        .where((a) => a.kind.isReadableLocalFile)
        .firstOrNull;
    if (publication.id != document.publicationId ||
        publication.format != PublicationFormat.epub ||
        identity == null ||
        identity.scope != 'original-file' ||
        asset == null ||
        asset.location.scheme != 'file' ||
        index < 0 ||
        index >= document.chapters.length) {
      throw const FormatException('Original EPUB unavailable');
    }
    final key = document.chapters[index].sourceKey;
    if (key == null || !key.startsWith('epub:')) {
      throw const FormatException('Unknown EPUB source');
    }
    void check() {
      if (cancelled()) throw StateError('Original view closed');
    }

    check();
    final snapshot = await snapshots.open(
      File.fromUri(asset.location),
      expectedDigest: identity.sha256,
      checkCancelled: check,
    );
    final view = LocalEpubOriginal._(snapshot);
    try {
      check();
      view._events.listen(view._receive);
      await Isolate.spawn(
        _serve,
        (
          snapshot.file.path,
          key,
          [for (final chapter in document.chapters) chapter.sourceKey],
          'reader-${++_nextHost}',
          view._events.sendPort,
        ),
        onExit: view._events.sendPort,
        onError: view._events.sendPort,
      );
    } catch (_) {
      view._events.close();
      await snapshot.close();
      rethrow;
    }
    try {
      await view._ready.future;
      check();
      return view;
    } catch (_) {
      await view.close();
      rethrow;
    }
  }

  static Future<void> _serve(
    (String, String, List<String?>, String, SendPort) args,
  ) async {
    final (path, key, keys, host, events) = args;
    final requests = ReceivePort();
    try {
      await EpubFlowConverter().useWebChapter(
        File(path),
        0,
        (chapter) async {
          events.send((
            requests.sendPort,
            chapter.location,
            chapter.isFixedLayout,
          ));
          var bytes = 0;
          var count = 0;
          await for (final request in requests) {
            if (request == null) break;
            final (id, target) = request as (int, Object);
            if (target is! Uri) {
              // 预览按单项预算读取，重复查看不能耗尽正文资源配额。
              try {
                final data = switch (target) {
                  (image: int index) => chapter.readImage(index),
                  (media: int index, candidate: int candidate) =>
                    chapter.readMedia(index, candidate),
                  _ => null,
                };
                events.send((id, data));
              } on Exception {
                events.send((id, null));
              }
              continue;
            }
            if (++count > EpubFlowConverter.maxEntries) break;
            final result = chapter.read(target);
            bytes += result?.bytes.length ?? 0;
            if (bytes > EpubFlowConverter.maxExpandedBytes) break;
            if (target == chapter.location) {
              events.send((chapter.links, chapter.media, chapter.imageCount));
            }
            events.send((id, result));
          }
        },
        chapterKey: key,
        chapterKeys: keys,
        host: host,
      );
    } finally {
      requests.close();
    }
  }

  void _receive(dynamic event) {
    switch (event) {
      case (SendPort commands, Uri url, bool isFixed):
        _commands = commands;
        location = url;
        fixed = isFixed;
        _ready.complete();
      case (List<FlowLinkTarget> links, List<EpubMediaItem> items, int count):
        imageCount = count;
        media = List.unmodifiable(items);
        _links = links;
      case (int id, OriginalResource? data):
        _pending.remove(id)?.complete(data);
      case null:
        if (!_ready.isCompleted) {
          _ready.completeError(
            const FormatException('Cannot open original EPUB'),
          );
        }
        for (final request in _pending.values) {
          request.complete(null);
        }
        _pending.clear();
        _events.close();
        _exited.complete();
    }
  }

  @override
  Future<OriginalResource?> read(Uri url) async {
    if (_closing != null ||
        _exited.isCompleted ||
        url.authority != location.authority ||
        url.scheme != location.scheme) {
      return null;
    }
    return _request(url);
  }

  @override
  Future<OriginalResource?> readMedia(int index, {int candidate = 0}) async {
    if (_closing != null ||
        _exited.isCompleted ||
        index < 0 ||
        index >= media.length) {
      return null;
    }
    return _request((media: index, candidate: candidate));
  }

  @override
  Future<OriginalResource?> readImage(int index) async {
    if (_closing != null ||
        _exited.isCompleted ||
        index < 0 ||
        index >= imageCount) {
      return null;
    }
    return _request((image: index));
  }

  Future<OriginalResource?> _request(Object target) async {
    final request = Completer<OriginalResource?>();
    final id = _next++;
    _pending[id] = request;
    _commands!.send((id, target));
    final data = await request.future;
    return _closing == null ? data : null;
  }

  @override
  Future<void> close() => _closing ??= _close();

  Future<void> _close() async {
    _commands?.send(null);
    await _exited.future;
    await _snapshot.close();
  }
}
