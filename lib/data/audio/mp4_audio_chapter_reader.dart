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

/// Media3 的碎片 MP4 定位依赖 sidx；尾部 mfra 不会生成可定位映射。
/// 只跳读顶层盒头，不读取音频载荷，也不根据文件扩展名直接判定不可定位。
Future<bool> mp4AudioSupportsAndroidSeeking(Uri uri) async {
  if (uri.scheme != 'file') return true;
  final name = uri.toFilePath();
  return Isolate.run(() {
    final file = File(name).openSync();
    try {
      final length = file.lengthSync();
      var mp4 = false;
      var fragmented = false;
      var indexed = false;
      // 长书可有超过一万段；每盒至少8字节，只读盒头的内存占用恒定。
      try {
        for (final box in _fileBoxes(file, length, maxBoxes: length ~/ 8)) {
          // ftyp 前允许填充或厂商盒，不能只检查文件第一个盒。
          mp4 |= box.type == 'ftyp';
          indexed |= box.type == 'sidx';
          fragmented |= box.type == 'moof';
          if (mp4 && indexed) return true;
        }
      } on FormatException {
        if (mp4) rethrow;
        // MP3 等格式不是 MP4 盒流，仍由原生解码器验证，保留原定位能力。
        return true;
      }
      return !mp4 || !fragmented;
    } finally {
      file.closeSync();
    }
  });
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
    for (final box in _fileBoxes(file, length)) {
      if (box.type == 'moov') {
        if (box.size - box.headerSize > _maxMetadata) _invalid();
        final moov = _Box(
          'moov',
          _readAt(
            file,
            box.offset + box.headerSize,
            box.size - box.headerSize,
            length,
          ),
        );
        // Nero 的单字节数量最多 255；有 QuickTime 完整目录时优先使用它。
        final quickTime = _quickTime(moov, file, length);
        if (quickTime.isNotEmpty) return quickTime;
        final nero = moov.child('udta')?.child('chpl');
        return nero == null ? const [] : _nero(nero.data);
      }
    }
    return const [];
  } finally {
    file.closeSync();
  }
}

Iterable<({String type, int offset, int size, int headerSize})> _fileBoxes(
  RandomAccessFile file,
  int length, {
  int maxBoxes = _maxChapters,
}) sync* {
  var offset = 0;
  var count = 0;
  while (offset < length) {
    if (++count > maxBoxes) _invalid();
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
    yield (
      type: latin1.decode(header.sublist(4)),
      offset: offset,
      size: size,
      headerSize: headerSize,
    );
    offset += size;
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
    final edits = track.child('edts')?.child('elst')?.data;
    final timeline = edits == null ? null : _chapterTimeline(moov, edits);
    if (edits != null && timeline == null) return const [];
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
        final title = _chapterTitle(_readAt(file, position, size, length));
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
    final fragments = _fragmentSamples(
      moov,
      file,
      length,
      _u32(tkhd, tkhd[0] == 1 ? 20 : 12),
      time,
      _maxChapters - count,
    );
    if (fragments == null) return const [];
    for (final fragment in fragments) {
      totalText += fragment.size;
      if (fragment.size < 2 || totalText > _maxMetadata) _invalid();
      final title = _chapterTitle(
        _readAt(file, fragment.position, fragment.size, length),
      );
      if (times.isNotEmpty && fragment.time <= times.last) _invalid();
      times.add(fragment.time);
      result.add(
        AudioChapter(
          title: title,
          start: Duration(microseconds: _microseconds(fragment.time, scale)),
        ),
      );
      final end = _checkedTicks(fragment.time, fragment.duration);
      if (end > time) time = end;
    }
    return _validate(
      timeline == null
          ? result
          : _mapEdits(result, times, time, scale, timeline),
    );
  }
  return const [];
}

String _chapterTitle(Uint8List bytes) {
  if (bytes.length < 2) _invalid();
  final textLength = ByteData.sublistView(bytes).getUint16(0);
  if (textLength > bytes.length - 2) _invalid();
  final text = Uint8List.sublistView(bytes, 2, textLength + 2);
  if (text.length >= 2 &&
      ((text[0] == 0xfe && text[1] == 0xff) ||
          (text[0] == 0xff && text[1] == 0xfe))) {
    if (text.length.isOdd) _invalid();
    final data = ByteData.sublistView(text);
    final endian = text[0] == 0xfe ? Endian.big : Endian.little;
    return String.fromCharCodes([
      for (var n = 2; n < text.length; n += 2) data.getUint16(n, endian),
    ]);
  }
  return utf8.decode(text);
}

typedef _FragmentSample = ({int position, int size, int time, int duration});

int _checkedTicks(int time, int delta) {
  final result = BigInt.from(time) + BigInt.from(delta);
  if (result < BigInt.zero || result > BigInt.from(0x7fffffffffffffff)) {
    _invalid();
  }
  return result.toInt();
}

List<_FragmentSample>? _fragmentSamples(
  _Box moov,
  RandomAccessFile file,
  int length,
  int trackId,
  int initialTime,
  int remaining,
) {
  final mvex = moov.child('mvex');
  if (mvex == null) return const [];
  final defaults = mvex.children
      .where((box) => box.type == 'trex' && _u32(box.data, 4) == trackId)
      .toList();
  if (defaults.length != 1) return null;
  final trex = defaults.single.data;
  if (trex.length != 24) _invalid();
  if (_u32(trex, 0) != 0 || _u32(trex, 8) != 1) return null;
  final samples = <_FragmentSample>[];
  var decodeEnd = initialTime;
  var metadata = moov.data.length;
  for (final box in _fileBoxes(file, length)) {
    if (box.type != 'moof') continue;
    metadata += box.size - box.headerSize;
    if (metadata > _maxMetadata) _invalid();
    final moof = _Box(
      'moof',
      _readAt(
        file,
        box.offset + box.headerSize,
        box.size - box.headerSize,
        length,
      ),
    );
    var trafIndex = 0;
    for (final traf in moof.children.where((box) => box.type == 'traf')) {
      final firstTraf = trafIndex++ == 0;
      final tfhd = traf.child('tfhd')?.data;
      if (tfhd == null) _invalid();
      if (_u32(tfhd, 4) != trackId) continue;
      final flags = _u32(tfhd, 0);
      if (flags & ~0x03003b != 0) return null;
      var cursor = 8;
      final int base;
      if (flags & 1 != 0) {
        base = _u64(tfhd, cursor);
        cursor += 8;
      } else if (flags & 0x020000 != 0 || firstTraf) {
        base = box.offset;
      } else {
        // 后续 traf 的隐式基址依赖其他轨的数据布局，尚不猜测该组合。
        return null;
      }
      if (flags & 2 != 0) {
        if (_u32(tfhd, cursor) != 1) return null;
        cursor += 4;
      }
      var duration = _u32(trex, 12);
      var size = _u32(trex, 16);
      if (flags & 8 != 0) {
        duration = _u32(tfhd, cursor);
        cursor += 4;
      }
      if (flags & 16 != 0) {
        size = _u32(tfhd, cursor);
        cursor += 4;
      }
      if (flags & 32 != 0) {
        _u32(tfhd, cursor);
        cursor += 4;
      }
      if (cursor != tfhd.length) _invalid();
      var clock = decodeEnd;
      final tfdt = traf.child('tfdt')?.data;
      if (tfdt != null) {
        if (tfdt.isEmpty ||
            tfdt[0] > 1 ||
            tfdt.length != (tfdt[0] == 1 ? 12 : 8)) {
          _invalid();
        }
        clock = tfdt[0] == 1 ? _u64(tfdt, 4) : _u32(tfdt, 4);
      }
      if (clock < decodeEnd) _invalid();
      int? position;
      for (final run in traf.children.where((box) => box.type == 'trun')) {
        final data = run.data;
        if (data.length < 8 || data[0] > 1) _invalid();
        final runFlags = _u32(data, 0) & 0xffffff;
        if (runFlags & ~0xf05 != 0) return null;
        final count = _u32(data, 4);
        if (count > remaining - samples.length ||
            flags & 0x010000 != 0 && count > 0) {
          _invalid();
        }
        var entry = 8;
        if (runFlags & 1 != 0) {
          _u32(data, entry);
          position = base + ByteData.sublistView(data).getInt32(entry);
          entry += 4;
        } else if (position == null) {
          if (flags & 1 == 0) {
            if (count > 0) return null;
          } else {
            position = base;
          }
        }
        if (runFlags & 4 != 0) {
          _u32(data, entry);
          entry += 4;
        }
        var stride = 0;
        for (final flag in [0x100, 0x200, 0x400, 0x800]) {
          if (runFlags & flag != 0) stride += 4;
        }
        if (data.length != entry + count * stride) _invalid();
        for (var i = 0; i < count; i++) {
          final sampleDuration = runFlags & 0x100 != 0
              ? _u32(data, entry)
              : duration;
          if (runFlags & 0x100 != 0) entry += 4;
          final sampleSize = runFlags & 0x200 != 0 ? _u32(data, entry) : size;
          if (runFlags & 0x200 != 0) entry += 4;
          if (runFlags & 0x400 != 0) entry += 4;
          if (runFlags & 0x800 != 0) {
            _u32(data, entry);
            entry += 4;
          }
          if (sampleDuration == 0 || sampleSize < 2) _invalid();
          samples.add((
            position: position!,
            size: sampleSize,
            // 章节与普通 stts 路径保持同一 DTS 时钟；CTO 不改章节定位。
            time: clock,
            duration: sampleDuration,
          ));
          position += sampleSize;
          clock = _checkedTicks(clock, sampleDuration);
        }
      }
      decodeEnd = clock;
    }
  }
  return samples;
}

typedef _ChapterTimeline = ({
  int movieScale,
  List<({int duration, int mediaTime})> edits,
});

_ChapterTimeline? _chapterTimeline(_Box moov, Uint8List bytes) {
  if (bytes.length < 8 || bytes[0] > 1) _invalid();
  final count = _u32(bytes, 4);
  final stride = bytes[0] == 1 ? 20 : 12;
  if (count > _maxChapters || bytes.length != 8 + count * stride) _invalid();
  if (count == 0) return null;
  final edits = <({int duration, int mediaTime})>[];
  final data = ByteData.sublistView(bytes);
  for (var i = 0; i < count; i++) {
    final offset = 8 + i * stride;
    final duration = bytes[0] == 1 ? _u64(bytes, offset) : _u32(bytes, offset);
    final mediaTime = bytes[0] == 1
        ? data.getInt64(offset + 8)
        : data.getInt32(offset + 4);
    if (mediaTime < -1) _invalid();
    // 非正常速度与驻留编辑继续明确降级，不猜测播放器的时间换算。
    if (_u32(bytes, offset + stride - 4) != 0x10000) return null;
    edits.add((duration: duration, mediaTime: mediaTime));
  }
  final movie = moov.child('mvhd')?.data;
  if (movie == null || movie.isEmpty || movie[0] > 1) _invalid();
  final scale = _u32(movie, movie[0] == 1 ? 20 : 12);
  if (scale == 0) _invalid();
  return (movieScale: scale, edits: edits);
}

List<AudioChapter> _mapEdits(
  List<AudioChapter> chapters,
  List<int> times,
  int mediaEnd,
  int mediaScale,
  _ChapterTimeline timeline,
) {
  final result = <AudioChapter>[];
  final movieScale = BigInt.from(timeline.movieScale);
  final scale = BigInt.from(mediaScale);
  final denominator = movieScale * scale;
  var presentation = BigInt.zero;
  var lastSample = -1;
  BigInt? lastEnd;
  for (final edit in timeline.edits) {
    final duration = BigInt.from(edit.duration);
    final unbounded = timeline.edits.length == 1 && edit.duration == 0;
    if (edit.mediaTime >= 0 && (edit.duration > 0 || unbounded)) {
      // 找到裁剪起点正在显示的章节，不能只保留起点落在区间内的章节标题。
      var low = 0;
      var high = times.length;
      while (low < high) {
        final middle = (low + high) ~/ 2;
        final end = middle + 1 < times.length ? times[middle + 1] : mediaEnd;
        if (end <= edit.mediaTime) {
          low = middle + 1;
        } else {
          high = middle;
        }
      }
      final origin = BigInt.from(edit.mediaTime) * movieScale;
      final limit = unbounded
          ? BigInt.from(mediaEnd) * movieScale
          : origin + duration * scale;
      for (var i = low; i < times.length; i++) {
        final start = BigInt.from(times[i]) * movieScale;
        if (start >= limit) break;
        final end =
            BigInt.from(i + 1 < times.length ? times[i + 1] : mediaEnd) *
            movieScale;
        final mappedStart =
            presentation * scale + (start > origin ? start : origin) - origin;
        final mappedEnd =
            presentation * scale + (end < limit ? end : limit) - origin;
        // 连续编辑切开同一章节时合并，不人为增加重复章节标记；空编辑间隔保留。
        if (lastSample != i || lastEnd != mappedStart) {
          if (result.length >= _maxChapters) _invalid();
          final microseconds =
              mappedStart * BigInt.from(1000000) ~/ denominator;
          if (microseconds < BigInt.zero ||
              microseconds > BigInt.from(0x7fffffffffffffff)) {
            _invalid();
          }
          result.add(
            AudioChapter(
              title: chapters[i].title,
              start: Duration(microseconds: microseconds.toInt()),
            ),
          );
        }
        lastSample = i;
        lastEnd = mappedEnd;
      }
    }
    presentation += duration;
  }
  return result;
}

int _microseconds(int ticks, int scale) {
  final value = BigInt.from(ticks) * BigInt.from(1000000) ~/ BigInt.from(scale);
  if (value > BigInt.from(0x7fffffffffffffff)) _invalid();
  return value.toInt();
}

// 元数据与章节共用盒边界校验；跳过音频载荷，只读取有界 moov。
Map<String, List<Uint8List>> readMp4AudioTags(String name) {
  final file = File(name).openSync();
  try {
    final length = file.lengthSync();
    for (final box in _fileBoxes(file, length)) {
      if (box.type != 'moov') continue;
      if (box.size - box.headerSize > _maxMetadata) _invalid();
      final moov = _Box(
        'moov',
        _readAt(
          file,
          box.offset + box.headerSize,
          box.size - box.headerSize,
          length,
        ),
      );
      final meta = moov.child('udta')?.child('meta') ?? moov.child('meta');
      if (meta == null || meta.data.length < 4) return {};
      final ilst = _Box(
        'meta',
        Uint8List.sublistView(meta.data, 4),
      ).child('ilst');
      if (ilst == null) return {};
      final result = <String, List<Uint8List>>{};
      for (final item in ilst.children) {
        var key = item.type;
        if (key == '----') {
          final name = item.child('name');
          final mean = item.child('mean');
          if (name == null ||
              name.data.length < 4 ||
              mean == null ||
              mean.data.length < 4 ||
              utf8.decode(mean.data.sublist(4), allowMalformed: true) !=
                  'com.apple.iTunes') {
            continue;
          }
          key = utf8
              .decode(name.data.sublist(4), allowMalformed: true)
              .toUpperCase();
        }
        for (final data in item.children.where(
          (child) => child.type == 'data',
        )) {
          if (data.data.length >= 8) {
            (result[key] ??= []).add(Uint8List.sublistView(data.data, 8));
          }
        }
      }
      return result;
    }
    return {};
  } finally {
    file.closeSync();
  }
}
