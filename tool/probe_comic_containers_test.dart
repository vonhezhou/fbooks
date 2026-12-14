import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:fbooks/application/reader/comic_page_index.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;

// FMT-03 能力探针，仅使用自建样本；不打开任何产品格式入口。
class _Stopped implements Exception {}

Uint8List pixel(int red, int blue) => image.encodePng(
  image.Image(width: 1, height: 1)..setPixelRgba(0, 0, red, 0, blue, 255),
);

Uint8List fixture({bool blue = false}) {
  final bytes = pixel(blue ? 0 : 255, blue ? 255 : 0);
  final archive = Archive()
    ..add(ArchiveFile('章节/10.png', bytes.length, bytes))
    ..add(ArchiveFile('章节/2.png', bytes.length, bytes))
    ..add(ArchiveFile('章节/1.png', bytes.length, bytes))
    ..add(
      ArchiveFile.string(
        'ComicInfo.xml',
        '<ComicInfo><Title>自建漫画</Title></ComicInfo>',
      ),
    );
  for (final file in archive.files) {
    file.lastModTime = 0;
  }
  return TarEncoder().encodeBytes(archive);
}

void main() {
  final location = Platform.environment['FBOOKS_COMIC_CONTAINER_REPORT'];
  if (location == null) {
    throw ArgumentError('Set FBOOKS_COMIC_CONTAINER_REPORT');
  }
  final report = File(location);
  final results = <String, Object?>{};
  setUpAll(() async {
    await report.parent.create(recursive: true);
  });

  test(
    'CBT retains Chinese paths, natural page order and source pixels',
    () async {
      final bytes = fixture();
      final source = File.fromUri(report.parent.uri.resolve('owned.cbt'));
      await source.writeAsBytes(bytes);
      final digest = sha256.convert(bytes).toString();
      final stream = InputFileStream(source.path);
      Archive? archive;
      try {
        archive = TarDecoder().decodeStream(stream, verify: true);
        final pages = ComicPageIndex.fromEntryNames(
          archive.files
              .where((entry) => entry.isFile)
              .map((entry) => entry.name),
        );
        expect(pages.map((p) => p.name), ['章节/1.png', '章节/2.png', '章节/10.png']);
        for (final page in pages) {
          final entry = archive.files.singleWhere(
            (entry) => entry.name == page.name,
          );
          final decoded = image.decodeImage(entry.readBytes()!)!;
          expect((decoded.width, decoded.height), (1, 1));
          expect(decoded.getPixel(0, 0).r, 255);
        }
        expect(
          utf8.decode(
            archive.files
                .singleWhere((e) => e.name == 'ComicInfo.xml')
                .readBytes()!,
          ),
          contains('自建漫画'),
        );
        expect(sha256.convert(await source.readAsBytes()).toString(), digest);
        results['basicCbt'] = {
          'pages': pages.length,
          'sourceSha256': digest,
          'sourceUnchanged': true,
          'chineseNames': true,
          'pixelsRetained': true,
        };
      } finally {
        await archive?.clear();
        await stream.close();
      }
    },
  );

  test('strict TAR rejects truncated payload and corrupt header', () {
    final bytes = fixture();
    final corrupt = Uint8List.fromList(bytes)..[0] ^= 1;
    expect(
      () => TarDecoder().decodeBytes(corrupt, verify: true),
      throwsA(isA<ArchiveException>()),
    );
    expect(
      () => TarDecoder().decodeBytes(bytes.sublist(0, 540), verify: true),
      throwsA(isA<ArchiveException>()),
    );
    expect(
      () => TarDecoder().decodeBytes(utf8.encode('not a tar'), verify: true),
      throwsA(isA<ArchiveException>()),
    );
    results['strictErrors'] = [
      'corrupt_header',
      'truncated_payload',
      'invalid_archive',
    ];
  });

  test(
    'stream scan can enforce entry budget and stop without retaining entries',
    () async {
      final entries = Archive();
      for (var i = 0; i < 100; i++) {
        entries.add(ArchiveFile.string('$i.txt', 'owned'));
      }
      final bytes = TarEncoder().encodeBytes(entries);
      final decoder = TarDecoder();
      var seen = 0;
      final output = decoder.decodeBytes(
        bytes,
        verify: true,
        storeData: false,
        keepEntries: false,
        callback: (_) {
          seen++;
        },
      );
      expect(seen, 100);
      expect(output.files, isEmpty);
      expect(decoder.files, isEmpty);
      seen = 0;
      expect(
        () => decoder.decodeBytes(
          bytes,
          verify: true,
          storeData: false,
          keepEntries: false,
          callback: (_) {
            if (++seen == 3) throw _Stopped();
          },
        ),
        throwsA(isA<_Stopped>()),
      );
      expect(seen, 3);
      await output.clear();
      results['streamScan'] = {
        'entries': 100,
        'retainedEntries': 0,
        'callbackStopAt': 3,
        'scope': 'stop at header callback; not a production cancellation implementation',
      };
    },
  );

  test(
    'TAR content identity needs more than names and ZIP-only CRC metadata',
    () async {
      final red = fixture(), blue = fixture(blue: true);
      final a = TarDecoder().decodeBytes(red, verify: true);
      final b = TarDecoder().decodeBytes(blue, verify: true);
      try {
        expect(a.files.map((e) => e.name), b.files.map((e) => e.name));
        expect(a.files.every((e) => e.crc32 == null), isTrue);
        expect(b.files.every((e) => e.crc32 == null), isTrue);
        expect(sha256.convert(red), isNot(sha256.convert(blue)));
        results['identityGap'] = {
          'sameNames': true,
          'noContentCrc': true,
          'differentOriginalSha256': true,
          'existingZipRevisionCannotBeReused': true,
        };
      } finally {
        await a.clear();
        await b.clear();
      }
    },
  );

  tearDownAll(() async {
    await report.writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'archiveVersion': '4.6.0',
        'scope': 'self-generated CBT capability probe only',
        'passed': results.length == 4,
        'results': results,
      }),
    );
  });
}
