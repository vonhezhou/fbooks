// 独立验收宿主：正式阅读器／批注面板接线，私有合成输入，不连接用户书库。
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/reader/annotation_resolver.dart';
import 'package:fbooks/application/reader/flow_annotation_evidence_reader.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/persistence/annotation_anchor_proof_codec.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_annotation_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/reader/epub_source_snapshots.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/data/reader/pdf_annotation_evidence_reader.dart';
import 'package:fbooks/data/reader/pdf_annotation_ranges.dart';
import 'package:fbooks/data/reader/pdf_reading_source.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/features/reader/presentation/reader_annotations_panel.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';

import 'epub_native_probe_paths.dart';

const _id = 'ann01-fixture';
const _original =
    'a part begins here. This sentence proves the original annotation source.\n'
    'The reader keeps the quote and note when content changes.';
const _changed =
    'apart begins here. This sentence proves the original annotation source.\n'
    'The reader keeps the quote and note when content changes.';
const _codec = JsonAnnotationAnchorProofCodec();

Uint8List annotationSafetyPdf(String text) => _pdf(text);

void _check(bool condition, String message) {
  if (!condition) throw StateError(message);
}

// 固定 ASCII PDF：偏移、stream 长度和 xref 均由实际字节数生成。
Uint8List _pdf(String text) {
  final stream = 'BT /F1 18 Tf 50 740 Td ($text) Tj ET';
  final objects = [
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
    '<< /Length ${ascii.encode(stream).length} >>\nstream\n$stream\nendstream',
  ];
  var output = '%PDF-1.4\n';
  final offsets = <int>[0];
  for (final (index, object) in objects.indexed) {
    offsets.add(ascii.encode(output).length);
    output += '${index + 1} 0 obj\n$object\nendobj\n';
  }
  final xref = ascii.encode(output).length;
  output += 'xref\n0 ${offsets.length}\n0000000000 65535 f \n';
  for (final offset in offsets.skip(1)) {
    output += '${offset.toString().padLeft(10, '0')} 00000 n \n';
  }
  output +=
      'trailer\n<< /Size ${offsets.length} /Root 1 0 R >>\nstartxref\n$xref\n%%EOF\n';
  return Uint8List.fromList(ascii.encode(output));
}

Future<Map<String, Object?>> _pdfContract(Directory root) async {
  final directory = await root.createTemp('pdf-contract-$pid-');
  final file = File('${directory.path}/source.pdf');
  final initial = _pdf('a part is selected');
  final replacement = _pdf('apart is selected');
  await file.writeAsBytes(initial);
  final snapshots = EpubSourceSnapshots(Directory('${directory.path}/inputs'));
  final first = await PdfReadingSource.open(file, snapshots: snapshots);
  final document = await first.documentRef.loadDocument((_, [_]) {});
  try {
    final text = await document.pages.single.loadStructuredText();
    _check(text.fullText.contains('a part'), 'Real PDF text contract failed');
    final start = text.fullText.indexOf('a part');
    final locator = pdfSelectionLocator([
      PdfPageTextRange(pageText: text, start: start, end: start + 6),
    ]);
    var current = true;
    final resolver = AnnotationResolver(
      reader: PdfAnnotationEvidenceReader(
        publicationId: 'pdf-contract',
        document: document,
        identity: () => first.identity,
        isCurrent: () => current,
      ),
      codec: _codec,
    );
    final captured = await resolver.capture(
      publicationId: 'pdf-contract',
      locator: locator,
    );
    _check(
      captured != null && captured.quote == 'a part',
      'PDF strict capture failed',
    );
    final now = DateTime.now();
    final annotation = ReadingAnnotation(
      id: 'pdf-note',
      publicationId: 'pdf-contract',
      locator: locator,
      quote: captured!.quote,
      anchorProof: captured.anchorProof,
      color: AnnotationColor.yellow,
      note: '',
      createdAt: now,
      updatedAt: now,
    );
    _check(
      (await resolver.resolve(annotation)).isValid,
      'PDF valid resolution failed',
    );
    await file.writeAsBytes(replacement);
    _check(
      (await resolver.resolve(annotation)).isValid,
      'Fixed PDF input changed with original file',
    );
    final second = await PdfReadingSource.open(file, snapshots: snapshots);
    final changedDocument = await second.documentRef.loadDocument((_, [_]) {});
    try {
      final changed = await AnnotationResolver(
        reader: PdfAnnotationEvidenceReader(
          publicationId: 'pdf-contract',
          document: changedDocument,
          identity: () => second.identity,
          isCurrent: () => true,
        ),
        codec: _codec,
      ).resolve(annotation);
      _check(
        changed.reason == AnnotationResolutionReason.changedSource,
        'PDF changed source incorrectly restored',
      );
    } finally {
      await changedDocument.dispose();
      await second.close();
    }
    current = false;
    _check(
      (await resolver.resolve(annotation)).state ==
          AnnotationResolutionState.pendingConfirmation,
      'Disposed PDF generation incorrectly restored',
    );
  } finally {
    await document.dispose();
    await first.close();
  }
  final invalid = await File('${directory.path}/invalid.pdf')
      .writeAsBytes([1, 2, 3]);
  final failed = await PdfReadingSource.open(invalid, snapshots: snapshots);
  var rejected = false;
  try {
    final unexpected = await failed.documentRef.loadDocument((_, [_]) {});
    await unexpected.dispose();
  } catch (_) {
    rejected = true;
  }
  await failed.close();
  _check(
    rejected && failed.identity == null,
    'Invalid native PDF opening was not rejected',
  );
  final remaining = await snapshots.root
      .list()
      .where((entry) => entry is Directory)
      .toList();
  _check(remaining.isEmpty, 'PDF native lifecycle retained input or lease');
  _check(
    (await sha256.bind(file.openRead()).first).toString() ==
        sha256.convert(replacement).toString(),
    'PDF input cleanup modified original',
  );
  return {
    'passed': true,
    'nativeSdkSuccessAndError': true,
    'strictQuote': 'a part',
    'originalDigest': sha256.convert(initial).toString(),
    'changedDigest': sha256.convert(replacement).toString(),
    'fixedInputPreserved': true,
    'closedGenerationPending': true,
    'remainingInputDirectories': remaining.length,
  };
}

List<Element> _elements() {
  final result = <Element>[];
  void visit(Element element) {
    result.add(element);
    element.visitChildElements(visit);
  }

  final root = WidgetsBinding.instance.rootElement;
  if (root != null) visit(root);
  return result;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final root = await Directory(
    await isolatedNativeEpubProbePath(
      (await getApplicationSupportDirectory()).path,
      'ann01-native-20261210',
    ),
  ).create(recursive: true);
  final errors = <String>[];
  FlutterError.onError = (error) {
    errors.add(error.exceptionAsString());
    FlutterError.presentError(error);
  };
  final contract = await _pdfContract(root);
  final file = File('${root.path}/fixture.txt');
  if (!await file.exists()) await file.writeAsString(_original);
  final database = LocalDatabase.forTesting(
    NativeDatabase(File('${root.path}/library.sqlite')),
  );
  final books = DriftPublicationRepository(database);
  final annotations = DriftReadingAnnotationRepository(database);
  if (await books.findById(_id) == null) {
    await books.save(
      Publication(
        id: _id,
        source: const LibrarySource(
          id: 'local',
          kind: LibrarySourceKind.local,
          name: 'Local',
        ),
        title: 'Annotation safety fixture',
        format: PublicationFormat.text,
        assets: [
          PublicationAsset(
            id: 'input',
            publicationId: _id,
            kind: PublicationAssetKind.localFile,
            location: file.uri,
          ),
        ],
      ),
    );
    final index = FlowTextIndex(
      const FlowChapter(
        index: 0,
        sourceKey: 'text:body',
        title: '',
        text: _original,
      ),
    );
    final now = DateTime.now();
    await annotations.save(
      ReadingAnnotation(
        id: 'legacy-fixture',
        publicationId: _id,
        locator: TextOffsetLocator(
          chapterIndex: 0,
          offset: 0,
          textRange: index.range(0, 5),
        ),
        quote: 'a part',
        color: AnnotationColor.pink,
        note: 'Retained legacy note',
        createdAt: now,
        updatedAt: now,
      ),
    );
  }
  final stored = (await books.findById(_id))!;
  _check(
    stored.assets.single.location == file.uri,
    'Fixture input path changed; no UI inputs accepted',
  );
  var selected = 0;
  Future<Map<String, Object?>> state() async {
    final records = await annotations.list(_id);
    final session = await LocalFlowReadingSessionFactory(
      registerFont: (_) async {},
    ).open(stored);
    final rows = <Map<String, Object?>>[];
    try {
      final resolver = AnnotationResolver(
        reader: FlowAnnotationEvidenceReader(session),
        codec: _codec,
      );
      for (final record in records) {
        final resolved = await resolver.resolve(record);
        rows.add({
          'id': record.id,
          'quote': record.quote,
          'note': record.note,
          'anchorProof': record.anchorProof,
          'state': resolved.state.name,
          'reason': resolved.reason?.name,
        });
      }
    } finally {
      await session.close();
    }
    final elements = _elements();
    final painted = elements
        .map((e) => e.widget)
        .whereType<FlowChapterRenderer>()
        .where((view) => !view.previewOnly)
        .expand((view) => view.annotations)
        .map((highlight) => highlight.annotation?.id)
        .whereType<String>()
        .toSet();
    Offset? word;
    for (final element in elements) {
      if (element.widget is! RichText) continue;
      final render = element.findRenderObject();
      if (render is! RenderParagraph || !render.attached || !render.hasSize) {
        continue;
      }
      final text = render.text.toPlainText();
      final start = text.indexOf('a part begins here.');
      if (start < 0) continue;
      final boxes = render.getBoxesForSelection(
        TextSelection(baseOffset: start + 2, extentOffset: start + 6),
      );
      if (boxes.isNotEmpty) {
        word = render.localToGlobal(boxes.first.toRect().center);
      }
    }
    return {
      'pid': pid,
      'schema': database.schemaVersion,
      'pdfContract': contract,
      'changed': await file.readAsString() == _changed,
      'sourceDigest': (await sha256.bind(file.openRead()).first).toString(),
      'annotations': rows,
      'paintedIds': painted.toList(),
      'selectedCount': selected,
      'wordCenter': word == null ? null : {'x': word.dx, 'y': word.dy},
      'devicePixelRatio': WidgetsBinding
          .instance
          .platformDispatcher
          .views
          .first
          .devicePixelRatio,
      'errors': errors,
    };
  }

  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 18767);
  server.listen((request) async {
    if (request.method != 'GET' || request.uri.path != '/report.json') {
      request.response.statusCode = HttpStatus.notFound;
    } else {
      request.response.headers.contentType = ContentType.json;
      final report = await state();
      await File('${root.path}/last-observation.json')
          .writeAsString(jsonEncode(report));
      request.response.write(jsonEncode(report));
    }
    await request.response.close();
  });
  runApp(
    ProviderScope(
      overrides: [localDatabaseProvider.overrideWithValue(database)],
      child: MaterialApp(
        locale: const Locale('en'),
        theme: buildFbooksTheme(Brightness.light),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            appBar: AppBar(title: const Text('ANN-01 fixture')),
            body: Column(
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const FlowReaderPage(
                        publicationId: _id,
                        title: 'Annotation safety fixture',
                      ),
                    ),
                  ),
                  child: const Text('Open fixture reader'),
                ),
                TextButton(
                  onPressed: () async {
                    final session = await LocalFlowReadingSessionFactory(
                      registerFont: (_) async {},
                    ).open(stored);
                    try {
                      if (!context.mounted) return;
                      await showReaderAnnotations(
                        context,
                        publicationId: _id,
                        resolver: AnnotationResolver(
                          reader: FlowAnnotationEvidenceReader(session),
                          codec: _codec,
                        ),
                        onSelected: (_) => selected++,
                      );
                    } finally {
                      await session.close();
                    }
                  },
                  child: const Text('Review fixture annotations'),
                ),
                TextButton(
                  onPressed: () async {
                    await file.writeAsString(_changed);
                  },
                  child: const Text('Change fixture source'),
                ),
                const Text('PDF native contract passed. Test fixtures only.'),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
