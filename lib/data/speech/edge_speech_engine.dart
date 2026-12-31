import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dart_edge_tts/dart_edge_tts.dart' as edge;
import 'package:tts_flow_dart/tts_flow_dart.dart';

final class EdgeTtsVoice extends TtsVoice {
  EdgeTtsVoice._(edge.Voice voice, {required super.isDefault})
    : gender = voice.gender,
      super(
        voiceId: voice.shortName,
        locale: voice.locale,
        displayName: voice.localName.isEmpty
            ? voice.shortName
            : voice.localName,
      );

  final String gender;
}

final class EdgeTtsEngine with TtsEngineDefaults implements TtsEngine {
  EdgeTtsEngine({edge.EdgeTts? client}) : _client = client ?? edge.EdgeTts();

  final edge.EdgeTts _client;
  final _voices = <String, edge.Voice>{};
  SynthesisControl? _active;
  bool _disposed = false;

  @override
  String get engineId => 'edge';
  @override
  bool get supportsStreaming => true;
  @override
  int get maxInputCharacterCount => 0;
  @override
  Set<AudioCapability> get outAudioCapabilities => const {Mp3Capability()};
  @override
  double get minSpeed => .5;
  @override
  double get maxSpeed => 2;
  @override
  double get maxVolume => 1;
  @override
  double get minPitch => .5;
  @override
  double get maxPitch => 1.5;

  @override
  Future<void> init() async {
    if (_voices.isNotEmpty) return;
    try {
      if (_disposed) throw StateError('Edge engine closed');
      final result = await _client.listVoices().timeout(
        const Duration(seconds: 20),
      );
      if (_disposed || result.isEmpty) throw StateError('No Edge voices');
      final language = Platform.localeName.split(RegExp('[-_]')).first;
      final voices = result.toList()
        ..sort((a, b) {
          final preferred = a.language == language;
          if (preferred != (b.language == language)) return preferred ? -1 : 1;
          return a.shortName.compareTo(b.shortName);
        });
      for (final voice in voices) {
        _voices[voice.shortName] = voice;
      }
    } catch (_) {
      throw const TtsError(
        code: TtsErrorCode.engineUnavailable,
        message: 'Edge voices unavailable.',
      );
    }
  }

  @override
  Future<List<TtsVoice>> getAvailableVoices({String? locale}) async {
    final voices = <TtsVoice>[
      for (final voice in _voices.values)
        EdgeTtsVoice._(
          voice,
          isDefault: identical(voice, _voices.values.first),
        ),
    ];
    if (locale == null || locale.isEmpty) return voices;
    final tag = locale.replaceAll('_', '-').toLowerCase();
    final exact = voices.where((v) => v.locale!.toLowerCase() == tag).toList();
    if (exact.isNotEmpty) return exact;
    final language = tag.split('-').first;
    return voices
        .where((v) => v.locale!.toLowerCase().split('-').first == language)
        .toList();
  }

  @override
  Future<TtsVoice> getDefaultVoice() async =>
      EdgeTtsVoice._(_voices.values.first, isDefault: true);

  @override
  Future<TtsVoice> getDefaultVoiceForLocale(String locale) async {
    final voices = await getAvailableVoices(locale: locale);
    return voices.isEmpty ? getDefaultVoice() : voices.first;
  }

  @override
  Stream<TtsChunk> synthesize(
    TtsRequest request,
    SynthesisControl control,
    TtsAudioSpec resolvedFormat,
  ) async* {
    if (control.isCanceled) return;
    final key = request.requestKey;
    if (!supportsSpec(resolvedFormat)) {
      throw TtsError(
        code: TtsErrorCode.formatNegotiationFailed,
        message: 'Edge requires MP3.',
        requestKey: key,
      );
    }
    final voice = _voices[request.voice?.voiceId ?? _voices.keys.firstOrNull];
    if (voice == null || _active != null) {
      throw TtsError(
        code: TtsErrorCode.invalidRequest,
        message: 'Invalid Edge request.',
        requestKey: key,
      );
    }
    final options = edge.TtsOptions(
      rate: (request.options?.speed ?? 1.0).clamp(minSpeed, maxSpeed),
      pitch: request.options?.pitch ?? 1,
      volume: request.options?.volume ?? 1,
    );
    var sequence = 0;
    TtsAudioChunk chunk(Uint8List bytes, {bool last = false}) => TtsAudioChunk(
      requestKey: key,
      sequenceNumber: sequence++,
      timestamp: DateTime.now().toUtc(),
      audioSpec: resolvedFormat,
      bytes: bytes,
      isLastChunk: last,
    );

    _active = control;
    try {
      final events = StreamIterator(
        _client
            .stream(
              edge.TtsUtterance(id: key, text: request.text),
              voice: voice,
              options: options,
            )
            .timeout(const Duration(seconds: 30)),
      );
      // 静默流也要立即取消，退出前等待同一次 SDK 清理完成。
      Future<void>? closing;
      Future<void> cancel() => closing ??= events.cancel();
      control.whenCanceled.then((_) => cancel()).ignore();
      final audio = _Mp3Frames();
      var completed = false;
      try {
        while (await events.moveNext()) {
          if (control.isCanceled) return;
          final event = events.current;
          if (event.utteranceId != key ||
              completed ||
              event is edge.TtsUtteranceCancelled ||
              event is edge.TtsQueueFlushed) {
            throw const FormatException('Unexpected Edge event');
          }
          if (event is edge.TtsAudioChunk) {
            final bytes = audio.add(event.bytes);
            if (bytes != null) yield chunk(bytes);
          }
          if (event is edge.TtsUtteranceCompleted) completed = true;
        }
      } finally {
        await cancel();
      }
      if (control.isCanceled) return;
      if (!completed) throw const FormatException('Incomplete speech');
      yield chunk(audio.finish(), last: true);
    } catch (_) {
      if (control.isCanceled) return;
      // SDK 异常可能带有原文和鉴权 URL，不能附在上层错误中。
      throw TtsError(
        code: TtsErrorCode.networkError,
        message: 'Edge synthesis failed.',
        requestKey: key,
      );
    } finally {
      _active = null;
    }
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    _voices.clear();
    _active?.cancel(CancelReason.serviceDispose);
    try {
      await _client.close();
    } catch (_) {
      throw const TtsError(
        code: TtsErrorCode.engineUnavailable,
        message: 'Edge shutdown failed.',
      );
    }
  }
}

/// 网络包可能在帧头内断开。只交付整帧，保留最后一帧等待结束事件。
final class _Mp3Frames {
  final _pending = BytesBuilder();
  int _frameLength = 0;
  int _size = 0;

  Uint8List? add(Uint8List bytes) {
    _size += bytes.length;
    if (_size > 4 * 1024 * 1024) {
      throw const FormatException('Oversized speech passage');
    }
    _pending.add(bytes);
    if (_pending.length < 4 || _pending.length <= _frameLength) return null;
    final data = _pending.takeBytes();
    var offset = 0;
    while (offset + 4 <= data.length) {
      final header = Mp3FrameHeader.parse(
        Uint8List.sublistView(data, offset, offset + 4),
      );
      if (header.layer != Mp3Layer.layer3) {
        throw const FormatException('Invalid speech audio');
      }
      _frameLength = header.frameLengthBytes;
      if (offset + _frameLength >= data.length) break;
      offset += _frameLength;
      _frameLength = 0;
    }
    _pending.add(Uint8List.sublistView(data, offset));
    return offset == 0 ? null : Uint8List.sublistView(data, 0, offset);
  }

  Uint8List finish() {
    if (_frameLength == 0 || _pending.length != _frameLength) {
      throw const FormatException('Incomplete MP3 frame');
    }
    return _pending.takeBytes();
  }
}
