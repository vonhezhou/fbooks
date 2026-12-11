import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fbooks/application/reader/annotation_difference_source.dart';
import 'package:fbooks/application/reader/flow_annotation_evidence_reader.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/pdf_annotation_evidence_reader.dart';
import 'package:fbooks/data/reader/pdf_annotation_ranges.dart';
import 'package:fbooks/data/reader/pdf_reading_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/publication/publication_version.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/content_difference.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:pdfrx/pdfrx.dart';

class LocalAnnotationDifferenceSources {
  const LocalAnnotationDifferenceSources(this.flow);
  final FlowReadingSessionFactory flow;

  Future<AnnotationDifferenceSource> open(
    Publication publication,
    PublicationVersion version,
  ) async {
    final location = version.location;
    if (location == null || location.scheme != 'file') {
      throw StateError('The retained original is unavailable');
    }
    final AnnotationDifferenceSource source;
    if (version.format == PublicationFormat.pdf) {
      final input = await PdfReadingSource.open(File.fromUri(location));
      try {
        final document = await input.documentRef.loadDocument((_, [_]) {});
        source = _PdfSource(publication.id, input, document);
      } catch (_) {
        await input.close();
        rethrow;
      }
    } else {
      source = _FlowSource(
        await flow.open(
          Publication(
            id: publication.id,
            title: publication.title,
            source: publication.source,
            format: version.format,
            assets: [
              PublicationAsset(
                id: 'migration-${version.id}',
                publicationId: publication.id,
                kind: PublicationAssetKind.localFile,
                location: location,
              ),
            ],
          ),
        ),
      );
    }
    try {
      final identity = await source.sourceIdentity();
      if (identity?.scope != 'original-file' ||
          identity?.sha256 != version.sha256) {
        throw StateError('Retained original identity changed');
      }
      return source;
    } catch (_) {
      await source.close();
      rethrow;
    }
  }
}

ContentChapterIdentity _identity(ContentChapter chapter) {
  String digest(String value) => sha256.convert(utf8.encode(value)).toString();
  return ContentChapterIdentity(
    index: chapter.index,
    sourceKey:
        chapter.sourceKey != null &&
            !RegExp(r'^chapter:\d+$').hasMatch(chapter.sourceKey!)
        ? chapter.sourceKey
        : null,
    contentIdentity: chapter.text.isEmpty ? '' : digest(chapter.text),
    paragraphIdentities: [
      for (final line in chapter.text.split('\n'))
        if (line.trim().isNotEmpty) digest(line),
    ],
  );
}

class _FlowSource implements AnnotationDifferenceSource {
  _FlowSource(this.session) : evidence = FlowAnnotationEvidenceReader(session);
  final FlowReadingSession session;
  final FlowAnnotationEvidenceReader evidence;
  final _chapters = <int, Future<FlowChapter>>{};
  @override
  String get publicationId => session.document.publicationId;
  @override
  Future<AnnotationSourceIdentity?> sourceIdentity() =>
      evidence.sourceIdentity();
  @override
  Future<String?> readQuote(ReadingLocator locator) =>
      evidence.readQuote(locator);

  Future<FlowChapter> _chapter(int index) {
    final existing = _chapters.remove(index);
    final pending =
        existing ??
        (session is FlowSearchReadingSession
            ? (session as FlowSearchReadingSession).loadSearchChapter(index)
            : session.loadChapter(index));
    _chapters[index] = pending;
    if (_chapters.length > 2) _chapters.remove(_chapters.keys.first);
    return pending;
  }

  @override
  Future<ContentChapter> chapter(int index) async {
    final loaded = await _chapter(index);
    return ContentChapter(
      index: index,
      text: loaded.text,
      sourceKey: loaded.sourceKey,
      title: loaded.title,
    );
  }

  @override
  Future<List<ContentChapterIdentity>> catalog({
    void Function()? checkCancelled,
  }) async {
    final result = <ContentChapterIdentity>[];
    for (final header in session.document.chapters) {
      checkCancelled?.call();
      result.add(_identity(await chapter(header.index)));
      await Future<void>.delayed(Duration.zero);
    }
    checkCancelled?.call();
    return result;
  }

  @override
  Future<ContentSelection?> selection(ReadingLocator locator) async {
    if (locator is! TextOffsetLocator || await readQuote(locator) == null) {
      return null;
    }
    final text = (await _chapter(locator.chapterIndex)).text;
    final range = locator.textRange!;
    return ContentSelection(
      locator.chapterIndex,
      FlowTextIndex.paragraphOffset(text, range.start),
      FlowTextIndex.paragraphOffset(text, range.end - 1) + 1,
    );
  }

  @override
  Future<ReadingLocator?> locator(ContentSelection selection) async {
    final loaded = await _chapter(selection.chapterIndex);
    if (selection.start < 0 ||
        selection.end <= selection.start ||
        selection.end > loaded.text.length) {
      return null;
    }
    final index = FlowTextIndex(loaded);
    final from = FlowTextIndex.normalizedOffset(loaded.text, selection.start);
    final to = FlowTextIndex.normalizedOffset(loaded.text, selection.end);
    if (from >= to) return null;
    final locator = TextOffsetLocator(
      chapterIndex: selection.chapterIndex,
      offset: 0,
      chapterId: index.chapterKey,
      textRange: index.range(from, to),
    );
    return await readQuote(locator) ==
            loaded.text.substring(selection.start, selection.end)
        ? locator
        : null;
  }

  @override
  Future<void> close() async {
    _chapters.clear();
    await session.close();
  }
}

class _PdfSource implements AnnotationDifferenceSource {
  _PdfSource(this.publicationId, this.input, this.document) {
    evidence = PdfAnnotationEvidenceReader(
      publicationId: publicationId,
      document: document,
      identity: () => input.identity,
      isCurrent: () => !_closed,
    );
  }
  @override
  final String publicationId;
  final PdfReadingSource input;
  final PdfDocument document;
  late final PdfAnnotationEvidenceReader evidence;
  final _pages = <int, Future<PdfPageText>>{};
  bool _closed = false;
  @override
  Future<AnnotationSourceIdentity?> sourceIdentity() async => input.identity;
  @override
  Future<String?> readQuote(ReadingLocator locator) =>
      evidence.readQuote(locator);

  Future<PdfPageText> _page(int index) {
    final pending =
        _pages.remove(index) ?? document.pages[index].loadStructuredText();
    _pages[index] = pending;
    if (_pages.length > 2) _pages.remove(_pages.keys.first);
    return pending;
  }

  @override
  Future<ContentChapter> chapter(int index) async =>
      ContentChapter(index: index, text: (await _page(index)).fullText);

  @override
  Future<List<ContentChapterIdentity>> catalog({
    void Function()? checkCancelled,
  }) async {
    final result = <ContentChapterIdentity>[];
    for (var index = 0; index < document.pages.length; index++) {
      checkCancelled?.call();
      result.add(_identity(await chapter(index)));
      await Future<void>.delayed(Duration.zero);
    }
    checkCancelled?.call();
    return result;
  }

  @override
  Future<ContentSelection?> selection(ReadingLocator locator) async {
    if (locator is! PdfPageLocator ||
        locator.textRanges.length != 1 ||
        await readQuote(locator) == null) {
      return null;
    }
    final range = locator.textRanges.single;
    return ContentSelection(range.pageNumber - 1, range.start, range.end);
  }

  @override
  Future<ReadingLocator?> locator(ContentSelection selection) async {
    final page = await _page(selection.chapterIndex);
    if (selection.start < 0 ||
        selection.end <= selection.start ||
        selection.end > page.fullText.length) {
      return null;
    }
    final locator = PdfPageLocator(
      page.pageNumber,
      textRanges: [
        PdfTextRange(
          pageNumber: page.pageNumber,
          revision: pdfTextRevision(page),
          start: selection.start,
          end: selection.end,
        ),
      ],
    );
    return await readQuote(locator) == null ? null : locator;
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _pages.clear();
    try {
      await document.dispose();
    } finally {
      await input.close();
    }
  }
}
