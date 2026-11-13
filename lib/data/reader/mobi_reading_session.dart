import 'dart:isolate';

import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/data/reader/mobi_flow_book.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:logging/logging.dart';

final _logger = Logger('reader.mobi');

class MobiReadingSession
    implements
        FlowReadingSession,
        FlowSearchReadingSession,
        FlowLinkReadingSession {
  MobiReadingSession._(this._isolate, this._port, this._registerFont);

  static Future<MobiReadingSession> open({
    required String publicationId,
    required String filePath,
    required Future<void> Function(FlowEmbeddedFont) registerFont,
  }) async {
    final control = ReceivePort();
    final isolate = await Isolate.spawn(
      _runWorker,
      control.sendPort,
      debugName: 'mobi-reader',
    );
    final port = await control.first as SendPort;
    control.close();
    final session = MobiReadingSession._(isolate, port, registerFont);
    try {
      session.document = await session._request<FlowDocument>((
        operation: 'open',
        value: (publicationId, filePath),
      ));
      return session;
    } catch (_) {
      await session.close();
      rethrow;
    }
  }

  final Isolate _isolate;
  final SendPort _port;
  final Future<void> Function(FlowEmbeddedFont) _registerFont;
  final _chapters = <int, Future<FlowChapter>>{};
  final _fonts = <String, Future<FlowEmbeddedFont>>{};
  final _responses = <ReceivePort>{};
  bool _closed = false;
  @override
  late final FlowDocument document;

  @override
  Future<FlowChapter> loadChapter(int index) {
    if (_closed) throw StateError('MOBI session is closed');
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
                _logger.warning(
                  'MOBI embedded font unavailable; using fallback.',
                );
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
    if (_closed) throw StateError('MOBI session is closed');
    final response = ReceivePort();
    _responses.add(response);
    try {
      _port.send((request, response.sendPort));
      final result = await response.first as (bool, Object?);
      if (!result.$1) {
        throw const FormatException('Unable to read MOBI content');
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
    for (final response in _responses) {
      response.close();
    }
    _responses.clear();
    _isolate.kill(priority: Isolate.immediate);
  }
}

Future<void> _runWorker(SendPort control) async {
  final commands = ReceivePort();
  control.send(commands.sendPort);
  MobiFlowBook? book;
  await for (final message in commands) {
    final (request, response) =
        message as (({String operation, Object value}), SendPort);
    try {
      final Object? result;
      switch (request.operation) {
        case 'open':
          final (id, filePath) = request.value as (String, String);
          book = await MobiFlowBook.open(filePath);
          result = book.document(id);
        case 'chapter':
          result = await book!.chapter(request.value as int);
        case 'search':
          result = await book!.chapter(request.value as int, textOnly: true);
        case 'link':
          result = await book!.linkContent(request.value as FlowLinkTarget);
        default:
          throw StateError('Unknown MOBI request');
      }
      response.send((true, result));
    } catch (_) {
      response.send((false, null));
    }
  }
}
