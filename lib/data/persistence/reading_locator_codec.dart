import 'dart:convert';

import 'package:fbooks/domain/reading/reading_locator.dart';

class StoredReadingLocator {
  const StoredReadingLocator({required this.type, required this.value});

  final String type;
  final String value;
}

class ReadingLocatorCodec {
  const ReadingLocatorCodec._();

  static StoredReadingLocator encode(ReadingLocator locator) {
    if (locator case PdfPageLocator(:final pageNumber, :final textRanges)
        when textRanges.isNotEmpty) {
      return StoredReadingLocator(
        type: 'pdf-text-range',
        value: jsonEncode({
          'page': pageNumber,
          'ranges': [
            for (final range in textRanges)
              {
                'page': range.pageNumber,
                'revision': range.revision,
                'start': range.start,
                'end': range.end,
                'version': range.version,
              },
          ],
        }),
      );
    }
    if (locator case ComicPageLocator(
      pageFingerprint: final String fingerprint,
    )) {
      return StoredReadingLocator(
        type: 'comic-fingerprint',
        value: jsonEncode({
          'page': locator.pageIndex,
          'chapter': locator.chapterId,
          'revision': locator.documentRevision,
          'fingerprint': fingerprint,
        }),
      );
    }
    if (locator case ComicPageLocator(chapterId: final String chapter)) {
      return StoredReadingLocator(
        type: 'comic-chapter',
        value: jsonEncode({'chapter': chapter, 'page': locator.pageIndex}),
      );
    }
    if (locator case TextOffsetLocator(textRange: final TextRange range)) {
      return StoredReadingLocator(
        type: 'text-range',
        value: jsonEncode({
          'index': locator.chapterIndex,
          'offset': locator.offset,
          'paragraph': locator.paragraphIndex,
          'character': locator.characterOffset,
          'chapter': locator.chapterId,
          'version': range.version,
          'key': range.chapterKey,
          'revision': range.revision,
          'start': range.start,
          'end': range.end,
        }),
      );
    }
    if (locator case TextOffsetLocator(chapterId: final String chapter)) {
      return StoredReadingLocator(
        type: 'text-chapter',
        value: jsonEncode({
          'chapter': chapter,
          'index': locator.chapterIndex,
          'offset': locator.offset,
          'paragraph': locator.paragraphIndex,
          'character': locator.characterOffset,
        }),
      );
    }
    return switch (locator) {
      TextMultiChapterLocator(:final ranges) => StoredReadingLocator(
        type: 'text-multi-range',
        value: jsonEncode({
          'version': 1,
          'chapters': [
            for (final range in ranges) jsonDecode(encode(range).value),
          ],
        }),
      ),
      AudioLocator(:final trackId, :final revision, :final position) =>
        StoredReadingLocator(
          type: 'audio-clock',
          value: jsonEncode({
            'track': trackId,
            'revision': revision,
            'positionMs': position.inMilliseconds,
          }),
        ),
      ComicPageLocator(:final pageIndex) => StoredReadingLocator(
        type: 'comic-page',
        value: '$pageIndex',
      ),
      EpubCfiLocator(:final cfi) => StoredReadingLocator(
        type: 'epub-cfi',
        value: cfi,
      ),
      PdfPageLocator(:final pageNumber) => StoredReadingLocator(
        type: 'pdf-page',
        value: '$pageNumber',
      ),
      TextOffsetLocator(
        :final chapterIndex,
        :final offset,
        :final paragraphIndex,
        :final characterOffset,
      ) =>
        StoredReadingLocator(
          type: 'text-offset',
          value: paragraphIndex == null
              ? '$chapterIndex:$offset'
              : '$chapterIndex:$offset:$paragraphIndex:$characterOffset',
        ),
    };
  }

  static ReadingLocator decode({required String type, required String value}) {
    if (type == 'text-multi-range') {
      final data = jsonDecode(value);
      if (data is! Map<String, dynamic> ||
          data['version'] != 1 ||
          data['chapters'] is! List) {
        throw const FormatException('Invalid multi-chapter reading locator');
      }
      try {
        return TextMultiChapterLocator([
          for (final item in data['chapters'] as List)
            decode(type: 'text-range', value: jsonEncode(item))
                as TextOffsetLocator,
        ]);
      } on ArgumentError {
        throw const FormatException('Invalid multi-chapter reading locator');
      } on TypeError {
        throw const FormatException('Invalid multi-chapter reading locator');
      } on AssertionError {
        throw const FormatException('Invalid multi-chapter reading locator');
      }
    }
    if (type == 'audio-clock') {
      final data = jsonDecode(value) as Map<String, dynamic>;
      final track = data['track'] as String;
      final revision = data['revision'] as String;
      final position = data['positionMs'] as int;
      if (track.isEmpty ||
          !RegExp(r'^[a-f0-9]{64}$').hasMatch(revision) ||
          position < 0) {
        throw const FormatException('Invalid audio reading locator');
      }
      return AudioLocator(
        trackId: track,
        revision: revision,
        position: Duration(milliseconds: position),
      );
    }
    if (type == 'pdf-text-range') {
      final data = jsonDecode(value) as Map<String, dynamic>;
      final ranges = [
        for (final item in data['ranges'] as List<dynamic>)
          PdfTextRange(
            pageNumber: item['page'] as int,
            revision: item['revision'] as String,
            start: item['start'] as int,
            end: item['end'] as int,
            version: item['version'] as int,
          ),
      ];
      final page = data['page'] as int;
      if (page < 1 ||
          ranges.isEmpty ||
          ranges.first.pageNumber != page ||
          ranges.indexed.any(
            (entry) =>
                entry.$1 > 0 &&
                ranges[entry.$1 - 1].pageNumber >= entry.$2.pageNumber,
          )) {
        throw const FormatException('Invalid PDF range locator');
      }
      return PdfPageLocator(page, textRanges: List.unmodifiable(ranges));
    }
    if (type == 'comic-fingerprint') {
      final data = jsonDecode(value) as Map<String, dynamic>;
      return ComicPageLocator(
        data['page'] as int,
        chapterId: data['chapter'] as String?,
        documentRevision: data['revision'] as String?,
        pageFingerprint: data['fingerprint'] as String,
      );
    }
    if (type == 'text-range') {
      final data = jsonDecode(value) as Map<String, dynamic>;
      return TextOffsetLocator(
        chapterIndex: data['index'] as int,
        offset: data['offset'] as int,
        paragraphIndex: data['paragraph'] as int?,
        characterOffset: data['character'] as int?,
        chapterId: data['chapter'] as String?,
        textRange: TextRange(
          chapterKey: data['key'] as String,
          revision: data['revision'] as String,
          start: data['start'] as int,
          end: data['end'] as int,
          version: data['version'] as int,
        ),
      );
    }
    if (type == 'comic-chapter') {
      final data = jsonDecode(value) as Map<String, dynamic>;
      return ComicPageLocator(
        data['page'] as int,
        chapterId: data['chapter'] as String,
      );
    }
    if (type == 'text-chapter') {
      final data = jsonDecode(value) as Map<String, dynamic>;
      return TextOffsetLocator(
        chapterIndex: data['index'] as int,
        offset: data['offset'] as int,
        paragraphIndex: data['paragraph'] as int?,
        characterOffset: data['character'] as int?,
        chapterId: data['chapter'] as String,
      );
    }
    return switch (type) {
      'comic-page' => ComicPageLocator(int.parse(value)),
      'epub-cfi' => EpubCfiLocator(value),
      'pdf-page' => PdfPageLocator(int.parse(value)),
      'text-offset' => _decodeTextOffset(value),
      _ => throw FormatException('Unknown reading locator type: $type'),
    };
  }

  static TextOffsetLocator _decodeTextOffset(String value) {
    final pieces = value.split(':');
    if (pieces.length != 2 && pieces.length != 4) {
      throw FormatException('Invalid text offset locator: $value');
    }

    return TextOffsetLocator(
      chapterIndex: int.parse(pieces[0]),
      offset: int.parse(pieces[1]),
      paragraphIndex: pieces.length == 4 ? int.parse(pieces[2]) : null,
      characterOffset: pieces.length == 4 ? int.parse(pieces[3]) : null,
    );
  }
}
