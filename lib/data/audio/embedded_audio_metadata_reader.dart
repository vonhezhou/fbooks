import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:fbooks/application/audio/audio_metadata.dart';
import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/data/audio/mp4_audio_chapter_reader.dart';
import 'package:image/image.dart' as image;

class EmbeddedAudioMetadataReader implements AudioMetadataReader {
  const EmbeddedAudioMetadataReader();
  @override
  Future<AudioMetadata> read(Uri location) async {
    if (location.scheme != 'file') return const AudioMetadata();
    final name = location.toFilePath();
    return Isolate.run(() => _read(name));
  }
}

const _maxTagBytes = 16 * 1024 * 1024;
const _maxCoverBytes = 8 * 1024 * 1024;

AudioMetadata _read(String name) {
  try {
    if (RegExp(r'\.(m4a|m4b|mp4)$', caseSensitive: false).hasMatch(name)) {
      return _mp4(readMp4AudioTags(name));
    }
    return _id3(name);
  } on FormatException {
    // 标签可缺失或损坏；音频可播放性由独立解码校验决定。
    return const AudioMetadata();
  } on FileSystemException {
    return const AudioMetadata();
  } on RangeError {
    return const AudioMetadata();
  }
}

String? _clean(String? text) {
  final value = text?.replaceAll('\u0000', '').replaceAll('\ufeff', '').trim();
  return value == null || value.isEmpty ? null : value;
}

int? _number(String? value) {
  final number = int.tryParse(value?.split('/').first.trim() ?? '');
  return number != null && number > 0 && number <= 65535 ? number : null;
}

CoverPayload? _cover(Uint8List bytes) {
  if (bytes.isEmpty || bytes.length > _maxCoverBytes) return null;
  try {
    final decoder = image.findDecoderForData(bytes);
    final extension = decoder?.format.name;
    if (!{'png', 'jpg'}.contains(extension)) return null;
    final info = decoder!.startDecode(bytes);
    if (info == null ||
        info.width <= 0 ||
        info.height <= 0 ||
        info.width * info.height > 16000000 ||
        decoder.decodeFrame(0) == null) {
      return null;
    }
    return CoverPayload(
      fileName: 'audio-cover.$extension',
      bytes: bytes,
      mediaType: extension == 'jpg' ? 'image/jpeg' : 'image/png',
    );
  } catch (_) {
    return null;
  }
}

AudioMetadata _mp4(Map<String, List<Uint8List>> tags) {
  String? text(String key) => _clean(
    tags[key]?.firstOrNull == null
        ? null
        : utf8.decode(tags[key]!.first, allowMalformed: true),
  );
  int? position(String key) {
    final bytes = tags[key]?.firstOrNull;
    if (bytes == null || bytes.length < 4) return null;
    final number = ByteData.sublistView(bytes).getUint16(2);
    return number > 0 ? number : null;
  }

  final author = text('aART') ?? text('©ART');
  CoverPayload? cover;
  for (final bytes in tags['covr'] ?? <Uint8List>[]) {
    cover = _cover(bytes);
    if (cover != null) break;
  }
  return AudioMetadata(
    title: text('©nam'),
    album: text('©alb'),
    authors: author == null ? const [] : [author],
    series: text('SERIES') ?? text('MVNM'),
    seriesNumber: text('SERIES-PART') ?? text('SERIESNUMBER') ?? text('MVIN'),
    trackNumber: position('trkn'),
    discNumber: position('disk'),
    cover: cover,
  );
}

int _syncSafe(Uint8List bytes, int offset) {
  var result = 0;
  for (var i = offset; i < offset + 4; i++) {
    if (bytes[i] > 127) throw const FormatException('Invalid ID3 size');
    result = (result << 7) | bytes[i];
  }
  return result;
}

Uint8List _unsync(Uint8List bytes) => Uint8List.fromList([
  for (var i = 0; i < bytes.length; i++)
    if (!(bytes[i] == 0 && i > 0 && bytes[i - 1] == 255)) bytes[i],
]);

String _text(Uint8List bytes) {
  if (bytes.isEmpty) return '';
  final encoding = bytes[0];
  final data = Uint8List.sublistView(bytes, 1);
  if (encoding == 0) return latin1.decode(data);
  if (encoding == 3) return utf8.decode(data, allowMalformed: true);
  if (encoding != 1 && encoding != 2) return '';
  var offset = 0;
  var endian = Endian.big;
  if (encoding == 1 && data.length >= 2) {
    endian = data[0] == 255 && data[1] == 254 ? Endian.little : Endian.big;
    if ((data[0] == 255 && data[1] == 254) ||
        (data[0] == 254 && data[1] == 255)) {
      offset = 2;
    }
  }
  final view = ByteData.sublistView(data);
  return String.fromCharCodes([
    for (var i = offset; i + 1 < data.length; i += 2) view.getUint16(i, endian),
  ]);
}

({CoverPayload? cover, bool front}) _picture(Uint8List data, bool legacy) {
  if (data.length < 5) return (cover: null, front: false);
  final encoding = data[0];
  var offset = legacy ? 4 : data.indexOf(0, 1) + 1;
  if (offset <= 1 || offset >= data.length) return (cover: null, front: false);
  final front = data[offset++] == 3;
  if (encoding == 1 || encoding == 2) {
    while (offset + 1 < data.length &&
        !(data[offset] == 0 && data[offset + 1] == 0)) {
      offset += 2;
    }
    offset += 2;
  } else {
    final end = data.indexOf(0, offset);
    if (end < 0) return (cover: null, front: front);
    offset = end + 1;
  }
  return (
    cover: offset >= data.length
        ? null
        : _cover(Uint8List.sublistView(data, offset)),
    front: front,
  );
}

AudioMetadata _id3(String name) {
  final file = File(name).openSync();
  late Uint8List data;
  late int version;
  late int flags;
  try {
    final header = file.readSync(10);
    if (header.length < 10 || latin1.decode(header.sublist(0, 3)) != 'ID3') {
      return const AudioMetadata();
    }
    version = header[3];
    flags = header[5];
    if (version < 2 || version > 4 || version == 2 && flags & 0x40 != 0) {
      return const AudioMetadata();
    }
    final size = _syncSafe(header, 6);
    if (size > _maxTagBytes || size > file.lengthSync() - 10) {
      return const AudioMetadata();
    }
    data = file.readSync(size);
  } finally {
    file.closeSync();
  }
  if (version < 4 && flags & 0x80 != 0) data = _unsync(data);
  var offset = 0;
  if (version >= 3 && flags & 0x40 != 0) {
    if (data.length < 4) return const AudioMetadata();
    offset = version == 4
        ? _syncSafe(data, 0)
        : ByteData.sublistView(data).getUint32(0) + 4;
  }
  final tags = <String, String>{};
  CoverPayload? cover;
  var front = false;
  var frames = 0;
  while (offset + (version == 2 ? 6 : 10) <= data.length && ++frames <= 10000) {
    final width = version == 2 ? 3 : 4;
    final key = latin1.decode(data.sublist(offset, offset + width));
    if (key.codeUnitAt(0) == 0) break;
    if (!RegExp(r'^[A-Z0-9]+$').hasMatch(key)) break;
    final size = version == 2
        ? (data[offset + 3] << 16 | data[offset + 4] << 8 | data[offset + 5])
        : version == 4
        ? _syncSafe(data, offset + 4)
        : ByteData.sublistView(data).getUint32(offset + 4);
    final frameFlags = version == 2 ? 0 : data[offset + 9];
    offset += version == 2 ? 6 : 10;
    if (size <= 0 || size > data.length - offset) break;
    var payload = Uint8List.sublistView(data, offset, offset + size);
    offset += size;
    // 压缩、加密与分组帧不解释，避免把前缀误作标签内容。
    if (version == 3 && frameFlags & 0xe0 != 0 ||
        version == 4 && frameFlags & 0x4d != 0) {
      continue;
    }
    if (version == 4 && (flags & 0x80 != 0 || frameFlags & 2 != 0)) {
      payload = _unsync(payload);
    }
    if (key == 'APIC' || key == 'PIC') {
      final picture = _picture(payload, version == 2);
      if (picture.cover != null && (cover == null || picture.front && !front)) {
        cover = picture.cover;
        front = picture.front;
      }
    } else if (key == 'TXXX' || key == 'TXX') {
      final parts = _text(payload).split('\u0000');
      if (parts.length > 1) {
        tags[parts.first.trim().toUpperCase()] = parts.skip(1).join('\u0000');
      }
    } else if (key.startsWith('T')) {
      tags[key] = _text(payload);
    }
  }
  String? tag(String key, [String? legacy]) =>
      _clean(tags[key] ?? tags[legacy]);
  final author = tag('TPE2', 'TP2') ?? tag('TPE1', 'TP1');
  return AudioMetadata(
    title: tag('TIT2', 'TT2'),
    album: tag('TALB', 'TAL'),
    authors: author == null ? const [] : [author],
    series: tag('SERIES') ?? tag('MVNM'),
    seriesNumber: tag('SERIES-PART') ?? tag('SERIESNUMBER') ?? tag('MVIN'),
    trackNumber: _number(tag('TRCK', 'TRK')),
    discNumber: _number(tag('TPOS', 'TPA')),
    cover: cover,
  );
}

Future<CoverPayload?> validateAudioCover(Uint8List bytes) =>
    Isolate.run(() => _cover(bytes));
