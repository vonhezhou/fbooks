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

  test('不支持的复杂 QuickTime 编辑列表不猜测时间位置', () async {
    hide('chpl');
    final edit = tag('elst', last: true);
    u32(edit + 16, 100);
    expect(await reader.read(await write()), isEmpty);
  });

  test('真实碎片化 MP4 保留 Nero 目录，缺少独立目录时不猜测 fragment 时间', () async {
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
      await reader.read(await write('fragmented-without-nero.m4b')),
      isEmpty,
    );
  });

  test('有效多段章节编辑列表安全返回空目录，不影响后续普通文件读取', () async {
    bytes = await File('test/fixtures/audio/chapters-complex-edits.m4b')
        .readAsBytes();
    final file = await write('complex-edits.m4b');
    final edit = tag('elst', last: true);
    final data = ByteData.sublistView(bytes);
    expect(data.getUint32(edit + 8), 2);
    // Empty edit duration uses the movie timescale, not a fixed millisecond unit.
    expect(data.getUint32(edit + 12), data.getUint32(tag('mvhd') + 16));
    expect(data.getInt32(edit + 16), -1);
    expect(await reader.read(file), isEmpty);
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
