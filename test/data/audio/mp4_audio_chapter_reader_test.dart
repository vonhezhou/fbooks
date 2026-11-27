import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fbooks/data/audio/mp4_audio_chapter_reader.dart';
import 'package:flutter_test/flutter_test.dart';

// 自生成 12 秒正弦波 AAC，FFmpeg -map_chapters 写入三章；仅测试夹具，
// 应用与测试运行均不依赖 FFmpeg。夹具同时含 Nero chpl 和 QuickTime text 章节。
void main() {
  late Directory root;
  late Uint8List bytes;
  final reader = Mp4AudioChapterReader();
  setUp(() async {
    root = await Directory.systemTemp.createTemp('fbooks-mp4-chapters-test-');
    bytes = await File('test/fixtures/audio/chapters.m4b').readAsBytes();
  });
  tearDown(() => root.delete(recursive: true));

  Future<Uri> write([String name = 'book.m4b']) async {
    final file = File('${root.path}/$name');
    await file.writeAsBytes(bytes);
    final reference = Platform.environment['FBOOKS_AUDIO_REFERENCE_DIRECTORY'];
    if (reference != null && name.startsWith('reference-')) {
      await File('$reference/$name').writeAsBytes(bytes);
    }
    return file.uri;
  }

  int tag(String value, {bool last = false}) {
    final matches = <int>[];
    for (var i = 0; i <= bytes.length - 4; i++) {
      if (latin1.decode(bytes.sublist(i, i + 4)) == value) matches.add(i);
    }
    return last ? matches.last : matches.first;
  }

  void hide(String name) =>
      bytes.setRange(tag(name), tag(name) + 4, ascii.encode('free'));
  void u32(int offset, int value) =>
      ByteData.sublistView(bytes).setUint32(offset, value);

  test('真实 Nero 章节包含中文标题与精确时间，文件字节不变', () async {
    hide('chap');
    final file = await write();
    final chapters = await reader.read(file);
    expect(chapters.map((c) => c.title), ['开篇', 'Chapter two', '尾声']);
    expect(chapters.map((c) => c.start.inMilliseconds), [0, 3000, 7000]);
    expect(await File.fromUri(file).readAsBytes(), bytes);
  });

  test('无 Nero 时按 QuickTime 引用和样本表读取相同章节', () async {
    hide('chpl');
    final chapters = await reader.read(await write('quicktime.m4a'));
    expect(chapters.map((c) => c.title), ['开篇', 'Chapter two', '尾声']);
    expect(chapters.map((c) => c.start.inMilliseconds), [0, 3000, 7000]);
  });

  test('QuickTime 支持 co64 偏移和扩展长度 moov', () async {
    hide('chpl');
    bytes = _wideOffsets(bytes);
    final chapters = await reader.read(await write());
    expect(chapters.map((c) => c.start.inMilliseconds), [0, 3000, 7000]);
    expect(chapters.last.title, '尾声');
  });

  test('完整 QuickTime 目录优先于较短的 Nero 目录', () async {
    bytes[tag('chpl') + 12] = 1;
    expect(await reader.read(await write()), hasLength(3));
  });

  test('QuickTime 章节标题支持 UTF16 BOM，保留其余 UTF8 标题', () async {
    hide('chpl');
    final title = utf8.encode('开篇');
    final offset = bytes.indexOf(title.first);
    expect(bytes.sublist(offset, offset + title.length), title);
    bytes.setRange(offset, offset + 6, [0xfe, 0xff, 0x5f, 0x00, 0x7b, 0xc7]);
    final chapters = await reader.read(await write());
    expect(chapters.first.title, '开篇');
    expect(chapters[1].title, 'Chapter two');
  });

  test('无章节、非 MP4 和非本地 URI 返回空目录', () async {
    hide('chpl');
    hide('chap');
    expect(await reader.read(await write()), isEmpty);
    expect(await reader.read(await write('book.mp3')), isEmpty);
    expect(
      await reader.read(Uri.parse('https://example.test/book.m4b')),
      isEmpty,
    );
  });

  test('截断容器与超出边界的 box 拒绝解析', () async {
    bytes = Uint8List.fromList(bytes.sublist(0, bytes.length - 1));
    await expectLater(reader.read(await write()), throwsFormatException);
    bytes = Uint8List.fromList([
      0,
      0,
      0,
      1,
      ...ascii.encode('moov'),
      ...List.filled(8, 255),
    ]);
    await expectLater(reader.read(await write()), throwsFormatException);
  });

  test('Nero 非递增时间与缺失标题拒绝解析', () async {
    hide('chap');
    final chpl = tag('chpl');
    final first = chpl + 4 + 8 + 1;
    final second = first + 8 + 1 + bytes[first + 8];
    bytes.setRange(second, second + 8, List.filled(8, 0));
    await expectLater(reader.read(await write()), throwsFormatException);
    bytes[first + 8] = 255;
    await expectLater(reader.read(await write()), throwsFormatException);
  });

  test('QuickTime 样本偏移越界与过量样本在读取前拒绝', () async {
    hide('chpl');
    final stco = tag('stco', last: true);
    final original = Uint8List.fromList(bytes);
    u32(stco + 12, bytes.length + 1);
    await expectLater(reader.read(await write()), throwsFormatException);
    bytes = original;
    u32(tag('stsz', last: true) + 12, 0xffffffff);
    await expectLater(reader.read(await write()), throwsFormatException);
  });

  test('QuickTime 非零媒体起点保留裁剪时正在播放的章节', () async {
    hide('chpl');
    final edit = tag('elst', last: true);
    u32(
      edit + 16,
      ByteData.sublistView(bytes).getUint32(tag('mdhd', last: true) + 16),
    );
    final chapters = await reader.read(await write());
    expect(chapters.map((chapter) => chapter.title), [
      '开篇',
      'Chapter two',
      '尾声',
    ]);
    expect(chapters.map((chapter) => chapter.start.inMilliseconds), [
      0,
      2000,
      6000,
    ]);
  });

  for (final wide in [false, true]) {
    test('QuickTime 编辑重排保留电影顺序和裁剪活动章节 wide=$wide', () async {
      hide('chpl');
      final movieScale = ByteData.sublistView(bytes)
          .getUint32(tag('mvhd') + 16);
      final mediaScale = ByteData.sublistView(bytes)
          .getUint32(tag('mdhd', last: true) + 16);
      bytes = _chapterEdits(bytes, [
        (3 * movieScale, 7 * mediaScale),
        (4 * movieScale, 0),
      ], wide: wide);
      final chapters = await reader.read(await write());
      expect(chapters.map((chapter) => chapter.title), [
        '尾声',
        '开篇',
        'Chapter two',
      ]);
      expect(chapters.map((chapter) => chapter.start.inMilliseconds), [
        0,
        3000,
        6000,
      ]);
    });

    test('QuickTime 连续编辑切开同章不增加重复标记 wide=$wide', () async {
      hide('chpl');
      final movieScale = ByteData.sublistView(bytes)
          .getUint32(tag('mvhd') + 16);
      final mediaScale = ByteData.sublistView(bytes)
          .getUint32(tag('mdhd', last: true) + 16);
      bytes = _chapterEdits(bytes, [
        (4 * movieScale, 0),
        (8 * movieScale, 4 * mediaScale),
      ], wide: wide);
      final chapters = await reader.read(await write());
      expect(chapters.map((chapter) => chapter.title), [
        '开篇',
        'Chapter two',
        '尾声',
      ]);
      expect(chapters.map((chapter) => chapter.start.inMilliseconds), [
        0,
        3000,
        7000,
      ]);
    });
  }

  test('QuickTime v1 电影与媒体头及空编辑使用各自时基', () async {
    hide('chpl');
    final scale = ByteData.sublistView(bytes).getUint32(tag('mvhd') + 16);
    bytes = _chapterEdits(
      bytes,
      [(2 * scale, -1), (12 * scale, 0)],
      wide: true,
      wideHeaders: true,
    );
    final chapters = await reader.read(await write());
    expect(chapters.map((chapter) => chapter.start.inMilliseconds), [
      2000,
      5000,
      9000,
    ]);
  });

  test('QuickTime 非正常速度明确降级，负媒体时间和零电影时基拒绝', () async {
    hide('chpl');
    final original = Uint8List.fromList(bytes);
    bytes = _chapterEdits(original, [(1000, 0)], rate: 0x20000);
    expect(await reader.read(await write()), isEmpty);
    bytes = _chapterEdits(original, [(1000, -2)]);
    await expectLater(reader.read(await write()), throwsFormatException);
    bytes = original;
    u32(tag('mvhd') + 16, 0);
    await expectLater(reader.read(await write()), throwsFormatException);
  });

  test('QuickTime 编辑数量、截断和电影时间溢出在有界内拒绝', () async {
    hide('chpl');
    final original = Uint8List.fromList(bytes);
    u32(tag('elst', last: true) + 8, 10001);
    await expectLater(reader.read(await write()), throwsFormatException);
    bytes = Uint8List.fromList(original);
    u32(tag('elst', last: true) + 8, 2);
    await expectLater(reader.read(await write()), throwsFormatException);
    bytes = _chapterEdits(original, [
      (0x7fffffffffffffff, -1),
      (1000, 0),
    ], wide: true);
    await expectLater(reader.read(await write()), throwsFormatException);
  });

  test('真实碎片化 MP4 缺少 Nero 时仍按 QuickTime fragment 读取完整目录', () async {
    bytes = await File('test/fixtures/audio/chapters-fragmented.m4b')
        .readAsBytes();
    expect(tag('moof'), greaterThan(0));
    final file = await write('fragmented.m4b');
    final chapters = await reader.read(file);
    expect(chapters.map((chapter) => chapter.title), [
      '开篇',
      'Chapter two',
      '尾声',
    ]);
    expect(chapters.map((chapter) => chapter.start.inMilliseconds), [
      0,
      3000,
      7000,
    ]);
    expect(await File.fromUri(file).readAsBytes(), bytes);
    hide('chpl');
    expect(
      (await reader.read(await write('fragmented-without-nero.m4b')))
          .map((chapter) => chapter.start.inMilliseconds),
      [0, 3000, 7000],
    );
  });

  for (final variant in [
    'explicit-base-v0',
    'trex-defaults',
    'split-runs',
    'implicit-runs',
    'no-tfdt',
    'unsigned-cto',
    'signed-cto',
    'negative-cto',
  ]) {
    test('QuickTime 碎片样本按 $variant 读取章节', () async {
      bytes = await File('test/fixtures/audio/chapters-fragmented.m4b')
          .readAsBytes();
      hide('chpl');
      bytes = _fragmentVariant(bytes, variant);
      final file = await write('reference-$variant.m4b');
      final chapters = await reader.read(file);
      final expected = variant == 'signed-cto'
          ? [1000, 4000, 8000]
          : [0, 3000, 7000];
      expect(
        chapters.map((chapter) => chapter.start.inMilliseconds),
        variant == 'trex-defaults' ? [0] : expected,
      );
      expect(
        chapters.map((chapter) => chapter.title),
        variant == 'trex-defaults' ? ['开篇'] : ['开篇', 'Chapter two', '尾声'],
      );
      expect(await File.fromUri(file).readAsBytes(), bytes);
    });
  }

  for (final corruption in [
    'offset',
    'count',
    'duration',
    'text-budget',
    'decode-overflow',
  ]) {
    test('QuickTime 碎片 $corruption 拒绝且不影响下一次读取', () async {
      bytes = await File('test/fixtures/audio/chapters-fragmented.m4b')
          .readAsBytes();
      hide('chpl');
      final valid = Uint8List.fromList(bytes);
      final run = tag('trun', last: true);
      switch (corruption) {
        case 'offset':
          u32(run + 12, bytes.length + 1);
        case 'count':
          u32(run + 8, 10001);
        case 'duration':
          u32(run + 16, 0);
        case 'text-budget':
          u32(run + 20, 32 * 1024 * 1024 + 1);
        case 'decode-overflow':
          ByteData.sublistView(bytes)
              .setUint64(tag('tfdt', last: true) + 8, 0x7fffffffffffffff);
      }
      await expectLater(reader.read(await write()), throwsFormatException);
      bytes = valid;
      expect(
        await reader.read(await write('recovered-fragment.m4b')),
        hasLength(3),
      );
    });
  }

  test('后续 traf 无明确基址时保留 Nero 降级，不猜测其他轨媒体布局', () async {
    bytes = await File('test/fixtures/audio/chapters-fragmented.m4b')
        .readAsBytes();
    final header = tag('tfhd', last: true);
    u32(
      header + 4,
      ByteData.sublistView(bytes).getUint32(header + 4) & ~0x020000,
    );
    expect(await reader.read(await write()), hasLength(3));
    hide('chpl');
    expect(await reader.read(await write()), isEmpty);
  });

  test('QuickTime 碎片章节与空编辑前导组合保持电影时间', () async {
    bytes = await File('test/fixtures/audio/chapters-fragmented.m4b')
        .readAsBytes();
    hide('chpl');
    final scale = ByteData.sublistView(bytes).getUint32(tag('mvhd') + 16);
    bytes = _chapterEdits(bytes, [(scale, -1), (12 * scale, 0)], wide: true);
    final chapters = await reader.read(
      await write('reference-fragment-edits.m4b'),
    );
    expect(chapters.map((chapter) => chapter.start.inMilliseconds), [
      1000,
      4000,
      8000,
    ]);
  });

  for (final wide in [false, true]) {
    test('QuickTime 单条零时长编辑覆盖后续全部碎片 wide=$wide', () async {
      bytes = await File('test/fixtures/audio/chapters-fragmented.m4b')
          .readAsBytes();
      hide('chpl');
      bytes = _chapterEdits(bytes, [(0, 0)], wide: wide);
      final chapters = await reader.read(
        await write('reference-zero-edit-$wide.m4b'),
      );
      expect(chapters.map((chapter) => chapter.start.inMilliseconds), [
        0,
        3000,
        7000,
      ]);
    });
  }

  test('有效空编辑前导按电影时基映射章节，不影响后续普通文件读取', () async {
    bytes = await File('test/fixtures/audio/chapters-complex-edits.m4b')
        .readAsBytes();
    final file = await write('reference-complex-edits.m4b');
    final edit = tag('elst', last: true);
    final data = ByteData.sublistView(bytes);
    expect(data.getUint32(edit + 8), 2);
    // Empty edit duration uses the movie timescale, not a fixed millisecond unit.
    expect(data.getUint32(edit + 12), data.getUint32(tag('mvhd') + 16));
    expect(data.getInt32(edit + 16), -1);
    expect(
      (await reader.read(file)).map((chapter) => chapter.start.inMilliseconds),
      [1000, 4000, 8000],
    );
    expect(await File.fromUri(file).readAsBytes(), bytes);
    bytes = await File('test/fixtures/audio/chapters.m4b').readAsBytes();
    expect(await reader.read(await write('ordinary.m4b')), hasLength(3));
  });

  test('文件读取失败可使用同一 reader 重试', () async {
    final file = Uri.file('${root.path}/book.m4b');
    await expectLater(reader.read(file), throwsA(isA<FileSystemException>()));
    await write();
    expect(await reader.read(file), hasLength(3));
  });
}

Uint8List _chapterEdits(
  Uint8List source,
  List<(int, int)> edits, {
  bool wide = false,
  bool wideHeaders = false,
  int rate = 0x10000,
  bool chapter = false,
}) {
  Uint8List child(Uint8List bytes, String type) {
    var offset = 0;
    while (offset < bytes.length) {
      final size = ByteData.sublistView(bytes).getUint32(offset);
      if (ascii.decode(bytes.sublist(offset + 4, offset + 8)) == type) {
        return Uint8List.sublistView(bytes, offset + 8, offset + size);
      }
      offset += size;
    }
    throw StateError('Fixture box missing: $type');
  }

  final output = BytesBuilder();
  var offset = 0;
  while (offset < source.length) {
    final size = ByteData.sublistView(source).getUint32(offset);
    final type = ascii.decode(source.sublist(offset + 4, offset + 8));
    var data = Uint8List.sublistView(source, offset + 8, offset + size);
    if (type == 'trak' || {'moov', 'edts', 'mdia'}.contains(type)) {
      var inChapter = chapter;
      if (type == 'trak') {
        inChapter =
            ascii.decode(child(child(data, 'mdia'), 'hdlr').sublist(8, 12)) !=
            'soun';
        if (inChapter &&
            !_fixtureBoxes(data).any((box) => box.type == 'edts')) {
          data = Uint8List.fromList([
            ...data,
            ..._fixtureBox('edts', _fixtureBox('elst', Uint8List(8))),
          ]);
        }
      }
      data = _chapterEdits(
        data,
        edits,
        wide: wide,
        wideHeaders: wideHeaders,
        rate: rate,
        chapter: inChapter,
      );
    } else if (type == 'elst' && chapter) {
      final stride = wide ? 20 : 12;
      final editData = ByteData(8 + edits.length * stride)
        ..setUint8(0, wide ? 1 : 0)
        ..setUint32(4, edits.length);
      for (var i = 0; i < edits.length; i++) {
        final start = 8 + i * stride;
        if (wide) {
          editData.setUint64(start, edits[i].$1);
          editData.setInt64(start + 8, edits[i].$2);
        } else {
          editData.setUint32(start, edits[i].$1);
          editData.setInt32(start + 4, edits[i].$2);
        }
        editData.setUint32(start + stride - 4, rate);
      }
      data = editData.buffer.asUint8List();
    } else if (wideHeaders && (type == 'mvhd' || type == 'mdhd' && chapter)) {
      final old = ByteData.sublistView(data);
      final header = ByteData(data.length + 12)
        ..setUint8(0, 1)
        ..setUint64(4, old.getUint32(4))
        ..setUint64(12, old.getUint32(8))
        ..setUint32(20, old.getUint32(12))
        ..setUint64(24, old.getUint32(16));
      header.buffer.asUint8List().setRange(
        32,
        header.lengthInBytes,
        data.sublist(20),
      );
      data = header.buffer.asUint8List();
    }
    final header = ByteData(8)..setUint32(0, data.length + 8);
    header.buffer.asUint8List().setRange(4, 8, ascii.encode(type));
    output.add(header.buffer.asUint8List());
    output.add(data);
    offset += size;
  }
  return output.takeBytes();
}

Iterable<({String type, Uint8List data, int offset})> _fixtureBoxes(
  Uint8List bytes,
) sync* {
  var offset = 0;
  while (offset < bytes.length) {
    final size = ByteData.sublistView(bytes).getUint32(offset);
    if (size < 8 || size > bytes.length - offset) {
      throw StateError('Unexpected fixture box');
    }
    yield (
      type: ascii.decode(bytes.sublist(offset + 4, offset + 8)),
      data: Uint8List.sublistView(bytes, offset + 8, offset + size),
      offset: offset,
    );
    offset += size;
  }
}

Uint8List _fixtureBox(String type, Uint8List bytes) {
  final header = ByteData(8)..setUint32(0, bytes.length + 8);
  header.buffer.asUint8List().setRange(4, 8, ascii.encode(type));
  return Uint8List.fromList([...header.buffer.asUint8List(), ...bytes]);
}

Uint8List _fragmentVariant(Uint8List source, String variant) {
  Uint8List rewrite(
    Uint8List data, {
    int? moofStart,
    bool chapter = false,
    int offsetDelta = 0,
    bool patchOffsets = false,
  }) {
    final output = BytesBuilder();
    for (final box in _fixtureBoxes(data)) {
      var payload = box.data;
      if (box.type == 'moov' || box.type == 'mvex') {
        payload = rewrite(payload);
      } else if (box.type == 'trex' &&
          ByteData.sublistView(payload).getUint32(4) == 2 &&
          variant == 'trex-defaults') {
        payload = Uint8List.fromList(payload);
        ByteData.sublistView(payload)
          ..setUint32(12, 132300)
          ..setUint32(16, 20);
      } else if (box.type == 'moof') {
        final first = rewrite(payload, moofStart: box.offset);
        payload = rewrite(
          first,
          offsetDelta: first.length - payload.length,
          patchOffsets: true,
        );
      } else if (box.type == 'traf') {
        final header = _fixtureBoxes(payload)
            .firstWhere((box) => box.type == 'tfhd');
        payload = rewrite(
          payload,
          moofStart: moofStart,
          chapter: ByteData.sublistView(header.data).getUint32(4) == 2,
          offsetDelta: offsetDelta,
          patchOffsets: patchOffsets,
        );
      } else if (patchOffsets &&
          box.type == 'trun' &&
          ByteData.sublistView(payload).getUint32(0) & 1 != 0) {
        payload = Uint8List.fromList(payload);
        final view = ByteData.sublistView(payload);
        view.setInt32(8, view.getInt32(8) + offsetDelta);
      } else if (!patchOffsets &&
          chapter &&
          box.type == 'tfhd' &&
          variant == 'explicit-base-v0') {
        final header = ByteData(16)
          ..setUint32(0, 0x39)
          ..setUint32(4, 2)
          ..setUint64(8, moofStart!);
        payload = Uint8List.fromList([
          ...header.buffer.asUint8List(),
          ...payload.sublist(8),
        ]);
      } else if (!patchOffsets &&
          chapter &&
          box.type == 'tfhd' &&
          variant == 'trex-defaults') {
        final header = ByteData(12)
          ..setUint32(0, 0x020020)
          ..setUint32(4, 2)
          ..setUint32(8, 0x02000000);
        payload = header.buffer.asUint8List();
      } else if (!patchOffsets && chapter && box.type == 'tfdt') {
        if (variant == 'no-tfdt') continue;
        if (variant == 'explicit-base-v0') {
          payload = Uint8List(8);
        } else if (variant == 'signed-cto') {
          payload = Uint8List.fromList(payload);
          ByteData.sublistView(payload).setUint64(4, 44100);
        }
      } else if (!patchOffsets && chapter && box.type == 'trun') {
        if (variant == 'trex-defaults') {
          final header = ByteData(12)
            ..setUint32(0, 1)
            ..setUint32(4, 1)
            ..setInt32(8, ByteData.sublistView(payload).getInt32(8));
          payload = header.buffer.asUint8List();
        } else if (variant == 'split-runs' || variant == 'implicit-runs') {
          final first = Uint8List.fromList(payload.sublist(0, 20));
          ByteData.sublistView(first).setUint32(4, 1);
          final explicit = variant == 'split-runs';
          final second = ByteData(explicit ? 28 : 24)
            ..setUint32(0, explicit ? 0x301 : 0x300)
            ..setUint32(4, 2);
          if (explicit) {
            second.setInt32(8, ByteData.sublistView(payload).getInt32(8) + 20);
          }
          second.buffer.asUint8List().setRange(
            explicit ? 12 : 8,
            explicit ? 28 : 24,
            payload.sublist(20),
          );
          output.add(_fixtureBox('trun', first));
          output.add(_fixtureBox('trun', second.buffer.asUint8List()));
          continue;
        } else if (variant.endsWith('cto')) {
          final signed = variant != 'unsigned-cto';
          final header = ByteData(12)
            ..setUint32(0, (signed ? 0x01000000 : 0) | 0xb01)
            ..setUint32(4, 3)
            ..setInt32(8, ByteData.sublistView(payload).getInt32(8));
          final entries = BytesBuilder()..add(header.buffer.asUint8List());
          for (var i = 0; i < 3; i++) {
            entries.add(payload.sublist(12 + i * 8, 20 + i * 8));
            final offset = ByteData(4)..setInt32(0, signed ? -22050 : 22050);
            entries.add(offset.buffer.asUint8List());
          }
          payload = entries.takeBytes();
        }
      }
      output.add(_fixtureBox(box.type, payload));
    }
    return output.takeBytes();
  }

  return rewrite(source);
}

Uint8List _wideOffsets(Uint8List source) {
  final output = BytesBuilder();
  var offset = 0;
  while (offset < source.length) {
    final size = ByteData.sublistView(source).getUint32(offset);
    var type = ascii.decode(source.sublist(offset + 4, offset + 8));
    var data = Uint8List.sublistView(source, offset + 8, offset + size);
    if ({'moov', 'trak', 'mdia', 'minf', 'stbl'}.contains(type)) {
      data = _wideOffsets(data);
    } else if (type == 'stco') {
      final count = ByteData.sublistView(data).getUint32(4);
      final wide = ByteData(8 + count * 8)..setUint32(4, count);
      for (var i = 0; i < count; i++) {
        wide.setUint64(
          8 + i * 8,
          ByteData.sublistView(data).getUint32(8 + i * 4),
        );
      }
      type = 'co64';
      data = wide.buffer.asUint8List();
    }
    final header = ByteData(type == 'moov' ? 16 : 8);
    header.setUint32(0, type == 'moov' ? 1 : 8 + data.length);
    header.buffer.asUint8List().setRange(4, 8, ascii.encode(type));
    if (type == 'moov') header.setUint64(8, 16 + data.length);
    output.add(header.buffer.asUint8List());
    output.add(data);
    offset += size;
  }
  return output.takeBytes();
}
