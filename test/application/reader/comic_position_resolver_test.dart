import 'package:fbooks/application/reader/comic_position_resolver.dart';
import 'package:fbooks/domain/reading/comic_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ComicDocument document(
    List<String> fingerprints, {
    String revision = 'new',
  }) => ComicDocument(
    publicationId: 'book',
    revision: revision,
    pages: [
      for (final (index, fingerprint) in fingerprints.indexed)
        ComicPageDescriptor(
          index: index,
          name: '$index.png',
          fingerprint: fingerprint,
        ),
    ],
  );

  test(
    'finds a moved page beyond the first group after insertion or rename',
    () {
      final book = document([
        'inserted',
        'a',
        'b',
        'c',
        'd',
        'e',
        'f',
        'target',
      ]);
      expect(
        resolveComicPosition(
          book,
          const ComicPageLocator(
            6,
            documentRevision: 'old',
            pageFingerprint: 'target',
          ),
        ),
        7,
      );
    },
  );

  test(
    'keeps the original duplicate when revision and original page match',
    () {
      final book = document(['a', 'repeat', 'repeat']);
      expect(
        resolveComicPosition(
          book,
          const ComicPageLocator(
            2,
            documentRevision: 'new',
            pageFingerprint: 'repeat',
          ),
        ),
        2,
      );
    },
  );

  test(
    'requires a unique match after revision changes or revision is absent',
    () {
      for (final revision in ['old', null]) {
        expect(
          resolveComicPosition(
            document(['a', 'repeat', 'repeat']),
            ComicPageLocator(
              2,
              documentRevision: revision,
              pageFingerprint: 'repeat',
            ),
          ),
          isNull,
        );
      }
      expect(
        resolveComicPosition(
          document(['a']),
          const ComicPageLocator(
            0,
            documentRevision: 'old',
            pageFingerprint: 'missing',
          ),
        ),
        isNull,
      );
    },
  );

  test(
    'validates the original page even when stored revision is unchanged',
    () {
      expect(
        resolveComicPosition(
          document(['other', 'target']),
          const ComicPageLocator(
            0,
            documentRevision: 'new',
            pageFingerprint: 'target',
          ),
        ),
        1,
      );
    },
  );

  test('retains old numeric and chapter-relative positions', () {
    expect(
      resolveComicPosition(document(['a', 'b']), const ComicPageLocator(99)),
      1,
    );
    const book = ComicDocument(
      publicationId: 'book',
      pages: [
        ComicPageDescriptor(
          index: 0,
          name: 'a',
          chapterId: 'first',
          chapterPageIndex: 0,
        ),
        ComicPageDescriptor(
          index: 1,
          name: 'b',
          chapterId: 'second',
          chapterPageIndex: 0,
        ),
      ],
    );
    expect(
      resolveComicPosition(
        book,
        const ComicPageLocator(0, chapterId: 'second'),
      ),
      1,
    );
    expect(
      resolveComicPosition(document([]), const ComicPageLocator(0)),
      isNull,
    );
  });
}
