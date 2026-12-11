import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:fbooks/application/reader/epub_cfi_mapping.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/epub_cfi_xml.dart';
import 'package:fbooks/data/reader/epub_resource_path.dart';
import 'package:fbooks/data/reader/epub_source_snapshots.dart';
import 'package:fbooks/data/reader/markup_document.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/epub_cfi.dart';
import 'package:fbooks/domain/reading/epub_cfi_mapping.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:xml/xml.dart';

const _opf = 'http://www.idpf.org/2007/opf';
Never _fail(EpubCfiMappingReason reason) =>
    throw EpubCfiMappingException(reason);

class LocalEpubCfiMapping {
  LocalEpubCfiMapping({EpubSourceSnapshots? snapshots})
    : snapshots = snapshots ?? EpubSourceSnapshots.temporary();
  final EpubSourceSnapshots snapshots;

  Future<EpubCfiMappingSession> open(
    Publication publication,
    FlowReadingSession readingSession, {
    bool Function()? isCancelled,
  }) async {
    void check() {
      if (isCancelled?.call() == true) throw const EpubCfiMappingCancelled();
    }

    check();
    if (publication.format != PublicationFormat.epub ||
        publication.id != readingSession.document.publicationId) {
      _fail(EpubCfiMappingReason.unsupportedFeature);
    }
    final identity = _identity(readingSession);
    if (identity == null || identity.scope != 'original-file') {
      _fail(EpubCfiMappingReason.sourceUnavailable);
    }
    final asset = publication.assets
        .where((a) => a.kind.isReadableLocalFile)
        .firstOrNull;
    if (asset == null || asset.location.scheme != 'file') {
      _fail(EpubCfiMappingReason.sourceUnavailable);
    }
    final EpubSourceSnapshot snapshot;
    try {
      snapshot = await snapshots.open(
        File.fromUri(asset.location),
        maxArchiveBytes: null,
        checkCancelled: check,
      );
    } on FileSystemException {
      _fail(EpubCfiMappingReason.sourceUnavailable);
    }
    try {
      check();
      if (snapshot.digest != identity.sha256) {
        _fail(EpubCfiMappingReason.sourceMismatch);
      }
      final container = await _loadResource(
        snapshot.file.path,
        'META-INF/container.xml',
      );
      check();
      final root = container.xml.document.rootElement;
      if (root.name.local != 'container' ||
          root.name.namespaceUri !=
              'urn:oasis:names:tc:opendocument:xmlns:container') {
        _fail(EpubCfiMappingReason.invalidSource);
      }
      final rootFile = root.descendants
          .whereType<XmlElement>()
          .where((e) => e.name.local == 'rootfile')
          .firstOrNull;
      final packagePath = _resourcePath(
        'root',
        rootFile?.getAttribute('full-path'),
      );
      final package = (await _loadResource(
        snapshot.file.path,
        packagePath,
      )).xml;
      check();
      final result = _Session(
        snapshot,
        readingSession,
        identity,
        packagePath,
        package,
      );
      result.check(isCancelled: isCancelled);
      return result;
    } catch (_) {
      await snapshot.close();
      rethrow;
    }
  }
}

AnnotationSourceIdentity? _identity(FlowReadingSession session) =>
    session is FlowAnnotationEvidenceReadingSession
    ? (session as FlowAnnotationEvidenceReadingSession).annotationSourceIdentity
    : null;

String _resourcePath(String source, String? reference) {
  if (reference == null ||
      reference.isEmpty ||
      reference.contains('\\') ||
      reference.contains('\x00')) {
    _fail(EpubCfiMappingReason.invalidSource);
  }
  final uri = Uri.tryParse(reference);
  if (uri == null || uri.hasQuery || uri.hasFragment) {
    _fail(EpubCfiMappingReason.invalidSource);
  }
  final result = resolveEpubPath(source, reference);
  if (result == null) _fail(EpubCfiMappingReason.unsupportedFeature);
  return result;
}

class _Resource {
  const _Resource(this.xml, this.projection);
  final EpubCfiXmlDocument xml;
  final EpubCfiXmlProjection? projection;
}

// 参数作用域不捕获阅读器或数据库；ZIP 文件流在 worker 内关闭后才回传纯 Dart 索引。
Future<_Resource> _loadResource(String file, String resource) =>
    Isolate.run(() async {
      final input = InputFileStream(file);
      Archive? archive;
      try {
        archive = ZipDecoder().decodeStream(input);
        if (archive.files.length > 100000) {
          _fail(EpubCfiMappingReason.budgetExceeded);
        }
        final entries = archive.files
            .where((f) => normalizeEpubPath(f.name) == resource)
            .toList();
        if (entries.length != 1) {
          _fail(
            entries.isEmpty
                ? EpubCfiMappingReason.invalidSource
                : EpubCfiMappingReason.ambiguous,
          );
        }
        final entry = entries.single;
        if (!entry.isFile || entry.size > 16 * 1024 * 1024) {
          _fail(EpubCfiMappingReason.budgetExceeded);
        }
        final bytes = Uint8List.fromList(entry.content);
        if (bytes.length > 16 * 1024 * 1024) {
          _fail(EpubCfiMappingReason.budgetExceeded);
        }
        final xml = EpubCfiXmlDocument(decodeMarkupText(bytes));
        final isXhtml = xml.document.rootElement.name.local == 'html';
        return _Resource(xml, isXhtml ? xml.projectBody() : null);
      } on EpubCfiMappingException {
        rethrow;
      } catch (_) {
        _fail(EpubCfiMappingReason.invalidSource);
      } finally {
        try {
          await archive?.clear();
        } finally {
          await input.close();
        }
      }
    });

class _Spine {
  const _Spine(this.element, this.resource, this.readerPaths);
  final XmlElement element;
  final String resource;
  final Set<String> readerPaths;
}

class _View {
  const _View(this.index, this.text);
  final int index;
  final FlowTextIndex text;
}

class _Session implements EpubCfiMappingSession {
  _Session(
    this.snapshot,
    this.reading,
    this.source,
    this.packagePath,
    this.package,
  ) {
    final root = package.document.rootElement;
    if (root.name.local != 'package' || root.name.namespaceUri != _opf) {
      _fail(EpubCfiMappingReason.invalidSource);
    }
    final manifests = root.findElements('manifest', namespace: _opf).toList();
    final spines = root.findElements('spine', namespace: _opf).toList();
    if (manifests.length != 1 || spines.length != 1) {
      _fail(EpubCfiMappingReason.invalidSource);
    }
    final items = manifests.single
        .findElements('item', namespace: _opf)
        .toList();
    for (final itemref in spines.single.findElements(
      'itemref',
      namespace: _opf,
    )) {
      final id = itemref.getAttribute('idref');
      final matching = items.where((i) => i.getAttribute('id') == id).toList();
      if (id == null || matching.length != 1) {
        _fail(EpubCfiMappingReason.ambiguous);
      }
      final item = matching.single;
      if (item.getAttribute('media-type') != 'application/xhtml+xml') continue;
      _spine.add(
        _Spine(itemref, _resourcePath(packagePath, item.getAttribute('href')), {
          normalizeEpubPath(item.getAttribute('href')!),
          normalizeEpubPath(Uri.decodeFull(item.getAttribute('href')!)),
        }),
      );
    }
  }
  final EpubSourceSnapshot snapshot;
  final FlowReadingSession reading;
  final AnnotationSourceIdentity source;
  final String packagePath;
  final EpubCfiXmlDocument package;
  final _spine = <_Spine>[];
  final _resources = <String, Future<_Resource>>{};
  final _views = <String, Future<_View>>{};
  final _pending = <Future<_Resource>>{};
  bool _closed = false;
  Future<void>? _closing;

  void check({
    AnnotationSourceIdentity? expectedSource,
    bool Function()? isCancelled,
  }) {
    if (isCancelled?.call() == true) throw const EpubCfiMappingCancelled();
    if (_closed) _fail(EpubCfiMappingReason.sourceUnavailable);
    final current = _identity(reading);
    if (current == null) _fail(EpubCfiMappingReason.sourceUnavailable);
    if (!source.matches(current) ||
        (expectedSource != null && !source.matches(expectedSource))) {
      _fail(EpubCfiMappingReason.sourceMismatch);
    }
  }

  Future<_Resource> _resource(String path) {
    check();
    final existing = _resources.remove(path);
    final future = existing ?? _loadResource(snapshot.file.path, path);
    _resources[path] = future;
    if (_resources.length > 2) _resources.remove(_resources.keys.first);
    if (existing == null) {
      _pending.add(future);
      unawaited(
        future.then<void>(
          (_) {
            _pending.remove(future);
          },
          onError: (Object _, StackTrace _) {
            _pending.remove(future);
          },
        ),
      );
    }
    return future;
  }

  Future<_View> _view(String path) {
    check();
    final existing = _views.remove(path);
    final future = existing ?? _readView(path);
    _views[path] = future;
    if (_views.length > 2) _views.remove(_views.keys.first);
    return future;
  }

  Future<_View> _readView(String path) async {
    final items = _spine.where((s) => s.resource == path).toList();
    if (items.length != 1) _fail(EpubCfiMappingReason.ambiguous);
    final raw = await _resource(path);
    final projection = raw.projection;
    if (projection == null) _fail(EpubCfiMappingReason.unsupportedFeature);
    final candidates = reading.document.chapters
        .where(
          (c) => items.single.readerPaths.any(
            (p) => c.sourceKey?.startsWith('epub:$p#') == true,
          ),
        )
        .toList();
    final matching = <_View>[];
    for (final candidate in candidates) {
      check();
      final chapter = reading is FlowSearchReadingSession
          ? await (reading as FlowSearchReadingSession).loadSearchChapter(
              candidate.index,
            )
          : await reading.loadChapter(candidate.index);
      final index = FlowTextIndex(chapter);
      if (index.text == projection.text) {
        matching.add(_View(candidate.index, index));
      }
    }
    if (matching.isEmpty) _fail(EpubCfiMappingReason.nonLossless);
    if (matching.length > 1) _fail(EpubCfiMappingReason.ambiguous);
    return matching.single;
  }

  _Spine _item(EpubCfiPath path) {
    if (path.segments.length != 2) {
      _fail(EpubCfiMappingReason.unsupportedFeature);
    }
    final segment = path.segments.first;
    if (segment.offset != null ||
        segment.assertion != null ||
        segment.steps.length != 2) {
      _fail(EpubCfiMappingReason.invalidLocation);
    }
    final element = package.element(segment.steps);
    final matching = _spine
        .where((s) => identical(s.element, element))
        .toList();
    if (matching.length != 1) _fail(EpubCfiMappingReason.unsupportedFeature);
    return matching.single;
  }

  @override
  Future<EpubCfiMapping> resolve(
    String cfi, {
    AnnotationSourceIdentity? expectedSource,
    String? expectedQuote,
    bool Function()? isCancelled,
  }) async {
    check(expectedSource: expectedSource, isCancelled: isCancelled);
    var value = cfi.trim();
    try {
      if (value.startsWith('#')) {
        value = Uri.decodeComponent(value.substring(1));
      } else if (value.startsWith('epubcfi%28')) {
        value = Uri.decodeComponent(value);
      }
    } on FormatException {
      _fail(EpubCfiMappingReason.invalidCfi);
    }
    final EpubCfi parsed;
    try {
      parsed = EpubCfi.parse(value);
    } on EpubCfiException catch (e) {
      _fail(switch (e.problem) {
        EpubCfiProblem.invalidSyntax => EpubCfiMappingReason.invalidCfi,
        EpubCfiProblem.unsupportedFeature =>
          EpubCfiMappingReason.unsupportedFeature,
        EpubCfiProblem.budgetExceeded => EpubCfiMappingReason.budgetExceeded,
      });
    }
    final first = _item(parsed.startPath);
    final last = _item(parsed.endPath);
    if (!identical(first.element, last.element)) {
      _fail(EpubCfiMappingReason.unsupportedFeature);
    }
    final raw = await _resource(first.resource);
    final projection = raw.projection;
    if (projection == null) _fail(EpubCfiMappingReason.unsupportedFeature);
    final start = raw.xml.point(parsed.startPath.segments.last);
    final end = raw.xml.point(parsed.endPath.segments.last);
    final from = projection.offset(start);
    final to = parsed.isRange ? projection.offset(end, end: true) : from;
    if (parsed.isRange && to <= from) _fail(EpubCfiMappingReason.nonLossless);
    final preferredStart = projection.point(from);
    final preferredEnd = parsed.isRange
        ? projection.point(to, end: true)
        : preferredStart;
    if (!identical(start.chunk, preferredStart.chunk) ||
        start.offset != preferredStart.offset ||
        !identical(end.chunk, preferredEnd.chunk) ||
        end.offset != preferredEnd.offset) {
      _fail(EpubCfiMappingReason.nonLossless);
    }
    final view = await _view(first.resource);
    final range = view.text.range(from, to);
    final quote = parsed.isRange ? projection.quote(start, end) : '';
    if (quote != view.text.textFor(range)) {
      _fail(EpubCfiMappingReason.nonLossless);
    }
    if (expectedQuote != null && quote != expectedQuote) {
      _fail(EpubCfiMappingReason.assertionMismatch);
    }
    check(expectedSource: expectedSource, isCancelled: isCancelled);
    return EpubCfiMapping(
      source: source,
      locator: TextOffsetLocator(
        chapterIndex: view.index,
        offset: 0,
        chapterId: view.text.chapterKey,
        textRange: range,
      ),
      cfis: [parsed.toString()],
      quote: quote,
      previewText: quote.isEmpty ? _excerpt(view.text, from) : quote,
    );
  }

  @override
  Future<EpubCfiMapping> encode(
    ReadingLocator locator, {
    AnnotationSourceIdentity? expectedSource,
    String? expectedQuote,
    bool Function()? isCancelled,
  }) async {
    check(expectedSource: expectedSource, isCancelled: isCancelled);
    final List<TextOffsetLocator> parts = switch (locator) {
      TextOffsetLocator l => [l],
      TextMultiChapterLocator(:final ranges) => ranges,
      _ => _fail(EpubCfiMappingReason.unsupportedFeature),
    };
    final cfis = <String>[];
    final quotes = <String>[];
    String? preview;
    for (final part in parts) {
      check(expectedSource: expectedSource, isCancelled: isCancelled);
      final range = part.textRange;
      if (range == null ||
          part.chapterIndex < 0 ||
          part.chapterIndex >= reading.document.chapters.length ||
          (part.chapterId != null && part.chapterId != range.chapterKey)) {
        _fail(EpubCfiMappingReason.invalidLocation);
      }
      final header = reading.document.chapters[part.chapterIndex];
      final resources = _spine
          .where(
            (s) => s.readerPaths.any(
              (p) => header.sourceKey?.startsWith('epub:$p#') == true,
            ),
          )
          .toList();
      if (resources.length != 1) _fail(EpubCfiMappingReason.ambiguous);
      final item = resources.single;
      final view = await _view(item.resource);
      if (view.index != part.chapterIndex ||
          view.text.validate(range) != TextRangeStatus.resolved) {
        _fail(EpubCfiMappingReason.invalidLocation);
      }
      final raw = await _resource(item.resource);
      final projection = raw.projection!;
      final start = projection.point(range.start);
      final isRange = range.start < range.end;
      final end = isRange ? projection.point(range.end, end: true) : start;
      final quote = isRange ? projection.quote(start, end) : '';
      if (quote != view.text.textFor(range)) {
        _fail(EpubCfiMappingReason.nonLossless);
      }
      final packageSegment = EpubCfiSegment(
        steps: package.pathTo(item.element),
      );
      final startSegment = raw.xml.segment(start);
      final endSegment = raw.xml.segment(end);
      final EpubCfi cfi;
      if (!isRange) {
        cfi = EpubCfi(parent: EpubCfiPath([packageSegment, startSegment]));
      } else {
        var common = 0;
        while (common < startSegment.steps.length &&
            common < endSegment.steps.length &&
            startSegment.steps[common].toString() ==
                endSegment.steps[common].toString()) {
          common++;
        }
        if (common == 0) _fail(EpubCfiMappingReason.nonLossless);
        cfi = EpubCfi(
          parent: EpubCfiPath([
            packageSegment,
            EpubCfiSegment(steps: startSegment.steps.take(common)),
          ]),
          start: EpubCfiPath([
            EpubCfiSegment(
              steps: startSegment.steps.skip(common),
              offset: startSegment.offset,
              assertion: startSegment.assertion,
            ),
          ]),
          end: EpubCfiPath([
            EpubCfiSegment(
              steps: endSegment.steps.skip(common),
              offset: endSegment.offset,
              assertion: endSegment.assertion,
            ),
          ]),
        );
      }
      final encoded = cfi.toString();
      final roundtrip = await resolve(
        encoded,
        expectedSource: source,
        expectedQuote: quote,
        isCancelled: isCancelled,
      );
      if (!sameAnnotationRange(part, roundtrip.locator)) {
        _fail(EpubCfiMappingReason.nonLossless);
      }
      cfis.add(encoded);
      quotes.add(quote);
      preview ??= roundtrip.previewText;
    }
    final quote = quotes.join('\n');
    if (expectedQuote != null && quote != expectedQuote) {
      _fail(EpubCfiMappingReason.assertionMismatch);
    }
    check(expectedSource: expectedSource, isCancelled: isCancelled);
    return EpubCfiMapping(
      source: source,
      locator: locator,
      cfis: cfis,
      quote: quote,
      previewText: quote.isEmpty ? preview ?? '' : quote,
    );
  }

  @override
  Future<void> close() => _closing ??= _close();
  Future<void> _close() async {
    _closed = true;
    await Future.wait([
      for (final pending in _pending.toList())
        pending.then<void>((_) {}, onError: (Object _, StackTrace _) {}),
    ]);
    _resources.clear();
    _views.clear();
    await snapshot.close();
  }
}

String _excerpt(FlowTextIndex index, int offset) {
  var start = (offset - 20).clamp(0, index.text.length);
  var end = (offset + 60).clamp(0, index.text.length);
  if (!cfiTextBoundary(index.text, start)) start++;
  if (!cfiTextBoundary(index.text, end)) end--;
  return index.textFor(index.range(start, end)) ?? '';
}
