import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fbooks/application/reader/reading_annotation_export.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/data/reader/annotation_export_encoder.dart';
import 'package:fbooks/data/reader/file_picker_annotation_export_writer.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';

const book = Publication(
  id: 'book',
  source: LibrarySource(
    id: 'local',
    kind: LibrarySourceKind.local,
    name: 'Local',
  ),
  title: 'A / <book> 😀',
  authors: ['作者 *one*'],
  format: PublicationFormat.epub,
);
ReadingAnnotation mark({String publicationId = 'book'}) => ReadingAnnotation(
  id: 'mark',
  publicationId: publicationId,
  locator: TextOffsetLocator(
    chapterIndex: 2,
    offset: 0,
    textRange: TextRange(
      chapterKey: 'OPS/body.xhtml#',
      revision: 'r1',
      start: 3,
      end: 9,
    ),
  ),
  quote: '原文 *特殊* <script>\nSecond > line',
  note: 'A note\n```text\n<unsafe> & data\n```',
  color: AnnotationColor.blue,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026, 11),
);

void main() {
  test('export retains opaque proof and explicit resolution without claiming unresolved records valid', () {
    final base = mark();
    const raw = ' {"version":99,"opaque":"原始证明"} ';
    final annotation = ReadingAnnotation(
      id: base.id,
      publicationId: base.publicationId,
      locator: base.locator,
      quote: base.quote,
      color: base.color,
      note: base.note,
      createdAt: base.createdAt,
      updatedAt: base.updatedAt,
      anchorProof: raw,
    );
    final unresolved = jsonDecode(
      utf8.decode(
        encodeAnnotations(book, [
          annotation,
        ], AnnotationExportFormat.json).bytes,
      ),
    );
    expect(unresolved['annotations'][0]['anchorProof'], raw);
    expect(
      unresolved['annotations'][0]['resolution']['state'],
      'pendingConfirmation',
    );
    const state = AnnotationResolution(
      AnnotationResolutionState.unlocatable,
      reason: AnnotationResolutionReason.changedSource,
    );
    final markdown = utf8.decode(
      encodeAnnotations(
        book,
        [annotation],
        AnnotationExportFormat.markdown,
        resolutions: {annotation.id: state},
      ).bytes,
    );
    expect(markdown, contains('状态：无法定位'));
    expect(markdown, contains('changedSource'));
    expect(markdown, contains('原始证明'));
    expect(
      utf8.decode(
        encodeAnnotations(book, [base], AnnotationExportFormat.markdown).bytes,
      ),
      contains('状态：待确认'),
    );
  });
  test('JSON and Markdown export one cross-chapter note with every stable source range', () {
    final time = DateTime.utc(2026, 11, 25);
    final annotation = ReadingAnnotation(
      id: 'one-multi',
      publicationId: book.id,
      locator: TextMultiChapterLocator([
        TextOffsetLocator(
          chapterIndex: 0,
          offset: 0,
          textRange: TextRange(
            chapterKey: 'a',
            revision: 'ra',
            start: 4,
            end: 8,
          ),
        ),
        TextOffsetLocator(
          chapterIndex: 1,
          offset: 0,
          textRange: TextRange(
            chapterKey: 'b',
            revision: 'rb',
            start: 0,
            end: 6,
          ),
        ),
      ]),
      quote: 'Next\nSecond',
      note: 'One note',
      color: AnnotationColor.pink,
      createdAt: time,
      updatedAt: time,
    );
    final data = jsonDecode(
      utf8.decode(
        encodeAnnotations(book, [
          annotation,
        ], AnnotationExportFormat.json).bytes,
      ),
    ) as Map<String, dynamic>;
    final row = (data['annotations'] as List).single as Map<String, dynamic>;
    final stored = row['locator'] as Map<String, dynamic>;
    final restored = ReadingLocatorCodec.decode(
      type: stored['type'] as String,
      value: jsonEncode(stored['value']),
    ) as TextMultiChapterLocator;
    expect(row['id'], annotation.id);
    expect(row['note'], annotation.note);
    expect(row['quote'], annotation.quote);
    expect(restored.ranges.map((r) => r.textRange!.chapterKey), ['a', 'b']);
    expect(restored.ranges.map((r) => r.textRange!.revision), ['ra', 'rb']);
    final markdown = utf8.decode(
      encodeAnnotations(book, [
        annotation,
      ], AnnotationExportFormat.markdown).bytes,
    );
    expect(
      RegExp(r'^## 批注 ', multiLine: true).allMatches(markdown),
      hasLength(1),
    );
    expect(markdown, contains('text-multi-range'));
    expect(markdown, contains('One note'));
  });

  test('PDF JSON and Markdown preserve multi-page range identity', () {
    final now = DateTime(2026);
    final annotation = ReadingAnnotation(
      id: 'pdf',
      publicationId: book.id,
      locator: PdfPageLocator(
        2,
        textRanges: [
          PdfTextRange(pageNumber: 2, revision: 'page2', start: 3, end: 12),
          PdfTextRange(pageNumber: 3, revision: 'page3', start: 0, end: 8),
        ],
      ),
      quote: 'PDF text',
      color: AnnotationColor.green,
      note: 'PDF note',
      createdAt: now,
      updatedAt: now,
    );
    final json = jsonDecode(
      utf8.decode(
        encodeAnnotations(book, [
          annotation,
        ], AnnotationExportFormat.json).bytes,
      ),
    );
    final encoded = json['annotations'][0]['locator'];
    final restored = ReadingLocatorCodec.decode(
      type: encoded['type'],
      value: jsonEncode(encoded['value']),
    ) as PdfPageLocator;
    expect(restored.textRanges.map((r) => r.pageNumber), [2, 3]);
    final markdown = utf8.decode(
      encodeAnnotations(book, [
        annotation,
      ], AnnotationExportFormat.markdown).bytes,
    );
    expect(markdown, contains('pdf-text-range'));
    expect(markdown, contains('PDF note'));
  });

  test(
    'JSON retains metadata, quotes, notes and a restorable versioned locator',
    () {
      final annotation = mark();
      final file = encodeAnnotations(book, [
        annotation,
      ], AnnotationExportFormat.json);
      final result =
          jsonDecode(utf8.decode(file.bytes)) as Map<String, dynamic>;
      expect(result['version'], 1);
      expect(result['publication']['title'], book.title);
      expect(result['publication']['authors'], book.authors);
      final item = result['annotations'][0];
      expect(item['quote'], annotation.quote);
      expect(item['note'], annotation.note);
      final locator = item['locator'];
      final restored = ReadingLocatorCodec.decode(
        type: locator['type'],
        value: jsonEncode(locator['value']),
      ) as TextOffsetLocator;
      expect(restored.chapterIndex, 2);
      expect(
        (
          restored.textRange!.chapterKey,
          restored.textRange!.revision,
          restored.textRange!.start,
          restored.textRange!.end,
        ),
        ('OPS/body.xhtml#', 'r1', 3, 9),
      );
      expect(file.fileName, 'A _ _book_ 😀-annotations.json');
    },
  );
  test('Markdown escapes source markup and protects fenced note content', () {
    final output = utf8.decode(
      encodeAnnotations(book, [mark()], AnnotationExportFormat.markdown).bytes,
    );
    expect(output, contains('# A / &lt;book&gt; 😀'));
    expect(output, contains('> 原文 \\*特殊\\* &lt;script&gt;'));
    expect(output, contains('\\*one\\*'));
    expect(
      output,
      contains('````text\nA note\n```text\n<unsafe> & data\n```\n````'),
    );
    expect(output, contains('"type": "text-range"'));
    expect(output, contains('"key": "OPS/body.xhtml#"'));
    expect(output, contains('"publicationId": "book"'));
  });
  test('long Unicode titles produce bounded valid filenames and keep full metadata', () {
    final title = List.filled(100, '😀').join();
    final publication = Publication(
      id: book.id,
      source: book.source,
      title: title,
      format: book.format,
    );
    final file = encodeAnnotations(
      publication,
      [],
      AnnotationExportFormat.json,
    );
    expect(utf8.encode(file.fileName).length, lessThan(200));
    expect(file.fileName, isNot(contains('�')));
    expect(jsonDecode(utf8.decode(file.bytes))['publication']['title'], title);
  });
  test('empty exports keep book metadata and serialize as valid UTF-8', () {
    final json = jsonDecode(
      utf8.decode(
        encodeAnnotations(book, [], AnnotationExportFormat.json).bytes,
      ),
    );
    expect(json['annotations'], isEmpty);
    expect(json['publication']['id'], 'book');
    expect(
      utf8.decode(
        encodeAnnotations(book, [], AnnotationExportFormat.markdown).bytes,
      ),
      contains('暂无批注。'),
    );
  });
  test('export rejects records belonging to another publication', () {
    expect(
      () => encodeAnnotations(book, [
        mark(publicationId: 'other'),
      ], AnnotationExportFormat.json),
      throwsArgumentError,
    );
  });
  test('file chooser receives complete bytes and format filters, and cancellation is silent', () async {
    final picker = _Picker();
    final writer = FilePickerAnnotationExportWriter(picker: picker);
    expect(
      await writer.save(book, [mark()], AnnotationExportFormat.json),
      isTrue,
    );
    expect(picker.extensions, ['json']);
    expect(picker.bytes, isNotEmpty);
    expect(jsonDecode(utf8.decode(picker.bytes!))['annotations'], hasLength(1));
    picker.result = null;
    expect(
      await writer.save(book, [], AnnotationExportFormat.markdown),
      isFalse,
    );
    expect(picker.extensions, ['md']);
  });
  test(
    'file write failure propagates for UI retry without changing annotations',
    () async {
      final picker = _Picker()..fail = true;
      final writer = FilePickerAnnotationExportWriter(picker: picker);
      final annotation = mark();
      await expectLater(
        writer.save(book, [annotation], AnnotationExportFormat.json),
        throwsA(isA<FileSystemException>()),
      );
      picker.fail = false;
      expect(
        await writer.save(book, [annotation], AnnotationExportFormat.json),
        isTrue,
      );
      expect(annotation.note, mark().note);
    },
  );
}

class _Picker extends FilePicker {
  Uint8List? bytes;
  List<String>? extensions;
  String? result = '/selected/file';
  bool fail = false;
  @override
  Future<String?> saveFile({
    String? dialogTitle,
    String? fileName,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Uint8List? bytes,
    bool lockParentWindow = false,
  }) async {
    this.bytes = bytes;
    extensions = allowedExtensions;
    if (fail) throw const FileSystemException('write failed');
    return result;
  }
}
