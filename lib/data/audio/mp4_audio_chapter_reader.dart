import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:fbooks/domain/audio/audio_chapter.dart';

/// 仅读取 MP4 目录和章节样本，不将整本有声书加载进内存。
class Mp4AudioChapterReader implements AudioChapterReader {
  @override
  Future<List<AudioChapter>> read(Uri file) async {
    if (file.scheme != 'file' ||
        !RegExp(
          r'\.(m4a|m4b|mp4)$',
          caseSensitive: false,
        ).hasMatch(file.path)) {
      return const [];
    }
    final name = file.toFilePath();
    return Isolate.run(() => _read(name));
  }
}

const _maxMetadata = 32 * 1024 * 1024;
const _maxChapters = 10000;

Never _invalid() => throw const FormatException('Invalid MP4 chapter metadata');

int _u32(Uint8List bytes, int offset) {
  if (offset < 0 || offset + 4 > bytes.length) _invalid();
  return ByteData.sublistView(bytes).getUint32(offset);
}

int _u64(Uint8List bytes, int offset) {
  final value = (_u32(bytes, offset) << 32) | _u32(bytes, offset + 4);
  if (value < 0) _invalid();
  return value;
}

class _Box {
  const _Box(this.type, this.data);
  final String type;
  final Uint8List data;
  List<_Box> get children => _boxes(data);
  _Box? child(String type) {
    for (final box in children) {
      if (box.type == type) return box;
    }
    return null;
  }
}

List<_Box> _boxes(Uint8List bytes) {
  final result = <_Box>[];
  var offset = 0;
  while (offset < bytes.length) {
    if (result.length >= _maxChapters || offset + 8 > bytes.length) _invalid();
    var size = _u32(bytes, offset);
    var header = 8;
    if (size == 1) {
      size = _u64(bytes, offset + 8);
      header = 16;
    } else if (size == 0) {
      size = bytes.length - offset;
    }
    if (size < header || size > bytes.length - offset) _invalid();
    result.add(
      _Box(
        latin1.decode(bytes.sublist(offset + 4, offset + 8)),
        Uint8List.sublistView(bytes, offset + header, offset + size),
      ),
    );
    offset += size;
  }
  return result;
}

Uint8List _readAt(RandomAccessFile file, int offset, int size, int length) {
  if (offset < 0 || size < 0 || offset > length - size) _invalid();
  file.setPositionSync(offset);
  final bytes = file.readSync(size);
  if (bytes.length != size) _invalid();
  return bytes;
}

List<AudioChapter> _read(String name) {
  final file = File(name).openSync();
  try {
    final length = file.lengthSync();
    var offset = 0;
    var boxes = 0;
    while (offset < length) {
      if (++boxes > _maxChapters) _invalid();
      final header = _readAt(file, offset, 8, length);
      var size = _u32(header, 0);
      var headerSize = 8;
      if (size == 1) {
        size = _u64(_readAt(file, offset + 8, 8, length), 0);
        headerSize = 16;
      } else if (size == 0) {
        size = length - offset;
      }
      if (size < headerSize || size > length - offset) _invalid();
      if (latin1.decode(header.sublist(4)) == 'moov') {
        if (size - headerSize > _maxMetadata) _invalid();
        final moov = _Box(
          'moov',
          _readAt(file, offset + headerSize, size - headerSize, length),
        );
        // Nero 的单字节数量最多 255；有 QuickTime 完整目录时优先使用它。
        final quickTime = _quickTime(moov, file, length);
        if (quickTime.isNotEmpty) return quickTime;
        final nero = moov.child('udta')?.child('chpl');
        return nero == null ? const [] : _nero(nero.data);
      }
      offset += size;
    }
    return const [];
  } finally {
    file.closeSync();
  }
}

List<AudioChapter> _nero(Uint8List bytes) {
  if (bytes.length < 5 || bytes[0] > 1) _invalid();
  var offset = bytes[0] == 1 ? 8 : 4;
  if (offset >= bytes.length) _invalid();
  final count = bytes[offset++];
  final result = <AudioChapter>[];
  for (var i = 0; i < count; i++) {
    final ticks = _u64(bytes, offset);
    offset += 8;
    if (offset >= bytes.length) _invalid();
    final size = bytes[offset++];
    if (offset + size > bytes.length) _invalid();
    result.add(
      AudioChapter(
        title: utf8.decode(bytes.sublist(offset, offset + size)),
        start: Duration(microseconds: ticks ~/ 10),
      ),
    );
    offset += size;
  }
  return _validate(result);
}

List<AudioChapter> _validate(List<AudioChapter> chapters) {
  var previous = const Duration(microseconds: -1);
  for (final chapter in chapters) {
    if (chapter.start <= previous || chapter.start.isNegative) _invalid();
    previous = chapter.start;
  }
  return List.unmodifiable(chapters);
}

List<AudioChapter> _quickTime(_Box moov, RandomAccessFile file, int length) {
  final tracks = moov.children.where((box) => box.type == 'trak').toList();
  final references = <int>{};
  for (final track in tracks) {
    final mdia = track.child('mdia');
    final handler = mdia?.child('hdlr')?.data;
    if (handler == null ||
        handler.length < 12 ||
        latin1.decode(handler.sublist(8, 12)) != 'soun') {
      continue;
    }
    final chap = track.child('tref')?.child('chap')?.data;
    if (chap == null) continue;
    if (chap.length % 4 != 0) _invalid();
    for (var i = 0; i < chap.length; i += 4) {
      references.add(_u32(chap, i));
    }
  }
  for (final track in tracks) {
    final tkhd = track.child('tkhd')?.data;
    if (tkhd == null || tkhd.isEmpty) continue;
    if (!references.contains(_u32(tkhd, tkhd[0] == 1 ? 20 : 12))) continue;
    // 非零媒体起点或复杂编辑会改变时间映射，不能猜测章节的播放位置。
    final edits = track.child('edts')?.child('elst')?.data;
    if (edits != null) {
      if (edits.length < 8 || edits[0] > 1) _invalid();
      if (_u32(edits, 4) != 1) return const [];
      if (edits[0] == 1) {
        if (_u64(edits, 16) != 0 || _u32(edits, 24) != 0x10000) return const [];
      } else {
        if (_u32(edits, 12) != 0 || _u32(edits, 16) != 0x10000) return const [];
      }
    }
    final mdia = track.child('mdia');
    final mdhd = mdia?.child('mdhd')?.data;
    final stbl = mdia?.child('minf')?.child('stbl');
    if (mdhd == null || mdhd.isEmpty || stbl == null) _invalid();
    final descriptions = stbl.child('stsd')?.data;
    if (descriptions == null || descriptions.length < 8) _invalid();
    final entries = _boxes(Uint8List.sublistView(descriptions, 8));
    if (entries.length != 1 ||
        !{'text', 'tx3g'}.contains(entries.single.type)) {
      return const [];
    }
    final scale = _u32(mdhd, mdhd[0] == 1 ? 20 : 12);
    if (scale == 0) _invalid();
    final sizesBox = stbl.child('stsz')?.data;
    final timesBox = stbl.child('stts')?.data;
    final chunksBox = stbl.child('stsc')?.data;
    final offsetsBox = stbl.child('stco') ?? stbl.child('co64');
    if (sizesBox == null ||
        timesBox == null ||
        chunksBox == null ||
        offsetsBox == null) {
      _invalid();
    }
    final count = _u32(sizesBox, 8);
    if (count > _maxChapters) _invalid();
    final fixed = _u32(sizesBox, 4);
    final sizes = List.generate(
      count,
      (i) => fixed == 0 ? _u32(sizesBox, 12 + i * 4) : fixed,
    );
    final times = <int>[];
    var time = 0;
    final timeCount = _u32(timesBox, 4);
    if (timeCount > _maxChapters) _invalid();
    for (var i = 0; i < timeCount; i++) {
      final repeats = _u32(timesBox, 8 + i * 8);
      final delta = _u32(timesBox, 12 + i * 8);
      if (repeats > count - times.length || delta == 0) _invalid();
      for (var j = 0; j < repeats; j++) {
        times.add(time);
        time += delta;
      }
    }
    if (times.length != count) _invalid();
    final mappings = <({int first, int samples})>[];
    final mappingCount = _u32(chunksBox, 4);
    if (mappingCount > _maxChapters) _invalid();
    for (var i = 0; i < mappingCount; i++) {
      final first = _u32(chunksBox, 8 + i * 12);
      final samples = _u32(chunksBox, 12 + i * 12);
      if (first < 1 ||
          samples < 1 ||
          (i == 0 ? first != 1 : first <= mappings.last.first)) {
        _invalid();
      }
      if (_u32(chunksBox, 16 + i * 12) != 1) _invalid();
      mappings.add((first: first, samples: samples));
    }
    final offsets = offsetsBox.data;
    final chunkCount = _u32(offsets, 4);
    if (chunkCount > _maxChapters ||
        ((count > 0 || chunkCount > 0) && mappings.isEmpty)) {
      _invalid();
    }
    final result = <AudioChapter>[];
    var sample = 0;
    var mapping = 0;
    var totalText = 0;
    for (var chunk = 1; chunk <= chunkCount; chunk++) {
      while (mapping + 1 < mappings.length &&
          mappings[mapping + 1].first <= chunk) {
        mapping++;
      }
      var position = offsetsBox.type == 'co64'
          ? _u64(offsets, 8 + (chunk - 1) * 8)
          : _u32(offsets, 8 + (chunk - 1) * 4);
      final samples = mappings[mapping].samples;
      if (samples > count - sample) _invalid();
      for (var j = 0; j < samples; j++) {
        final size = sizes[sample];
        totalText += size;
        if (size < 2 || totalText > _maxMetadata) _invalid();
        final bytes = _readAt(file, position, size, length);
        final textLength = ByteData.sublistView(bytes).getUint16(0);
        if (textLength > size - 2) _invalid();
        final text = bytes.sublist(2, textLength + 2);
        final String title;
        if (text.length >= 2 &&
            ((text[0] == 0xfe && text[1] == 0xff) ||
                (text[0] == 0xff && text[1] == 0xfe))) {
          if (text.length.isOdd) _invalid();
          final data = ByteData.sublistView(Uint8List.fromList(text));
          final endian = text[0] == 0xfe ? Endian.big : Endian.little;
          title = String.fromCharCodes([
            for (var n = 2; n < text.length; n += 2) data.getUint16(n, endian),
          ]);
        } else {
          title = utf8.decode(text);
        }
        result.add(
          AudioChapter(
            title: title,
            start: Duration(microseconds: _microseconds(times[sample], scale)),
          ),
        );
        position += size;
        sample++;
      }
    }
    if (sample != count) _invalid();
    return _validate(result);
  }
  return const [];
}

int _microseconds(int ticks, int scale) {
  final value = BigInt.from(ticks) * BigInt.from(1000000) ~/ BigInt.from(scale);
  if (value > BigInt.from(0x7fffffffffffffff)) _invalid();
  return value.toInt();
}
