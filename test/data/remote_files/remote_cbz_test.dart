import 'dart:io';
import 'dart:math';

import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/data/remote_files/remote_comic_reader.dart';

import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:fbooks/application/remote_files/remote_file_source.dart';
import 'package:fbooks/data/remote_files/remote_cbz.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
    Future<Uint8List> read(int off, int len) async {
      transferred += len;
      return Uint8List.sublistView(bytes, off, off + len);
    }

    final comic = await RemoteCbz.open(bytes.length, read);
    for (final name in ['0.jpg', '7.jpg', '11.jpg']) {
      expect(await comic.page(name, read), archive.findFile(name)!.content);
    }
    expect(transferred, lessThan(bytes.length ~/ 3));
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
