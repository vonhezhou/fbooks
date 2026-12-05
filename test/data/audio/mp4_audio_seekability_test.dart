import 'dart:io';
import 'dart:typed_data';

import 'package:fbooks/data/audio/mp4_audio_chapter_reader.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _box(String type, [List<int> payload = const []]) =>
    Uint8List.fromList([
      ...((ByteData(4)..setUint32(0, payload.length + 8)).buffer.asUint8List()),
      ...type.codeUnits,
      ...payload,
    ]);

void main() {
  late Directory root;
  setUp(
    () async => root = await Directory.systemTemp.createTemp('audio-index-'),
  );
  tearDown(() => root.delete(recursive: true));

  Future<Uri> file(String name, List<int> bytes) async =>
      (await File('${root.path}/$name').writeAsBytes(bytes)).uri;

  test(
    'real fragmented fixture has no Android seek index; regular MP4 does',
    () async {
      expect(
        await mp4AudioSupportsAndroidSeeking(
          File('test/fixtures/audio/chapters-fragmented.m4b').absolute.uri,
        ),
        isFalse,
      );
      expect(
        await mp4AudioSupportsAndroidSeeking(
          File('test/fixtures/audio/chapters-complex-edits.m4b').absolute.uri,
        ),
        isTrue,
      );
    },
  );

  test(
    'mfra alone cannot make fragmented media seekable, regardless of extension',
    () async {
      final uri = await file('misnamed.mp3', [
        ..._box('ftyp'),
        ..._box('moov'),
        ..._box('moof'),
        ..._box('mdat', [1, 2]),
        ..._box('mfra'),
      ]);
      expect(await mp4AudioSupportsAndroidSeeking(uri), isFalse);
      final normal = await file('normal.m4b', [
        ..._box('ftyp'),
        ..._box('moov'),
        ..._box('mdat', [1, 2]),
      ]);
      expect(await mp4AudioSupportsAndroidSeeking(normal), isTrue);
      final mp3 = await file('audio.mp3', [73, 68, 51, 4, 0, 0, 0, 0]);
      expect(await mp4AudioSupportsAndroidSeeking(mp3), isTrue);
    },
  );

  test('a segment index is recognized before or after fragments', () async {
    for (final before in [true, false]) {
      final uri = await file('indexed-$before.m4b', [
        ..._box('ftyp'),
        if (before) ..._box('sidx', List.filled(36, 0)),
        ..._box('moof'),
        ..._box('mdat'),
        if (!before) ..._box('sidx', List.filled(36, 0)),
      ]);
      expect(await mp4AudioSupportsAndroidSeeking(uri), isTrue);
    }
  });

  test(
    'leading padding and vendor boxes cannot bypass start-only protection',
    () async {
      final prefixes = [
        _box('free', List.filled(16, 0)),
        _box('skip'),
        _box('wide'),
        _box('uuid', List.filled(16, 0)),
        Uint8List.fromList([
          0,
          0,
          0,
          1,
          ...'free'.codeUnits,
          0,
          0,
          0,
          0,
          0,
          0,
          0,
          24,
          ...List.filled(8, 0),
        ]),
      ];
      for (var i = 0; i < prefixes.length; i++) {
        final uri = await file('padded-$i.m4b', [
          ...prefixes[i],
          ..._box('ftyp'),
          ..._box('moov'),
          ..._box('moof'),
          ..._box('mdat'),
        ]);
        expect(
          await mp4AudioSupportsAndroidSeeking(uri),
          isFalse,
          reason: 'prefix $i',
        );
        final indexed = await file('indexed-padded-$i.m4b', [
          ...prefixes[i],
          ..._box('ftyp'),
          ..._box('sidx', List.filled(36, 0)),
          ..._box('moof'),
          ..._box('mdat'),
        ]);
        expect(await mp4AudioSupportsAndroidSeeking(indexed), isTrue);
      }
    },
  );

  test('non-MP4 bytes after a padding-shaped header retain the original capability', () async {
    final uri = await file('padded-audio.mp3', [
      ..._box('free'),
      73,
      68,
      51,
      4,
      0,
      0,
      0,
      0,
    ]);
    expect(await mp4AudioSupportsAndroidSeeking(uri), isTrue);
  });

  test('long fragmented books are not limited by chapter count', () async {
    final uri = await file('long.m4b', [
      ..._box('ftyp'),
      ..._box('moof'),
      for (var i = 0; i < 10001; i++) ..._box('mdat'),
    ]);
    expect(await mp4AudioSupportsAndroidSeeking(uri), isFalse);
  });

  test(
    'invalid box lengths reject inspection without accepting a false index',
    () async {
      final uri = await file('broken.m4b', [
        ..._box('ftyp'),
        0,
        0,
        0,
        32,
        ...'sidx'.codeUnits,
      ]);
      await expectLater(
        mp4AudioSupportsAndroidSeeking(uri),
        throwsFormatException,
      );
    },
  );
}
