// 独立原生宿主：文件选择器仅提供受控输入，其余版本／阅读／迁移均使用正式实现。
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:drift/drift.dart' show BooleanExpressionOperators;
import 'package:fbooks/app/providers.dart';
import 'package:fbooks/app/theme.dart';
import 'package:fbooks/application/library/local_publication_importer.dart';
import 'package:fbooks/application/library/annotation_difference_migration.dart';
import 'package:fbooks/application/library/publication_versions.dart';
import 'package:fbooks/application/reader/annotation_resolver.dart';
import 'package:fbooks/application/reader/flow_annotation_evidence_reader.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/persistence/annotation_anchor_proof_codec.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/data/persistence/drift_publication_version_repository.dart';
import 'package:fbooks/data/persistence/drift_reading_annotation_repository.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/persistence/reading_locator_codec.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/data/reader/local_annotation_difference_source.dart';
import 'package:fbooks/data/reader/pdf_annotation_evidence_reader.dart';
import 'package:fbooks/data/reader/pdf_annotation_ranges.dart';
import 'package:fbooks/data/reader/pdf_reading_source.dart';
import 'package:fbooks/data/reader/publication_version_structure.dart';
import 'package:fbooks/data/storage/publication_version_files.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/features/library/presentation/publication_versions_page.dart';
import 'package:fbooks/features/reader/presentation/flow_reader_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';

import 'epub_native_probe_paths.dart';
import 'probe_annotation_safety.dart' show annotationSafetyPdf;

const _id = 'ann02-fixture';
const _codec = JsonAnnotationAnchorProofCodec();
const _original =
    'a part begins here. The original quote and note must survive.\nThe old original stays readable until explicit cleanup.';
const _updated =
    'New preface.\na revised passage begins here. The original quote and note must survive.\nReview the explicit target before confirming migration.';

void _check(bool value, String message) {
  if (!value) throw StateError(message);
}

Publication _publication(
  String id,
  Uri location, {
  PublicationFormat format = PublicationFormat.text,
}) => Publication(
  id: id,
  title: 'Version safety fixture',
  format: format,
  source: const LibrarySource(
    id: 'local',
    kind: LibrarySourceKind.local,
    name: 'Local',
  ),
  assets: [
    PublicationAsset(
      id: '$id-input',
      publicationId: id,
      kind: PublicationAssetKind.localFile,
      location: location,
    ),
  ],
);

Future<Map<String, Object?>> _pdfContract(
  Directory root, {
  bool differences = false,
}) async {
  final directory = await root.createTemp('pdf-versions-$pid-');
  final source = await File('${directory.path}/old.pdf')
      .writeAsBytes(annotationSafetyPdf('a part is selected'));
  final replacement = await File('${directory.path}/new.pdf')
      .writeAsBytes(annotationSafetyPdf('a revised passage is selected'));
  final invalid = await File('${directory.path}/invalid.pdf')
      .writeAsBytes([1, 2, 3]);
  final db = LocalDatabase.forTesting(
    NativeDatabase(File('${directory.path}/library.sqlite')),
  );
  final books = DriftPublicationRepository(db);
  final annotations = DriftReadingAnnotationRepository(db);
  final repository = DriftPublicationVersionRepository(db);
  final files = LocalPublicationVersionFiles(
    root: () async => Directory('${directory.path}/library/versions'),
  );
  final versions = PublicationVersions(
    repository: repository,
    publications: books,
    files: files,
    sessions: PublicationVersionSessions(),
    readStructure: PublicationVersionStructure(LocalFlowReadingSessionFactory())
        .read,
  );
  try {
    await books.save(
      _publication('pdf-version', source.uri, format: PublicationFormat.pdf),
    );
    final first = await PdfReadingSource.open(source);
    final document = await first.documentRef.loadDocument((_, [_]) {});
    late ReadingAnnotation annotation;
    try {
      final text = await document.pages.single.loadStructuredText();
      final start = text.fullText.indexOf('a part');
      final locator = pdfSelectionLocator([
        PdfPageTextRange(pageText: text, start: start, end: start + 6),
      ]);
      final resolver = AnnotationResolver(
        reader: PdfAnnotationEvidenceReader(
          publicationId: 'pdf-version',
          document: document,
          identity: () => first.identity,
          isCurrent: () => true,
        ),
        codec: _codec,
      );
      final captured = await resolver.capture(
        publicationId: 'pdf-version',
        locator: locator,
      );
      _check(
        captured?.quote == 'a part',
        'Original PDF quote was not captured',
      );
      annotation = ReadingAnnotation(
        id: 'pdf-original',
        publicationId: 'pdf-version',
        locator: locator,
        quote: captured!.quote,
        anchorProof: captured.anchorProof,
        color: AnnotationColor.blue,
        note: 'Retained PDF note',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await annotations.save(annotation);
      if (differences) {
        final stableStart = text.fullText.indexOf('is selected');
        final stableLocator = pdfSelectionLocator([
          PdfPageTextRange(
            pageText: text,
            start: stableStart,
            end: stableStart + 11,
          ),
        ]);
        final stable = (await resolver.capture(
          publicationId: 'pdf-version',
          locator: stableLocator,
        ))!;
        await annotations.save(
          ReadingAnnotation(
            id: 'pdf-unchanged',
            publicationId: 'pdf-version',
            locator: stableLocator,
            quote: stable.quote,
            anchorProof: stable.anchorProof,
            color: AnnotationColor.green,
            note: 'Preserve unchanged PDF selection',
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        );
      }
    } finally {
      await document.dispose();
      await first.close();
    }
    final originalStamp = await repository.annotationStamp(
      'pdf-version',
      'pdf-original',
    );
    final old = await versions.ensureCurrent('pdf-version');
    await versions.add(
      publicationId: 'pdf-version',
      input: LocalPublicationCandidate(
        fileName: 'new.pdf',
        location: replacement.uri,
      ),
    );
    final current = (await repository.head('pdf-version'))!;
    if (differences) {
      final migration = AnnotationDifferenceMigration(
        versions: repository,
        publications: books,
        annotations: annotations,
        files: files,
        openSource: LocalAnnotationDifferenceSources(
          LocalFlowReadingSessionFactory(),
        ).open,
        codec: _codec,
      );
      final plan = await migration.prepare(
        publicationId: 'pdf-version',
        sourceVersionId: old.versionId,
      );
      _check(
        plan.automatic.length == 1 &&
            plan.entries
                    .where(
                      (e) =>
                          e.state ==
                          AnnotationDifferenceState.needsConfirmation,
                    )
                    .length ==
                1,
        'PDF difference classification did not preserve changed and unchanged selections',
      );
      _check(
        plan.automatic.single.binding.quote == 'is selected',
        'PDF automatic target quote changed',
      );
      await migration.applyUnchanged(plan);
      _check(
        (await repository.bindings('pdf-version')).length == 1,
        'PDF automatic binding was not committed',
      );
      await migration.undoUnchanged(plan);
      _check(
        (await repository.bindings('pdf-version')).single.revokedAt != null,
        'PDF batch undo lost history',
      );
    }
    var rejected = false;
    try {
      await versions.add(
        publicationId: 'pdf-version',
        input: LocalPublicationCandidate(
          fileName: 'invalid.pdf',
          location: invalid.uri,
        ),
      );
    } on Object {
      rejected = true;
    }
    _check(
      rejected &&
          (await repository.head('pdf-version'))!.versionId ==
              current.versionId,
      'Invalid PDF replaced the readable version',
    );
    final originals = await repository.list('pdf-version');
    _check(
      originals.length == 2 &&
          originals.every(
            (v) => (jsonDecode(v.structureJson) as Map)['pages'] is List,
          ),
      'PDF versions lost their manifests',
    );
    final target = originals.singleWhere((v) => v.id == current.versionId);
    final second = await PdfReadingSource.open(File.fromUri(target.location!));
    final changedDocument = await second.documentRef.loadDocument((_, [_]) {});
    try {
      final text = await changedDocument.pages.single.loadStructuredText();
      final start = text.fullText.indexOf('revised');
      final resolver = AnnotationResolver(
        reader: PdfAnnotationEvidenceReader(
          publicationId: 'pdf-version',
          document: changedDocument,
          identity: () => second.identity,
          isCurrent: () => true,
        ),
        codec: _codec,
      );
      _check(
        !(await resolver.resolve(annotation)).isValid,
        'Old PDF anchor was silently rebound',
      );
      final migration = AnnotationVersionMigration(repository);
      final preview = await migration.preview(
        original: annotation,
        target: pdfSelectionLocator([
          PdfPageTextRange(pageText: text, start: start, end: start + 7),
        ]),
        resolver: resolver,
      );
      await migration.confirm(preview, annotation, resolver);
      _check(
        (await resolver.resolve(preview.binding.project(annotation))).isValid,
        'PDF target proof failed',
      );
      await repository.revoke(
        preview.binding.id,
        expectedGeneration: preview.generation,
      );
    } finally {
      await changedDocument.dispose();
      await second.close();
    }
    await versions.select('pdf-version', old.versionId, current.generation);
    final oldAgain = (await repository.head('pdf-version'))!;
    final restored = (await repository.list('pdf-version'))
        .singleWhere((v) => v.id == old.versionId);
    _check(await files.verify(restored), 'Retained PDF original was changed');
    await versions.select(
      'pdf-version',
      current.versionId,
      oldAgain.generation,
    );
    await versions.clearOriginal(
      'pdf-version',
      old.versionId,
      (await repository.head('pdf-version'))!.generation,
    );
    _check(
      await repository.annotationStamp('pdf-version', 'pdf-original') ==
          originalStamp,
      'PDF original annotation was overwritten',
    );
    _check(
      (await repository.list('pdf-version'))
              .singleWhere((v) => v.id == old.versionId)
              .location ==
          null,
      'PDF cleanup did not persist',
    );
    return {
      'passed': true,
      'successAndInvalidInput': true,
      'immutableOriginalAnnotation': true,
      'independentMigrationAndUndo': true,
      'retainedOriginalVerified': true,
      'explicitCleanup': true,
      'sourceSha256': target.sha256,
      if (differences) 'automaticDifferenceAndBatchUndo': true,
    };
  } finally {
    await db.close();
    await directory.delete(recursive: true);
  }
}

class _Picker implements LocalPublicationPicker {
  const _Picker(this.updated);
  final File updated;
  @override
  Future<List<LocalPublicationCandidate>> pick() async => [];
  @override
  Future<LocalPublicationCandidate?> pickReplacement(
    PublicationFormat format,
  ) async =>
      LocalPublicationCandidate(fileName: 'updated.txt', location: updated.uri);
}

List<Element> _elements(Element element) {
  final result = <Element>[element];
  element.visitChildren((child) => result.addAll(_elements(child)));
  return result;
}

Future<void> main() => runPublicationVersionsProbe();

Future<void> runPublicationVersionsProbe({bool differences = false}) async {
  WidgetsFlutterBinding.ensureInitialized();
  final root = await Directory(
    await isolatedNativeEpubProbePath(
      (await getApplicationSupportDirectory()).path,
      differences ? 'ann03-native-20261210' : 'ann02-native-20261210',
    ),
  ).create(recursive: true);
  final errors = <String>[];
  FlutterError.onError = (details) {
    errors.add(details.exceptionAsString());
    FlutterError.presentError(details);
  };
  final pdf = await _pdfContract(root, differences: differences);
  final old = File('${root.path}/original.txt');
  final updated = File('${root.path}/updated.txt');
  if (!await old.exists()) {
    await old.writeAsString(
      differences
          ? _original.replaceFirst('. The original', '.\nThe original')
          : _original,
    );
  }
  if (!await updated.exists()) {
    await updated.writeAsString(
      differences
          ? _updated.replaceFirst('. The original', '.\nThe original')
          : _updated,
    );
  }
  final db = LocalDatabase.forTesting(
    NativeDatabase(File('${root.path}/library.sqlite')),
  );
  final books = DriftPublicationRepository(db);
  final annotations = DriftReadingAnnotationRepository(db);
  if (await books.findById(_id) == null) {
    await books.save(_publication(_id, old.uri));
    final publication = (await books.findById(_id))!;
    final session = await LocalFlowReadingSessionFactory().open(publication);
    try {
      final chapter = await session.loadChapter(0);
      final index = FlowTextIndex(chapter);
      final start = index.text.indexOf('part');
      final locator = TextOffsetLocator(
        chapterIndex: 0,
        offset: 0,
        chapterId: 'text:body',
        textRange: index.range(start, start + 4),
      );
      final proof = await AnnotationResolver(
        reader: FlowAnnotationEvidenceReader(session),
        codec: _codec,
      ).capture(publicationId: _id, locator: locator);
      _check(proof?.quote == 'part', 'TXT original proof was not captured');
      final now = DateTime.now();
      await annotations.save(
        ReadingAnnotation(
          id: 'original-note',
          publicationId: _id,
          locator: locator,
          quote: proof!.quote,
          anchorProof: proof.anchorProof,
          color: AnnotationColor.yellow,
          note: 'Preserve this original note',
          createdAt: now,
          updatedAt: now,
        ),
      );
      if (differences) {
        const stableQuote = 'The original quote and note must survive.';
        final stableStart = index.text.indexOf(
          FlowTextIndex.normalize(stableQuote),
        );
        final stableLocator = TextOffsetLocator(
          chapterIndex: 0,
          offset: 0,
          chapterId: 'text:body',
          textRange: index.range(
            stableStart,
            stableStart + FlowTextIndex.normalize(stableQuote).length,
          ),
        );
        final stableProof = (await AnnotationResolver(
          reader: FlowAnnotationEvidenceReader(session),
          codec: _codec,
        ).capture(publicationId: _id, locator: stableLocator))!;
        _check(
          stableProof.quote == stableQuote,
          'Unchanged fixture quote was not captured',
        );
        await annotations.save(
          ReadingAnnotation(
            id: 'unchanged-note',
            publicationId: _id,
            locator: stableLocator,
            quote: stableProof.quote,
            anchorProof: stableProof.anchorProof,
            color: AnnotationColor.green,
            note: 'Automatically restore only verified unchanged text',
            createdAt: now,
            updatedAt: now,
          ),
        );
      }
    } finally {
      await session.close();
    }
  }
  final container = ProviderContainer(
    overrides: [
      localDatabaseProvider.overrideWithValue(db),
      localPublicationPickerProvider.overrideWithValue(_Picker(updated)),
    ],
  );
  Future<Map<String, Object?>> report() async {
    final repository = container.read(publicationVersionRepositoryProvider);
    final publication = (await books.findById(_id))!;
    final session = await LocalFlowReadingSessionFactory().open(publication);
    final rows = <Map<String, Object?>>[];
    try {
      final resolver = AnnotationResolver(
        reader: FlowAnnotationEvidenceReader(session),
        codec: _codec,
        bindingLookup: container.read(annotationVersionBindingLookupProvider),
      );
      for (final a in await annotations.list(_id)) {
        final resolution = await resolver.resolve(a);
        rows.add({
          'id': a.id,
          'quote': a.quote,
          'note': a.note,
          'proof': a.anchorProof,
          'locator': ReadingLocatorCodec.encode(a.locator).value,
          'state': resolution.state.name,
          'bindingId': resolution.bindingId,
          'targetQuote': resolution.targetQuote,
          'targetLocator': resolution.targetLocator == null
              ? null
              : ReadingLocatorCodec.encode(resolution.targetLocator!).value,
        });
      }
    } finally {
      await session.close();
    }
    final rootElement = WidgetsBinding.instance.rootElement;
    final all = rootElement == null ? <Element>[] : _elements(rootElement);
    final painted = <Map<String, Object?>>[];
    Offset? word;
    String? selectedWord;
    for (final element in all.where((e) => e.widget is FlowChapterRenderer)) {
      final renderer = element.widget as FlowChapterRenderer;
      if (renderer.previewOnly) continue;
      for (final h in renderer.annotations) {
        painted.add({
          'id': h.annotation?.id,
          'locator': ReadingLocatorCodec.encode(h.locator).value,
        });
      }
      for (final e in _elements(element)) {
        final render = e.findRenderObject();
        if (e.widget is! RichText ||
            render is! RenderParagraph ||
            !render.attached ||
            !render.hasSize) {
          continue;
        }
        final text = render.text.toPlainText();
        final search = text.contains('revised')
            ? 'revised'
            : text.contains('part')
            ? 'part'
            : null;
        if (search == null) continue;
        final start = text.indexOf(search);
        final boxes = render.getBoxesForSelection(
          TextSelection(baseOffset: start, extentOffset: start + search.length),
        );
        if (boxes.isNotEmpty) {
          word = render.localToGlobal(boxes.first.toRect().center);
          selectedWord = search;
        }
      }
    }
    final head = await repository.head(_id);
    return {
      'pid': pid,
      'schema': db.schemaVersion,
      'pdfContract': pdf,
      'head': head == null
          ? null
          : {'id': head.versionId, 'generation': head.generation},
      'versions': [
        for (final v in await repository.list(_id))
          {
            'id': v.id,
            'sha256': v.sha256,
            'available': v.location != null,
            'retained': v.retained,
            'bytes': v.byteLength,
            'exists':
                v.location != null && await File.fromUri(v.location!).exists(),
          },
      ],
      'annotations': rows,
      'bindings': [
        for (final b in await repository.bindings(_id))
          {
            'id': b.id,
            'annotationId': b.annotationId,
            'versionId': b.versionId,
            'quote': b.quote,
            'proof': b.anchorProof,
            'originalJson': b.originalJson,
            'revokedAt': b.revokedAt?.toIso8601String(),
          },
      ],
      'painted': painted,
      'word': selectedWord,
      'wordCenter': word == null ? null : {'x': word.dx, 'y': word.dy},
      'devicePixelRatio': WidgetsBinding
          .instance
          .platformDispatcher
          .views
          .first
          .devicePixelRatio,
      'errors': errors,
      if (differences)
        'differenceOperations': [
          for (final operation
              in await (db.select(db.storedPublicationVersionOperations)..where(
                    (o) =>
                        o.publicationId.equals(_id) &
                        o.kind.equals('annotation-difference'),
                  ))
                  .get())
            {
              'id': operation.id,
              'state': operation.state,
              'payload': jsonDecode(operation.payloadJson),
            },
        ],
    };
  }

  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 18767);
  server.listen((request) async {
    if (request.method != 'GET' || request.uri.path != '/report.json') {
      request.response.statusCode = HttpStatus.notFound;
    } else {
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(await report()));
    }
    await request.response.close();
  });
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('en'),
        theme: buildFbooksTheme(Brightness.light),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            appBar: AppBar(
              title: Text(differences ? 'ANN-03 fixture' : 'ANN-02 fixture'),
            ),
            body: Column(
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const FlowReaderPage(
                        publicationId: _id,
                        title: 'Version safety fixture',
                      ),
                    ),
                  ),
                  child: const Text('Open fixture reader'),
                ),
                TextButton(
                  onPressed: () async {
                    final latest = (await books.findById(_id))!;
                    if (!context.mounted) return;
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            PublicationVersionsPage(publication: latest),
                      ),
                    );
                  },
                  child: const Text('Versions and updates'),
                ),
                const Text(
                  'Controlled picker. Formal version and migration UI. PDF contract passed.',
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
