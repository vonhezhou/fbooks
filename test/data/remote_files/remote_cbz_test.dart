import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/data/remote_files/remote_comic_reader.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/data/remote_files/remote_cbz.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('completed prefetch survives disk eviction once but never bypasses version checks', () async {
    final archive = Archive()
      ..addFile(ArchiveFile.bytes('1.jpg', Uint8List.fromList([1])))
      ..addFile(ArchiveFile.bytes('2.jpg', Uint8List.fromList([2])));
    final data = Uint8List.fromList(ZipEncoder().encode(archive));
    var changed = false;
    Future<Uint8List> read(int offset, int length) async {
      if (changed) throw RemoteFileFailure.changed;
      return Uint8List.sublistView(data, offset, offset + length);
    }

    final cbz = await RemoteCbz.open(data.length, read);
    final root = await Directory.systemTemp.createTemp('prefetch');
    addTearDown(() => root.delete(recursive: true));
    final session = RemoteComicSession(
      cbz,
      cbz.document('book'),
      read,
      MansouImportCancellation(),
      RemotePageCache(() async => root, limit: 0),
      Uri.parse('test:book'),
    );
    await session.prefetch(0);
    changed = true;
    expect(await session.readPage(0), [1]);
    changed = false;
    await session.prefetch(1);
    changed = true;
    await expectLater(session.readPage(0), throwsA(RemoteFileFailure.changed));
    await expectLater(session.readPage(1), throwsA(RemoteFileFailure.changed));
    await session.close();
  });

  test('cancelled cache publication leaves no partial page and survives a new cache instance', () async {
    final root = await Directory.systemTemp.createTemp('remote-cache');
    addTearDown(() => root.delete(recursive: true));
    RemotePageCache cache() => RemotePageCache(() async => root, limit: 4);
    final first = cache();
    await first.put('original', Uint8List.fromList([1, 2]), () {});
    var checks = 0;
    await expectLater(
      first.put('other', Uint8List(2), () {
        if (++checks == 2) throw const MansouImportCancelled();
      }),
      throwsA(isA<MansouImportCancelled>()),
    );
    expect(await root.list().length, 1);
    final restarted = cache();
    expect(await restarted.get('other'), isNull);
    expect(await restarted.get('original'), [1, 2]);
    await restarted.put('next', Uint8List(2), () {});
    await restarted.get('original');
    await restarted.put('third', Uint8List(2), () {});
    expect(await restarted.get('next'), isNull);
    expect(await restarted.get('original'), [1, 2]);
  });

  test(
    'same length replacement cannot reuse the original page index',
    () async {
      Future<RemoteCbz> open(int color) async {
        final archive = Archive()
          ..addFile(
            ArchiveFile.bytes('1.jpg', Uint8List.fromList([1, 2, color]))
              ..compression = CompressionType.none,
          );
        final bytes = Uint8List.fromList(ZipEncoder().encode(archive));
        return RemoteCbz.open(
          bytes.length,
          (off, n) async => Uint8List.sublistView(bytes, off, off + n),
        );
      }

      final original = await open(0);
      final replaced = await open(1);
      expect(replaced.digest, isNot(original.digest));
      expect(
        replaced.document('book').revision,
        isNot(original.document('book').revision),
      );
    },
  );

  test('a page cannot consume a following non-image entry, even with a forged local name length', () async {
    final archive = Archive()
      ..addFile(
        ArchiveFile.bytes('1.jpg', Uint8List.fromList([1, 2, 3]))
          ..compression = CompressionType.none,
      )
      ..addFile(ArchiveFile.bytes('meta.txt', Uint8List(100)));
    final bytes = Uint8List.fromList(ZipEncoder().encode(archive));
    final view = ByteData.sublistView(bytes);
    final central = view.getUint32(bytes.length - 6, Endian.little);
    final second =
        central +
        46 +
        view.getUint16(central + 28, Endian.little) +
        view.getUint16(central + 30, Endian.little) +
        view.getUint16(central + 32, Endian.little);
    final boundary = view.getUint32(second + 42, Endian.little);
    final cbz = await RemoteCbz.open(
      bytes.length,
      (o, n) async => Uint8List.sublistView(bytes, o, o + n),
    );
    view.setUint16(26, boundary - 30, Endian.little);
    await expectLater(
      cbz.page('1.jpg', (o, n) async {
        expect(o + n, lessThanOrEqualTo(boundary));
        return Uint8List.sublistView(bytes, o, o + n);
      }),
      throwsA(RemoteFileFailure.invalidFile),
    );
  });

  test('large local metadata does not inflate the image range', () async {
    final name = '${'x' * 5000}.jpg';
    final archive = Archive()
      ..addFile(
        ArchiveFile.bytes(name, Uint8List.fromList([7, 8]))
          ..compression = CompressionType.none,
      );
    final bytes = Uint8List.fromList(ZipEncoder().encode(archive));
    final cbz = await RemoteCbz.open(
      bytes.length,
      (o, n) async => Uint8List.sublistView(bytes, o, o + n),
    );
    final lengths = <int>[];
    expect(
      await cbz.page(name, (o, n) async {
        lengths.add(n);
        return Uint8List.sublistView(bytes, o, o + n);
      }),
      [7, 8],
    );
    expect(lengths, [30, 2]);
  });

  test('large CBZ reads a bounded tail and selected pages, rejects bad CRC and offsets', () async {
    final random = Random(3);
    final archive = Archive();
    for (var i = 0; i < 12; i++) {
      archive.addFile(
        ArchiveFile.bytes(
          '$i.jpg',
          Uint8List.fromList(List.generate(100000, (_) => random.nextInt(256))),
        ),
      );
    }
    final bytes = Uint8List.fromList(ZipEncoder().encode(archive));
    var transferred = 0;
    var calls = 0;
    Future<Uint8List> read(int off, int len) async {
      calls++;
      transferred += len;
      return Uint8List.sublistView(bytes, off, off + len);
    }

    final comic = await RemoteCbz.open(bytes.length, read);
    for (final name in ['0.jpg', '7.jpg', '11.jpg']) {
      expect(await comic.page(name, read), archive.findFile(name)!.content);
    }
    expect(transferred, lessThan(bytes.length ~/ 3));
    expect(calls, 4, reason: "one tail and three complete entries");
    final view = ByteData.sublistView(bytes);
    final central = view.getUint32(bytes.length - 6, Endian.little);
    view.setUint32(central + 16, 0, Endian.little);
    final corrupted = await RemoteCbz.open(bytes.length, read);
    await expectLater(
      corrupted.page('0.jpg', read),
      throwsA(RemoteFileFailure.changed),
    );
    view.setUint32(central + 42, central, Endian.little);
    await expectLater(
      RemoteCbz.open(bytes.length, read),
      throwsA(RemoteFileFailure.invalidFile),
    );
  });
}
