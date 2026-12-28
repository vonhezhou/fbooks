import 'package:fbooks/application/reader/flow_annotation_parts.dart';
import 'package:fbooks/application/reader/converted_flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_reading_migration.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/fonts/runtime_font_loader.dart';
import 'package:fbooks/data/reader/epub_flow_compatibility.dart';
import 'package:fbooks/domain/audio/media_overlay.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/converted_flow_book.dart';
import 'package:fbooks/domain/reading/flow_conversion_artifact.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_chapter_window.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:fbooks/domain/reading/reading_progress.dart';
import 'package:fbooks/domain/reading/reading_bookmark.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:logging/logging.dart';

final _logger = Logger('reader.conversion');

class ConvertingFlowReadingSessionFactory
    implements FlowReadingSessionFactory, CancellableFlowReadingSessionFactory {
  ConvertingFlowReadingSessionFactory({
    required this.legacy,
    required this.converter,
    required this.loadRecords,
    Future<void> Function(FlowEmbeddedFont)? registerFont,
  }) : registerFont = registerFont ?? _loadFont;

  final FlowReadingSessionFactory legacy;
  final Future<FlowPublicationConverter> Function() converter;
  final Future<FlowReadingCompatibilityRecords> Function(String) loadRecords;
  final Future<void> Function(FlowEmbeddedFont) registerFont;

  static Future<void> _loadFont(FlowEmbeddedFont font) async {
    try {
      await loadRuntimeFont(font.family, font.faces);
    } catch (_) {
      _logger.warning('Converted font unavailable; using font fallback.');
    }
  }

  @override
  Future<FlowReadingSession> open(Publication publication) =>
      openCancellable(publication);

  @override
  Future<FlowReadingSession> openCancellable(
    Publication publication, {
    bool Function()? isCancelled,
  }) async {
    void checkCancelled() {
      if (isCancelled?.call() == true) throw const FlowConversionCancelled();
    }

    checkCancelled();
    final old = await legacy.open(publication);
    var legacyClosed = false;
    FlowChapterConversionArtifact? chapterArtifact;
    ConvertedFlowReadingSession? selected;
    var transferred = false;
    try {
      checkCancelled();
      if (publication.format != PublicationFormat.epub) return old;

      FlowReadingSession fallback(FlowCompatibilityReason reason) {
        checkCancelled();
        return _SelectedFlowSession(old, compatibilityReason: reason);
      }

      FlowConversionArtifact artifact;
      try {
        final backend = await converter();
        if (backend is FlowChapterPublicationConverter) {
          chapterArtifact = await (backend as FlowChapterPublicationConverter)
              .convertChapters(
                publication,
                isCancelled: isCancelled,
                sourceDigestHint: old is FlowSourceDigestReadingSession
                    ? (old as FlowSourceDigestReadingSession).sourceDigest
                    : null,
              );
          final result = chapterArtifact.result;
          artifact = FlowConversionArtifact(
            key: chapterArtifact.key,
            book: ConvertedFlowBook(
              document: result.index.document,
              anchors: result.index.anchors,
              footnotes: result.index.footnotes,
              chapterKeyPrefixes: result.index.chapterKeyPrefixes,
            ),
            notices: result.notices,
            unavailableResources: result.unavailableResources,
          );
        } else {
          artifact = await backend.convert(
            publication,
            isCancelled: isCancelled,
          );
        }
      } on FlowConversionCancelled {
        rethrow;
      } on Exception {
        return fallback(FlowCompatibilityReason.conversionUnavailable);
      }
      checkCancelled();
      _logger.fine('EPUB conversion artifact ready.');
      final search = old is FlowSearchReadingSession
          ? old as FlowSearchReadingSession
          : null;
      final anchors = old is FlowAnchorReadingSession
          ? old as FlowAnchorReadingSession
          : null;
      if (search == null ||
          anchors == null ||
          old.document.chapters.length !=
              artifact.book.document.chapters.length) {
        return fallback(FlowCompatibilityReason.changedDocument);
      }
      _logger.fine('EPUB compatibility preflight started.');
      final proof = await _verifyChapters(
        publication.id,
        old,
        search,
        anchors,
        artifact.book,
        chapterArtifact == null
            ? (i) async => artifact.book.document.chapters[i]
            : chapterArtifact.reader.loadChapter,
        checkCancelled,
      );
      _logger.fine('EPUB compatibility preflight finished.');
      if (proof.reason != null) return fallback(proof.reason!);
      final originalIdentity = old is FlowAnnotationEvidenceReadingSession
          ? (old as FlowAnnotationEvidenceReadingSession)
                .annotationSourceIdentity
          : null;
      // 只有实际固定输入与产物来源一致时才传递证明，不能信任产物查询键本身。
      final selectedIdentity =
          originalIdentity?.sha256 == artifact.key.sourceDigest
          ? originalIdentity
          : null;
      final converted = selected = chapterArtifact == null
          ? ConvertedFlowReadingSession.withChapterKeys(
              artifact.book,
              chapterKeys: proof.keys,
              registerFont: registerFont,
            )
          : ConvertedFlowReadingSession.chapters(
              chapterArtifact,
              chapterKeys: proof.keys,
              registerFont: registerFont,
            );
      checkCancelled();
      // 转换产物不保存 XHTML。仅同一固定输入的版式章节可按需取原文。
      final hasLayout = old is FlowFixedLayoutSource &&
          old.sourceDigest == artifact.key.sourceDigest &&
          converted.document.chapters.any(
            (chapter) => chapter.layoutFeatures.length == 1,
          );
      if (proof.retainLegacy || hasLayout) {
        transferred = true;
        return _SelectedFlowSession(
          converted,
          original: old,
          previewLayout: hasLayout,
          sourceIdentity: selectedIdentity,
        );
      }
      legacyClosed = true;
      _logger.fine('EPUB legacy session close started.');
      await old.close();
      _logger.fine('EPUB legacy session close finished.');
      checkCancelled();
      transferred = true;
      return _SelectedFlowSession(converted, sourceIdentity: selectedIdentity);
    } on FlowConversionCancelled {
      if (!legacyClosed) await old.close();
      rethrow;
    } on Exception {
      if (!legacyClosed && isCancelled?.call() != true) {
        // 预检资源读取失败不撤销已经可用的旧会话，重开时重新检查。
        return _SelectedFlowSession(
          old,
          compatibilityReason: FlowCompatibilityReason.changedDocument,
        );
      }
      if (!legacyClosed) await old.close();
      rethrow;
    } catch (_) {
      if (!legacyClosed) await old.close();
      rethrow;
    } finally {
      if (!transferred) {
        if (selected != null) {
          await selected.close();
        } else {
          await chapterArtifact?.reader.close();
        }
      }
    }
  }

  Future<
    ({List<String> keys, bool retainLegacy, FlowCompatibilityReason? reason})
  >
  _verifyChapters(
    String publicationId,
    FlowReadingSession old,
    FlowSearchReadingSession search,
    FlowAnchorReadingSession anchors,
    ConvertedFlowBook book,
    Future<FlowChapter> Function(int) readAfter,
    void Function() check,
  ) async {
    ({List<String> keys, bool retainLegacy, FlowCompatibilityReason? reason})
    fail(FlowCompatibilityReason reason) =>
        (keys: const [], retainLegacy: false, reason: reason);
    final headers = FlowDocument(
      publicationId: publicationId,
      chapters: [
        for (final chapter in old.document.chapters)
          FlowChapter(
            index: chapter.index,
            title: chapter.title,
            text: '',
            sourceKey: chapter.sourceKey,
          ),
      ],
    );
    final targetHeaders = FlowDocument(
      publicationId: book.document.publicationId,
      chapters: [
        for (final chapter in book.document.chapters)
          FlowChapter(
            index: chapter.index,
            title: chapter.title,
            text: '',
            sourceKey: chapter.sourceKey,
          ),
      ],
    );
    final aliases = epubFlowChapterAliases(headers, book);
    // 空章头只验证完整身份与顺序；不作为正文或存量记录的证明。
    final shape = FlowReadingMigrationPlan(
      legacy: headers,
      target: targetHeaders,
      chapterAliases: aliases,
    );
    if (!shape.documentsMatch ||
        headers.chapters.any(
          (chapter) =>
              shape
                  .mapLocator(_chapterStart(chapter))
                  .replacement
                  ?.chapterIndex !=
              chapter.index,
        )) {
      return fail(FlowCompatibilityReason.changedDocument);
    }
    // 单章且句柄已固定输入时，只在本次开书内保留已读正文，供稍后加载的最新记录验证。
    // 多章继续按原预算释放正文，不能把此处扩成整书缓存或跨开书的兼容证明。
    final retainSingleChapter =
        headers.chapters.length == 1 && old is FlowSourceDigestReadingSession;
    FlowChapter? fixedChapter;
    Future<FlowChapter> readBefore(int i) async {
      check();
      final retained = fixedChapter;
      if (retained != null && retained.index == i) return retained;
      final chapter = await search.loadSearchChapter(i);
      if (chapter.index != i ||
          chapter.sourceKey != headers.chapters[i].sourceKey) {
        throw const FormatException(
          'Legacy chapter identity changed during preflight',
        );
      }
      if (retainSingleChapter) fixedChapter = chapter;
      return chapter;
    }

    Future<T> readForProof<T>(
      int i,
      String kind,
      Future<T> Function() read,
    ) async {
      if (_logger.isLoggable(Level.FINEST)) {
        _logger.finest('EPUB preflight $i $kind started.');
      }
      final value = await read();
      if (_logger.isLoggable(Level.FINEST)) {
        _logger.finest('EPUB preflight $i $kind finished.');
      }
      return value;
    }

    int characters(int i) =>
        book.document.chapters[i].estimatedCharacterCount ??
        book.document.chapters[i].text.length;

    Future<({bool matches, Map<String, int> anchors})> proveChapter(
      int i,
    ) async {
      check();
      if (_logger.isLoggable(Level.FINER) && i % 16 == 0) {
        _logger.finer('EPUB chapter preflight $i/${headers.chapters.length}.');
      }
      final legacyRead = readForProof(i, 'legacy read', () => readBefore(i));
      Future<FlowChapter> readConverted() async {
        // 超长单章先等旧正文到位，减少解析中间树与目标分窗对象同时在途。
        // 锚点仍并发；取消后不再启动目标 I/O，外层 wait 排空已开始的读取。
        if (headers.chapters.length == 1 && characters(i) > 32768) {
          await legacyRead;
          check();
        }
        return readAfter(i);
      }

      // 内外两层 wait 都排空全部已启动读取，不泄露晚到的 I/O 错误。
      final loaded = await Future.wait<Object>([
        legacyRead,
        readForProof(i, 'converted read', readConverted),
        readForProof(i, 'anchor read', () => anchors.loadUniqueAnchors(i)),
      ]);
      check();
      final before = loaded[0] as FlowChapter;
      final after = loaded[1] as FlowChapter;
      final matches =
          after.index == i &&
          after.sourceKey == targetHeaders.chapters[i].sourceKey &&
          FlowReadingMigrationPlan.chapter(
            publicationId: publicationId,
            legacyChapter: before,
            targetChapter: after,
            chapterAliases: aliases,
          ).documentsMatch;
      if (_logger.isLoggable(Level.FINEST)) {
        _logger.finest('EPUB preflight $i comparison finished.');
      }
      return (matches: matches, anchors: loaded[2] as Map<String, int>);
    }

    final legacyAnchors = <Map<String, int>>[];
    for (var start = 0; start < headers.chapters.length;) {
      // 小章最多四章共享原32K规范单位预算；超长章继续单章读取。
      var end = start + 1;
      var total = characters(start);
      while (end < headers.chapters.length &&
          end - start < 4 &&
          characters(end) <= 32768 - total) {
        total += characters(end);
        end++;
      }
      late List<({bool matches, Map<String, int> anchors})> proofs;
      try {
        proofs = await Future.wait([
          for (var i = start; i < end; i++) proveChapter(i),
        ]);
      } catch (_) {
        // 已接受的取消仍优先于并发 I/O 错误。
        check();
        rethrow;
      }
      check();
      for (final proof in proofs) {
        if (!proof.matches) {
          return fail(FlowCompatibilityReason.changedDocument);
        }
        legacyAnchors.add(proof.anchors);
      }
      start = end;
    }
    _logger.fine('EPUB anchor comparison started.');
    final anchorIssues = shape.compareAnchors(
      legacyAnchors: legacyAnchors,
      targetAnchors: [
        for (final chapter in book.anchors)
          {
            for (final entry in chapter.entries)
              if (entry.value.length == 1) entry.key: entry.value.single,
          },
      ],
    );
    check();
    if (anchorIssues.isNotEmpty) {
      return fail(FlowCompatibilityReason.changedAnchors);
    }
    _logger.fine('EPUB anchor comparison finished.');
    FlowReadingCompatibilityRecords records;
    try {
      _logger.fine('EPUB record loading started.');
      records = await loadRecords(publicationId);
      _logger.fine('EPUB record loading finished.');
    } on Exception {
      return fail(FlowCompatibilityReason.recordsUnavailable);
    }
    check();
    final positions = {
      for (final chapter in headers.chapters) chapter.sourceKey!: chapter.index,
    };
    int? chapterFor(ReadingLocator locator) {
      if (locator is! TextOffsetLocator) return null;
      final key = locator.textRange?.chapterKey ?? locator.chapterId;
      if (key != null) return positions[key];
      final i = locator.chapterIndex;
      return i >= 0 && i < headers.chapters.length ? i : null;
    }

    final groups = <int, _ChapterProofRecords>{};
    _ChapterProofRecords? group(ReadingLocator locator) {
      final i = chapterFor(locator);
      return i == null ? null : groups.putIfAbsent(i, _ChapterProofRecords.new);
    }

    if (records.progress case final progress?) {
      final target = group(progress.locator);
      if (target == null) {
        return fail(FlowCompatibilityReason.unsupportedRecords);
      }
      target.progress = progress;
    }
    for (final bookmark in records.bookmarks) {
      final target = group(bookmark.locator);
      if (target == null) {
        return fail(FlowCompatibilityReason.unsupportedRecords);
      }
      target.bookmarks.add(bookmark);
    }
    for (final annotation in records.annotations) {
      final parts = flowAnnotationParts(
        annotation,
        chapterPositions: positions,
      );
      if (parts == null) {
        return fail(FlowCompatibilityReason.unsupportedRecords);
      }
      for (final part in parts) {
        final target = group(part.locator);
        if (target == null) {
          return fail(FlowCompatibilityReason.unsupportedRecords);
        }
        // 仅为逐章证明投影，不写库、不拆分用户的一条批注。
        target.annotations.add(
          ReadingAnnotation(
            id: annotation.id,
            publicationId: annotation.publicationId,
            locator: part.locator,
            quote: part.quote,
            color: annotation.color,
            note: annotation.note,
            createdAt: annotation.createdAt,
            updatedAt: annotation.updatedAt,
          ),
        );
      }
    }
    for (final locator in records.speechLocators) {
      final target = group(locator);
      if (target == null) {
        return fail(FlowCompatibilityReason.unsupportedRecords);
      }
      target.speech.add(locator);
    }
    // 全文与锚点已证明不变；为实际记录取得旧正文，按同一旧身份规则检查。
    for (final entry in groups.entries) {
      final before = await readBefore(entry.key);
      final identity = FlowReadingMigrationPlan.chapter(
        publicationId: publicationId,
        legacyChapter: before,
        targetChapter: before,
      );
      final data = entry.value;
      if (!identity
              .mapData(
                progress: data.progress,
                bookmarks: data.bookmarks,
                annotations: data.annotations,
              )
              .canApply ||
          data.speech.any(
            (locator) => identity.mapLocator(locator).issue != null,
          )) {
        return fail(FlowCompatibilityReason.unsupportedRecords);
      }
    }
    final media = old is FlowMediaOverlayReadingSession
        ? old as FlowMediaOverlayReadingSession
        : null;
    if (media?.hasMediaOverlay == true) {
      final overlay = await media!.loadMediaOverlay();
      if (overlay == null || !await media.isMediaOverlayCurrent()) {
        return fail(FlowCompatibilityReason.mediaOverlayMismatch);
      }
      final cues = <int, List<MediaOverlayCue>>{};
      for (final cue in overlay.cues) {
        final i = chapterFor(cue.locator);
        if (i == null) {
          return fail(FlowCompatibilityReason.mediaOverlayMismatch);
        }
        (cues[i] ??= []).add(cue);
      }
      for (final entry in cues.entries) {
        final before = await readBefore(entry.key);
        final identity = FlowReadingMigrationPlan.chapter(
          publicationId: publicationId,
          legacyChapter: before,
          targetChapter: before,
        );
        final text = FlowTextIndex(before);
        for (final cue in entry.value) {
          final mapped = identity.mapLocator(cue.locator);
          if (mapped.issue != null ||
              FlowTextIndex.normalize(
                    text.textFor(mapped.replacement!.textRange!) ?? '',
                  ) !=
                  FlowTextIndex.normalize(cue.text)) {
            return fail(FlowCompatibilityReason.mediaOverlayMismatch);
          }
        }
      }
      if (!await media.isMediaOverlayCurrent()) {
        return fail(FlowCompatibilityReason.mediaOverlayMismatch);
      }
    }
    check();
    return (
      keys: List<String>.unmodifiable(
        headers.chapters.map((chapter) => chapter.sourceKey!),
      ),
      retainLegacy: media?.hasMediaOverlay == true,
      reason: null,
    );
  }
}

class _ChapterProofRecords {
  ReadingProgress? progress;
  final bookmarks = <ReadingBookmark>[];
  final annotations = <ReadingAnnotation>[];
  final speech = <ReadingLocator>[];
}

// 兼容性检查不依据布局坐标恢复位置，章首只用于核对一对一索引。
TextOffsetLocator _chapterStart(FlowChapter chapter) => TextOffsetLocator(
  chapterIndex: chapter.index,
  chapterId: chapter.sourceKey,
  offset: 0,
);

class _SelectedFlowSession
    implements
        FlowFixedSpreadSource,
        FlowSearchReadingSession,
        FlowLinkReadingSession,
        FlowAnchorReadingSession,
        FlowMediaOverlayReadingSession,
        FlowCompatibilityReadingSession,
        FlowAnnotationEvidenceReadingSession,
        FlowChapterWindowReader {
  _SelectedFlowSession(
    this.reader, {
    this.original,
    this.previewLayout = false,
    this.compatibilityReason,
    this.sourceIdentity,
  });
  final AnnotationSourceIdentity? sourceIdentity;
  @override
  AnnotationSourceIdentity? get annotationSourceIdentity {
    if (_closed) return null;
    final source = reader;
    return sourceIdentity ??
        (source is FlowAnnotationEvidenceReadingSession
            ? (source as FlowAnnotationEvidenceReadingSession)
                  .annotationSourceIdentity
            : null);
  }

  final FlowReadingSession reader;
  final FlowReadingSession? original;
  final bool previewLayout;
  @override
  final FlowCompatibilityReason? compatibilityReason;
  var _closed = false;

  void _checkOpen() {
    if (_closed) throw StateError('Flow session is closed');
  }

  FlowMediaOverlayReadingSession? get _media {
    final source = original ?? reader;
    return source is FlowMediaOverlayReadingSession
        ? source as FlowMediaOverlayReadingSession
        : null;
  }

  @override
  Future<FixedSpreadPartner?> fixedSpreadPartner(int index) async {
    _checkOpen();
    if (!previewLayout) return null;
    final partner = await (original as FlowFixedLayoutSource)
        .fixedSpreadPartner(index);
    _checkOpen();
    return partner;
  }

  @override
  FlowDocument get document => reader.document;
  @override
  Future<FlowChapter> loadChapter(int index) async {
    _checkOpen();
    final chapter = await reader.loadChapter(index);
    _checkOpen();
    if (!previewLayout || chapter.layoutFeatures.length != 1) {
      return chapter;
    }
    String? html;
    try {
      html = await (original as FlowFixedLayoutSource)
          .loadFixedLayoutHtml(
            index,
            vertical: chapter.layoutFeatures.single == FlowLayoutFeature.verticalWriting,
          );
    } on Exception {
      // 可选预览读取失败不影响已验证的可重排正文。
      _logger.fine('Layout preview markup unavailable.');
    }
    _checkOpen();
    if (html == null) return chapter;
    return FlowChapter(
      index: chapter.index,
      title: chapter.title,
      text: chapter.text,
      sourceKey: chapter.sourceKey,
      blocks: chapter.blocks,
      inlines: chapter.inlines,
      embeddedFonts: chapter.embeddedFonts,
      hasMixedImages: chapter.hasMixedImages,
      requiresSpatialLayout: chapter.requiresSpatialLayout,
      estimatedCharacterCount: chapter.estimatedCharacterCount,
      layoutFeatures: chapter.layoutFeatures,
      fixedLayoutHtml: html,
    );
  }

  @override
  FlowChapterWindowIndex? chapterWindows(int chapter) {
    _checkOpen();
    final source = reader;
    return source is FlowChapterWindowReader
        ? (source as FlowChapterWindowReader).chapterWindows(chapter)
        : null;
  }

  @override
  Future<FlowChapterWindow> loadWindow(int chapter, int window) {
    _checkOpen();
    final source = reader;
    if (source is! FlowChapterWindowReader) {
      throw StateError('No chapter windows');
    }
    return (source as FlowChapterWindowReader).loadWindow(chapter, window);
  }

  @override
  Future<FlowChapter> loadSearchChapter(int index) {
    _checkOpen();
    final source = reader;
    return source is FlowSearchReadingSession
        ? (source as FlowSearchReadingSession).loadSearchChapter(index)
        : source.loadChapter(index);
  }

  @override
  Future<FlowLinkContent?> loadLinkContent(FlowLinkTarget target) async {
    _checkOpen();
    final source = reader;
    return source is FlowLinkReadingSession
        ? (source as FlowLinkReadingSession).loadLinkContent(target)
        : null;
  }

  @override
  Future<Map<String, int>> loadUniqueAnchors(int chapterIndex) async {
    _checkOpen();
    final source = reader;
    return source is FlowAnchorReadingSession
        ? (source as FlowAnchorReadingSession).loadUniqueAnchors(chapterIndex)
        : const {};
  }

  @override
  bool get hasMediaOverlay => _media?.hasMediaOverlay ?? false;
  @override
  Future<bool> isMediaOverlayCurrent() async {
    _checkOpen();
    return await _media?.isMediaOverlayCurrent() ?? false;
  }

  @override
  Future<MediaOverlayPlan?> loadMediaOverlay() async {
    _checkOpen();
    return _media?.loadMediaOverlay();
  }

  @override
  Future<Uri> prepareOverlayAudio(String resource, Uri cacheRoot) {
    _checkOpen();
    final media = _media;
    if (media == null) throw UnsupportedError('No packaged audio');
    return media.prepareOverlayAudio(resource, cacheRoot);
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    try {
      await reader.close();
    } finally {
      await original?.close();
    }
  }
}
