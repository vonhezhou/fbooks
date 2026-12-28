import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/reader/epub_original.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/kf8_preview.dart';
import 'package:fbooks/data/reader/fb2_flow_book.dart';
import 'package:fbooks/data/reader/html_flow_book.dart';
import 'package:fbooks/data/reader/local_document_bundle.dart';
import 'package:fbooks/data/reader/local_kf8_preview.dart';
import 'package:fbooks/data/reader/mobi_flow_book.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:logging/logging.dart';

final _logger = Logger('reader.packaged_flow');

class PackagedFlowReadingSession
    implements
        Kf8PreviewSession,
        FlowChapterMediaSession,
        FlowSearchReadingSession,
        FlowAnnotationEvidenceReadingSession,
        FlowLinkReadingSession {
  PackagedFlowReadingSession._(this._isolate, this._port, this._registerFont);

  static Future<PackagedFlowReadingSession> open({
    required PublicationFormat format,
    required String publicationId,
    required String filePath,
    required Future<void> Function(FlowEmbeddedFont) registerFont,
  }) async {
    final control = ReceivePort();
    final isolate = await Isolate.spawn(
      _runWorker,
      control.sendPort,
      debugName: 'packaged-text-reader',
    );
    final port = await control.first as SendPort;
    control.close();
    final session = PackagedFlowReadingSession._(isolate, port, registerFont);
    try {
      final opened = await session._request<(FlowDocument, String, bool)>((
        operation: 'open',
        value: (publicationId, filePath, format),
      ));
      session.document = opened.$1;
      session._kf8 = opened.$3;
      session._sourceIdentity = AnnotationSourceIdentity(
        scope: 'original-file',
        sha256: opened.$2,
      );
      return session;
    } catch (_) {
      await session.close();
      rethrow;
    }
  }

  static int _nextPreview = 0;
  final _previews = <LocalKf8Preview>{};
  late final bool _kf8;
  @override
  bool get canPreviewKf8 => _kf8 && !_closed;

  @override
  Future<EpubChapterMedia> openChapterMedia(int chapter) async {
    if (!canPreviewKf8) throw StateError('KF8 unavailable');
    await loadChapter(chapter);
    final items = await _request<List<EpubMediaItem>>((
      operation: 'kf8Media',
      value: chapter,
    ));
    return _Kf8ChapterMedia(this, chapter, List.unmodifiable(items));
  }

  @override
  Future<Kf8Preview> openKf8(int index, bool Function() cancelled) async {
    if (!canPreviewKf8 || cancelled()) throw StateError('KF8 unavailable');
    final key = document.chapters[index].sourceKey;
    final preview = await _request<LocalKf8Preview>((
      operation: 'kf8',
      value: (index, key, _sourceIdentity.sha256, 'kf8-${++_nextPreview}'),
    ));
    if (_closed || cancelled()) {
      await preview.close();
      throw StateError('KF8 preview closed');
    }
    preview.mediaSource = _Kf8ChapterMedia(this, index, preview.media);
    _previews.add(preview);
    preview.onClose = () => _previews.remove(preview);
    return preview;
  }

  final Isolate _isolate;
  final SendPort _port;
  final Future<void> Function(FlowEmbeddedFont) _registerFont;
  final _chapters = <int, Future<FlowChapter>>{};
  final _fonts = <String, Future<FlowEmbeddedFont>>{};
  final _responses = <ReceivePort>{};
  bool _closed = false;
  late final AnnotationSourceIdentity _sourceIdentity;
  @override
  AnnotationSourceIdentity? get annotationSourceIdentity =>
      _closed ? null : _sourceIdentity;
  @override
  late final FlowDocument document;

  @override
  Future<FlowChapter> loadChapter(int index) {
    if (_closed) throw StateError('Text session is closed');
    return _chapters.putIfAbsent(index, () async {
      try {
        final chapter = await _request<FlowChapter>((
          operation: 'chapter',
          value: index,
        ));
        final fonts = <FlowEmbeddedFont>[];
        for (final font in chapter.embeddedFonts) {
          fonts.add(
            await _fonts.putIfAbsent(font.family, () async {
              try {
                await _registerFont(font);
              } catch (_) {
                _logger.warning('Embedded font unavailable; using fallback.');
              }
              return font;
            }),
          );
        }
        return FlowChapter(
          index: chapter.index,
          title: chapter.title,
          sourceKey: chapter.sourceKey,
          text: chapter.text,
          blocks: chapter.blocks,
          layoutFeatures: chapter.layoutFeatures,
          hasMixedImages: chapter.hasMixedImages,
          requiresSpatialLayout: chapter.requiresSpatialLayout,
          embeddedFonts: List.unmodifiable(fonts),
        );
      } catch (_) {
        _chapters.remove(index);
        rethrow;
      }
    });
  }

  @override
  Future<FlowChapter> loadSearchChapter(int index) =>
      _request((operation: 'search', value: index));

  @override
  Future<FlowLinkContent?> loadLinkContent(FlowLinkTarget target) =>
      _request((operation: 'link', value: target));

  Future<T> _request<T>(({String operation, Object value}) request) async {
    if (_closed) throw StateError('Text session is closed');
    final response = ReceivePort();
    _responses.add(response);
    try {
      _port.send((request, response.sendPort));
      final result = await response.first as (bool, Object?);
      if (!result.$1) {
        throw const FormatException('Unable to read packaged text content');
      }
      return result.$2 as T;
    } finally {
      _responses.remove(response);
      response.close();
    }
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _chapters.clear();
    _fonts.clear();
    for (final response in _responses.toList(growable: false)) {
      response.close();
    }
    _responses.clear();
    _isolate.kill(priority: Isolate.immediate);
    for (final preview in _previews.toList()) {
      await preview.close();
    }
  }
}

Future<void> _runWorker(SendPort control) async {
  final commands = ReceivePort();
  control.send(commands.sendPort);
  HtmlFlowBook? book;
  String? digest;
  await for (final message in commands) {
    final (request, response) =
        message as (({String operation, Object value}), SendPort);
    try {
      final Object? result;
      switch (request.operation) {
        case 'open':
          final (id, filePath, format) =
              request.value as (String, String, PublicationFormat);
          final bytes = await File(filePath).readAsBytes();
          digest = sha256.convert(bytes).toString();
          book = switch (format) {
            PublicationFormat.mobi => MobiFlowBook(bytes),
            PublicationFormat.fb2 => parseFb2ForFlow(bytes),
            PublicationFormat.markdown ||
            PublicationFormat.html => await openLocalDocumentBundle(
              filePath,
              isMarkdown: format == PublicationFormat.markdown,
              sourceBytes: bytes,
            ),
            _ => throw UnsupportedError('Unsupported packaged text format'),
          };
          result = (
            book.document(id),
            digest,
            book is MobiFlowBook && book.isKf8,
          );
        case 'kf8':
          final (index, key, expected, host) =
              request.value as (int, String?, String, String);
          if (book is! MobiFlowBook || !book.isKf8 || expected != digest) {
            throw const FormatException('Invalid KF8 source');
          }
          result = await LocalKf8Preview.open(book, index, key, host);
        case 'kf8Media':
          if (book is! MobiFlowBook || !book.isKf8) {
            throw const FormatException('Invalid KF8 source');
          }
          result = switch (request.value) {
            int chapter => book.chapterMedia(chapter),
            (int chapter, int index, int candidate) =>
              book.readMedia(chapter, index, candidate),
            _ => throw const FormatException('Invalid KF8 media request'),
          };
        case 'chapter':
          result = await book!.chapter(request.value as int);
        case 'search':
          result = await book!.chapter(request.value as int, textOnly: true);
        case 'link':
          result = await book!.linkContent(request.value as FlowLinkTarget);
        default:
          throw StateError('Unknown text request');
      }
      response.send((true, result));
    } catch (_) {
      response.send((false, null));
    }
  }
}

class _Kf8ChapterMedia implements EpubChapterMedia {
  const _Kf8ChapterMedia(this._session, this._chapter, this.media);

  final PackagedFlowReadingSession _session;
  final int _chapter;
  @override
  final List<EpubMediaItem> media;

  @override
  Future<OriginalResource?> readMedia(int index, {int candidate = 0}) async {
    if (!_session.canPreviewKf8) return null;
    return _session._request<OriginalResource?>((
      operation: 'kf8Media',
      value: (_chapter, index, candidate),
    ));
  }
}
