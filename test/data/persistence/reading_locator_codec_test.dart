import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
