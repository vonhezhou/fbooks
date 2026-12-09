import 'dart:io';
import 'dart:typed_data';

import 'package:fbooks/data/audio/embedded_audio_metadata_reader.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/audio_metadata_fixture.dart';

void main() {
  late Directory root;
  const reader = EmbeddedAudioMetadataReader();
  setUp(() async {
    root = await Directory.systemTemp.createTemp('audio-tags-');
  });
  tearDown(() => root.delete(recursive: true));
  for (final version in [2, 3, 4]) {
    for (final utf16 in [false, true]) {
      test(
        'ID3v2.$version reads title, album, series, ordering and cover utf16=$utf16',
        () async {
          final cover = audioCoverFixture();
          final file = await File('${root.path}/chapter.mp3').writeAsBytes(
            audioTagFixture(
              title: '第一章',
              album: '书名',
              author: '作者',
              series: '系列',
              seriesNumber: '2.5',
              track: 12,
              disc: 2,
              version: version,
              utf16: utf16,
              cover: cover,
            ),
          );
          final metadata = await reader.read(file.uri);
          expect(metadata.title, '第一章');
          expect(metadata.album, '书名');
          expect(metadata.authors, ['作者']);
          expect(metadata.series, '系列');
          expect(metadata.seriesNumber, '2.5');
          expect(metadata.trackNumber, 12);
          expect(metadata.discNumber, 2);
          expect(metadata.cover!.bytes, cover);
          expect(metadata.cover!.mediaType, 'image/png');
        },
      );
    }
  }
  test(
    'JPEG artwork uses the decoder jpg format and standard image/jpeg MIME',
    () async {
      final bytes = await File('assets/images/default_audiobook_cover.jpg')
          .readAsBytes();
      final cover = await validateAudioCover(bytes);
      expect(cover, isNotNull);
      expect(cover!.fileName, 'audio-cover.jpg');
      expect(cover.mediaType, 'image/jpeg');
      expect(cover.bytes, bytes);
    },
  );
  test('ID3 unsynchronisation is removed before reading frame sizes', () async {
    final file = await File('${root.path}/unsync.mp3').writeAsBytes(
      audioTagFixture(utf16: true, unsync: true, cover: audioCoverFixture()),
    );
    final metadata = await reader.read(file.uri);
    expect(metadata.album, 'Book');
    expect(metadata.cover, isNotNull);
  });
  test(
    'MP4 skips a sparse audio payload and reads tail metadata with artwork',
    () async {
      final file = File('${root.path}/book.m4b');
      final stream = await file.open(mode: FileMode.write);
      const size = 64 * 1024 * 1024;
      await stream.writeFrom(
        audioBox('ftyp', [...'M4B '.codeUnits, 0, 0, 0, 0]),
      );
      await stream.writeFrom([
        (size >> 24) & 255,
        (size >> 16) & 255,
        (size >> 8) & 255,
        size & 255,
        ...'mdat'.codeUnits,
      ]);
      await stream.setPosition(16 + size);
      await stream.writeFrom(mp4TagFixture(cover: audioCoverFixture()));
      await stream.close();
      final metadata = await reader.read(file.uri);
      expect(metadata.title, '第一章');
      expect(metadata.album, '第一卷');
      expect(metadata.series, '冒险系列');
      expect(metadata.seriesNumber, '1.5');
      expect(metadata.trackNumber, 2);
      expect(metadata.cover, isNotNull);
    },
  );
  test('bad artwork preserves text tags; truncated and oversized tags are optional', () async {
    final badArt = await File('${root.path}/bad-art.mp3')
        .writeAsBytes(audioTagFixture(cover: Uint8List.fromList([1, 2, 3])));
    final metadata = await reader.read(badArt.uri);
    expect(metadata.album, 'Book');
    expect(metadata.cover, isNull);
    for (final bytes in [
      Uint8List.fromList([73, 68, 51, 3, 0, 0, 127, 127, 127, 127]),
      Uint8List.fromList([73, 68, 51, 4, 0, 0, 0, 0, 1, 0, 84]),
    ]) {
      final file = await File('${root.path}/bad.mp3').writeAsBytes(bytes);
      expect((await reader.read(file.uri)).album, isNull);
    }
    final broken = await File('${root.path}/bad.m4a')
        .writeAsBytes([0, 0, 0, 3, 109, 111, 111, 118]);
    expect((await reader.read(broken.uri)).cover, isNull);
  });
}
