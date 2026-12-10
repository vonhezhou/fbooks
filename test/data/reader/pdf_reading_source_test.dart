import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:fbooks/data/reader/epub_source_snapshots.dart';
import 'package:fbooks/data/reader/pdf_reading_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('PDF fixed input hashes exactly the consumed bytes and serializes concurrent random reads', () async {
    final root = await Directory.systemTemp.createTemp('fbooks-pdf-input-');
    addTearDown(() => root.delete(recursive: true));
    final original = Uint8List.fromList(List.generate(200000, (i) => i % 251));
    final file = await File('${root.path}/original.pdf').writeAsBytes(original);
    final snapshots = EpubSourceSnapshots(Directory('${root.path}/inputs'));
    final source = await PdfReadingSource.open(file, snapshots: snapshots);
    addTearDown(source.close);
    expect(source.identity!.sha256, sha256.convert(original).toString());
    await file.writeAsBytes([1, 2, 3]);
    final buffers = [for (var i = 0; i < 8; i++) Uint8List(4096)];
    await Future.wait([
      for (var i = 0; i < buffers.length; i++)
        source.read(buffers[i], i * 17011, buffers[i].length),
    ]);
    for (var i = 0; i < buffers.length; i++) {
      expect(buffers[i], original.sublist(i * 17011, i * 17011 + 4096));
    }
    final last = Uint8List(30);
    final reading = source.read(last, original.length - 30, 30);
    final closing = source.close();
    await reading;
    await closing;
    expect(last, original.sublist(original.length - 30));
    expect(source.identity, isNull);
    await expectLater(source.read(Uint8List(1), 0, 1), throwsStateError);
    expect(await file.readAsBytes(), [1, 2, 3]);
    expect(
      (await snapshots.root.list().toList()).whereType<Directory>(),
      isEmpty,
    );
  });

  test(
    'unused and invalid PDF inputs release only their own snapshot',
    () async {
      final root = await Directory.systemTemp.createTemp('fbooks-pdf-unused-');
      addTearDown(() => root.delete(recursive: true));
      final file = await File('${root.path}/source.pdf')
          .writeAsBytes([10, 20, 30]);
      final snapshots = EpubSourceSnapshots(Directory('${root.path}/inputs'));
      final first = await PdfReadingSource.open(file, snapshots: snapshots);
      final other = await PdfReadingSource.open(file, snapshots: snapshots);
      addTearDown(other.close);
      await expectLater(first.read(Uint8List(1), 2, 2), throwsRangeError);
      await first.releaseIfUnused();
      expect(first.identity, isNull);
      final buffer = Uint8List(3);
      expect(await other.read(buffer, 0, 3), 3);
      expect(buffer, [10, 20, 30]);
      expect(
        (await snapshots.root.list().toList()).whereType<Directory>().where(
          (entry) => entry.path
              .split(Platform.pathSeparator)
              .last
              .startsWith('.input-'),
        ),
        hasLength(1),
      );
      await other.close();
      expect(await file.readAsBytes(), [10, 20, 30]);
      await expectLater(
        PdfReadingSource.open(
          File('${root.path}/missing.pdf'),
          snapshots: snapshots,
        ),
        throwsA(isA<FileSystemException>()),
      );
      expect(
        (await snapshots.root.list().toList()).whereType<Directory>(),
        isEmpty,
      );
    },
  );
}
