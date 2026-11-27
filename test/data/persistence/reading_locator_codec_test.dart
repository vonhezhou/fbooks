import 'dart:convert';

import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TextOffsetLocator part(
    int chapter, {
    String? key,
    int start = 0,
    int end = 3,
  }) => TextOffsetLocator(
    chapterIndex: chapter,
    offset: 0,
    chapterId: key ?? 'chapter:$chapter',
    textRange: TextRange(
      chapterKey: key ?? 'chapter:$chapter',
      revision: 'revision:$chapter',
      start: start,
      end: end,
    ),
  );

  test('one multi-chapter locator round trips each stable range without changing old text-range bytes', () {
    final first = part(2, start: 7, end: 11);
    final second = part(3, end: 4);
    final original = TextMultiChapterLocator([first, second]);
    final oldBefore = ReadingLocatorCodec.encode(first);
    final stored = ReadingLocatorCodec.encode(original);
    expect(stored.type, 'text-multi-range');
    final restored = ReadingLocatorCodec.decode(
      type: stored.type,
      value: stored.value,
    ) as TextMultiChapterLocator;
    expect(restored.ranges.map((p) => p.chapterIndex), [2, 3]);
    expect(restored.ranges.map((p) => p.textRange!.chapterKey), [
      'chapter:2',
      'chapter:3',
    ]);
    expect(restored.ranges.map((p) => p.textRange!.revision), [
      'revision:2',
      'revision:3',
    ]);
    expect(restored.ranges.map((p) => (p.textRange!.start, p.textRange!.end)), [
      (7, 11),
      (0, 4),
    ]);
    expect(ReadingLocatorCodec.encode(first).type, 'text-range');
    expect(ReadingLocatorCodec.encode(first).value, oldBefore.value);
    expect(ReadingLocatorCodec.encode(restored).value, stored.value);
  });

  test('multi-chapter ranges reject unordered, repeated, empty and unsupported source segments', () {
    final cases = [
      [part(1)],
      [part(2), part(1)],
      [part(1), part(1)],
      [part(1, key: 'same'), part(2, key: 'same')],
      [part(1, start: 2, end: 2), part(2)],
      [part(1), TextOffsetLocator(chapterIndex: 2, offset: 0)],
      [
        part(1),
        TextOffsetLocator(
          chapterIndex: 2,
          offset: 0,
          chapterId: 'different',
          textRange: part(2).textRange,
        ),
      ],
      [
        part(1),
        TextOffsetLocator(
          chapterIndex: 2,
          offset: 0,
          textRange: TextRange(
            chapterKey: 'two',
            revision: 'r',
            start: 0,
            end: 1,
            version: 2,
          ),
        ),
      ],
    ];
    for (final ranges in cases) {
      expect(() => TextMultiChapterLocator(ranges), throwsArgumentError);
    }
  });

  test(
    'corrupt multi-chapter payloads fail as format errors before restoration',
    () {
      final first = jsonDecode(
        ReadingLocatorCodec.encode(part(1)).value,
      ) as Map<String, dynamic>;
      final second = jsonDecode(
        ReadingLocatorCodec.encode(part(2)).value,
      ) as Map<String, dynamic>;
      final invalid = [
        {
          'version': 2,
          'chapters': [first, second],
        },
        {
          'version': 1,
          'chapters': [first],
        },
        {
          'version': 1,
          'chapters': [second, first],
        },
        {
          'version': 1,
          'chapters': [
            first,
            {...second, 'key': first['key']},
          ],
        },
        {
          'version': 1,
          'chapters': [
            first,
            {...second, 'end': 0},
          ],
        },
        {
          'version': 1,
          'chapters': [
            first,
            {...second, 'index': -1},
          ],
        },
        {
          'version': 1,
          'chapters': [
            first,
            {...second, 'revision': ''},
          ],
        },
        {
          'version': 1,
          'chapters': [first, 'not a range'],
        },
      ];
      for (final value in invalid) {
        expect(
          () => ReadingLocatorCodec.decode(
            type: 'text-multi-range',
            value: jsonEncode(value),
          ),
          throwsFormatException,
        );
      }
    },
  );

  test('audio clocks round trip stable track identity independently of text and page locators', () {
    final locator = AudioLocator(
      trackId: 'audio-track',
      revision: List.filled(64, 'a').join(),
      position: const Duration(milliseconds: 12345),
    );
    final stored = ReadingLocatorCodec.encode(locator);
    expect(stored.type, 'audio-clock');
    final restored = ReadingLocatorCodec.decode(
      type: stored.type,
      value: stored.value,
    ) as AudioLocator;
    expect(restored.trackId, locator.trackId);
    expect(restored.revision, locator.revision);
    expect(restored.position, locator.position);
    expect(
      () => ReadingLocatorCodec.decode(
        type: 'audio-clock',
        value: '{"track":"x","revision":"invalid","positionMs":-1}',
      ),
      throwsFormatException,
    );
  });

  test(
    'round-trips comic content identity alongside remote chapter identity',
    () {
      const locator = ComicPageLocator(
        2,
        chapterId: 'remote',
        documentRevision: 'revision',
        pageFingerprint: 'zip-crc32-v1:123:40',
      );
      final stored = ReadingLocatorCodec.encode(locator);
      expect(stored.type, 'comic-fingerprint');
      final decoded = ReadingLocatorCodec.decode(
        type: stored.type,
        value: stored.value,
      ) as ComicPageLocator;
      expect(decoded.pageIndex, 2);
      expect(decoded.chapterId, 'remote');
      expect(decoded.documentRevision, 'revision');
      expect(decoded.pageFingerprint, locator.pageFingerprint);
      for (final type in ['comic-page', 'comic-chapter']) {
        final legacy = ReadingLocatorCodec.decode(
          type: type,
          value: type == 'comic-page' ? '2' : '{"chapter":"remote","page":2}',
        ) as ComicPageLocator;
        expect(legacy.pageIndex, 2);
        expect(legacy.pageFingerprint, isNull);
      }
    },
  );

  test('round-trips a comic page locator', () {
    const original = ComicPageLocator(18);

    final stored = ReadingLocatorCodec.encode(original);
    final restored = ReadingLocatorCodec.decode(
      type: stored.type,
      value: stored.value,
    );

    expect(restored, isA<ComicPageLocator>());
    expect((restored as ComicPageLocator).pageIndex, 18);
  });

  test('round-trips a text offset locator', () {
    const original = TextOffsetLocator(chapterIndex: 2, offset: 640);

    final stored = ReadingLocatorCodec.encode(original);
    final restored = ReadingLocatorCodec.decode(
      type: stored.type,
      value: stored.value,
    );

    expect(restored, isA<TextOffsetLocator>());
    final textLocator = restored as TextOffsetLocator;
    expect(textLocator.chapterIndex, 2);
    expect(textLocator.offset, 640);
  });

  test('round-trips a text anchor alongside its legacy pixel offset', () {
    const original = TextOffsetLocator(
      chapterIndex: 2,
      offset: 640,
      paragraphIndex: 3,
      characterOffset: 125,
    );
    final stored = ReadingLocatorCodec.encode(original);
    final restored = ReadingLocatorCodec.decode(
      type: stored.type,
      value: stored.value,
    ) as TextOffsetLocator;
    expect(restored.chapterIndex, 2);
    expect(restored.offset, 640);
    expect(restored.paragraphIndex, 3);
    expect(restored.characterOffset, 125);
  });

  test(
    'round-trips versioned ranges with remote identity and legacy fallback',
    () {
      final original = TextOffsetLocator(
        chapterIndex: 2,
        offset: 640,
        paragraphIndex: 3,
        characterOffset: 12,
        chapterId: 'remote-chapter',
        textRange: TextRange(
          chapterKey: 'remote-chapter',
          revision: 'revision-1',
          start: 100,
          end: 140,
        ),
      );
      final stored = ReadingLocatorCodec.encode(original);
      expect(stored.type, 'text-range');
      final restored = ReadingLocatorCodec.decode(
        type: stored.type,
        value: stored.value,
      ) as TextOffsetLocator;
      expect(
        (
          restored.chapterIndex,
          restored.offset,
          restored.paragraphIndex,
          restored.characterOffset,
        ),
        (2, 640, 3, 12),
      );
      expect(restored.chapterId, 'remote-chapter');
      expect(restored.textRange!.chapterKey, 'remote-chapter');
      expect(restored.textRange!.revision, 'revision-1');
      expect(
        (
          restored.textRange!.start,
          restored.textRange!.end,
          restored.textRange!.version,
        ),
        (100, 140, 1),
      );
    },
  );

  test('keeps old remote chapter and pixel encodings readable', () {
    final remote = ReadingLocatorCodec.decode(
      type: 'text-chapter',
      value: '{"chapter":"remote","index":1,"offset":200,"paragraph":2,"character":3}',
    ) as TextOffsetLocator;
    expect(remote.chapterId, 'remote');
    expect(remote.textRange, isNull);
    final old = ReadingLocatorCodec.decode(
      type: 'text-offset',
      value: '2:640',
    ) as TextOffsetLocator;
    expect((old.chapterIndex, old.offset), (2, 640));
    expect(old.textRange, isNull);
  });

  test('round-trips a PDF page locator', () {
    const original = PdfPageLocator(12);

    final stored = ReadingLocatorCodec.encode(original);
    final restored = ReadingLocatorCodec.decode(
      type: stored.type,
      value: stored.value,
    );

    expect(restored, isA<PdfPageLocator>());
    expect((restored as PdfPageLocator).pageNumber, 12);
  });
}
