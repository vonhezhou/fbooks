import 'dart:async';

import 'package:fbooks/application/reader/annotation_resolver.dart';
import 'package:fbooks/data/persistence/annotation_anchor_proof_codec.dart';
import 'package:fbooks/data/reader/pdf_annotation_evidence_reader.dart';
import 'package:fbooks/data/reader/pdf_annotation_ranges.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

class _Document extends Fake implements PdfDocument {
  @override
  late final List<PdfPage> pages = [
    _Page(1, 'a part'),
    _Page(2, 'second page'),
  ];
}

class _Page extends Fake implements PdfPage {
  _Page(this.pageNumber, this.text);
  @override
  final int pageNumber;
  String text;
  bool fail = false;
  int reads = 0;
  Completer<void>? gate;
  @override
  bool get isLoaded => true;
  @override
  Future<PdfPageRawText?> loadText() async {
    reads++;
    await gate?.future;
    if (fail) throw StateError('PDF text unavailable');
    return PdfPageRawText(text, [
      for (var i = 0; i < text.length; i++) PdfRect(i * 10, 20, i * 10 + 9, 0),
    ]);
  }
}

void main() {
  test('all PDF pages share strict proof and same-page extraction; second-page changes invalidate the whole annotation', () async {
    final doc = _Document();
    final source = AnnotationSourceIdentity(
      scope: 'original-file',
      sha256: List.filled(64, 'a').join(),
    );
    var current = true;
    PdfAnnotationEvidenceReader reader() => PdfAnnotationEvidenceReader(
      publicationId: 'book',
      document: doc,
      identity: () => source,
      isCurrent: () => current,
    );
    final texts = [
      for (final page in doc.pages) await page.loadStructuredText(),
    ];
    final locator = pdfSelectionLocator([
      for (final text in texts)
        PdfPageTextRange(pageText: text, start: 0, end: text.fullText.length),
    ]);
    final resolver = AnnotationResolver(
      reader: reader(),
      codec: const JsonAnnotationAnchorProofCodec(),
    );
    final captured = (await resolver.capture(
      publicationId: 'book',
      locator: locator,
    ))!;
    final annotation = ReadingAnnotation(
      id: 'one',
      publicationId: 'book',
      locator: locator,
      quote: captured.quote,
      anchorProof: captured.anchorProof,
      color: AnnotationColor.yellow,
      note: '',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
    expect((await resolver.resolve(annotation)).isValid, isTrue);
    expect(doc.pages.cast<_Page>().map((page) => page.reads), [2, 2]);
    (doc.pages.last as _Page).text = 'changed page';
    final result = await AnnotationResolver(
      reader: reader(),
      codec: const JsonAnnotationAnchorProofCodec(),
    ).resolve(annotation);
    expect(result.state, AnnotationResolutionState.unlocatable);
    current = false;
    expect(
      (await resolver.resolve(annotation)).state,
      AnnotationResolutionState.pendingConfirmation,
    );
  });

  test('PDF evidence retries a failed external text read and rejects an obsolete in-flight result', () async {
    final doc = _Document();
    final page = doc.pages.first as _Page;
    final text = await page.loadStructuredText();
    final locator = pdfSelectionLocator([
      PdfPageTextRange(pageText: text, start: 0, end: text.fullText.length),
    ]);
    var current = true;
    final reader = PdfAnnotationEvidenceReader(
      publicationId: 'book',
      document: doc,
      identity: () => AnnotationSourceIdentity(
        scope: 'original-file',
        sha256: List.filled(64, 'a').join(),
      ),
      isCurrent: () => current,
    );
    page.fail = true;
    await expectLater(reader.readQuote(locator), throwsStateError);
    page.fail = false;
    page.gate = Completer<void>();
    final reading = reader.readQuote(locator);
    current = false;
    page.gate!.complete();
    expect(await reading, isNull);
    expect(await reader.sourceIdentity(), isNull);
  });
}
