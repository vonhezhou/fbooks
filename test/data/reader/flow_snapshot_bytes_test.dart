import 'dart:io';
import 'dart:math' as math;

import 'package:fbooks/data/reader/flow_snapshot_bytes.dart';
import 'package:flutter_test/flutter_test.dart';

// 仅替代不受控的文件读取边界，预算与读取算法使用正式实现。
class _Input extends Fake implements RandomAccessFile {
  _Input(this.declaredLength, this.content, {this.maxChunk = 2});
  final int declaredLength;
  final List<int> content;
  final int maxChunk;
  int offset = 0;
  int reads = 0;
  @override
  Future<int> length() async => declaredLength;
  @override
  Future<int> readInto(List<int> buffer, [int start = 0, int? end]) async {
    reads++;
    final count = math.min(
      math.min((end ?? buffer.length) - start, maxChunk),
      content.length - offset,
    );
    buffer.setRange(start, start + count, content, offset);
    offset += count;
    return count;
  }
}

void main() {
  group('snapshot worker boundary', () {
    late Directory root;
    late File file;
    setUp(() async {
      root = await Directory.systemTemp.createTemp('fbooks-snapshot-worker-');
      file = File('${root.path}/chapter.json');
    });
    tearDown(() => root.delete(recursive: true));

    Future<List<int>?> read({int limit = 4}) => readFlowSnapshotFile(
      file.path,
      directories: [root.path],
      maxBytes: limit,
    );

    test(
      'worker preserves exact and empty files and reports missing output',
      () async {
        expect(await read(), isNull);
        await file.writeAsBytes([0, 1, 128, 255]);
        expect(await read(), [0, 1, 128, 255]);
        await file.writeAsBytes([]);
        expect(await read(limit: 0), isEmpty);
      },
    );

    test(
      'worker rejects oversize output and reads a corrected file',
      () async {
        await file.writeAsBytes([1, 2, 3, 4, 5]);
        await expectLater(read(), throwsFormatException);
        await file.writeAsBytes([1]);
        expect(await read(), [1]);
      },
    );

    test('worker rejects symlinks to an otherwise valid chapter', () async {
      final target = File('${root.path}/target.json');
      await target.writeAsBytes([1]);
      await Link(file.path).create(target.path);
      await expectLater(read(), throwsFormatException);
    });

    test(
      'worker rejects a linked snapshot directory before reading its payload',
      () async {
        final actual = Directory('${root.path}/actual');
        await actual.create();
        await File('${actual.path}/chapter.json').writeAsBytes([1]);
        final linked = Link('${root.path}/linked');
        await linked.create(actual.path);
        await expectLater(
          readFlowSnapshotFile(
            '${linked.path}/chapter.json',
            directories: [root.path, linked.path],
            maxBytes: 4,
          ),
          throwsFormatException,
        );
      },
    );
  });
  test(
    'partial reads continue through EOF rather than accepting a valid prefix',
    () async {
      final input = _Input(4, [1, 2, 3, 4], maxChunk: 1);
      expect(await readFlowSnapshotBytes(input, maxBytes: 4), [1, 2, 3, 4]);
      expect(input.reads, 5);
    },
  );
  test('a growing file is rejected using at most the original length plus one byte', () async {
    final input = _Input(2, [1, 2, 3, 4, 5]);
    await expectLater(
      readFlowSnapshotBytes(input, maxBytes: 4),
      throwsFormatException,
    );
    expect(input.offset, 3);
  });
  test('oversize metadata is rejected before payload reads', () async {
    final input = _Input(5, []);
    await expectLater(
      readFlowSnapshotBytes(input, maxBytes: 4),
      throwsFormatException,
    );
    expect(input.reads, 0);
  });
  test('empty and shortened files reach the caller for its normal digest validation', () async {
    expect(await readFlowSnapshotBytes(_Input(0, []), maxBytes: 0), isEmpty);
    expect(await readFlowSnapshotBytes(_Input(4, [1, 2]), maxBytes: 4), [1, 2]);
  });
}
