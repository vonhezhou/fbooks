import 'package:fbooks/application/reader/converted_flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_reading_migration.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/fonts/runtime_font_loader.dart';
import 'package:fbooks/data/reader/epub_flow_compatibility.dart';
import 'package:fbooks/domain/audio/media_overlay.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/converted_flow_book.dart';
import 'package:fbooks/domain/reading/flow_conversion_artifact.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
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
              .convertChapters(publication, isCancelled: isCancelled);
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
      Future<FlowChapter> loadSearch(int index) async {
        checkCancelled();
        return search.loadSearchChapter(index);
      }

      Future<Map<String, int>> loadAnchors(int index) async {
        checkCancelled();
        return anchors.loadUniqueAnchors(index);
      }

      final before = FlowDocument(
        publicationId: publication.id,
        pageDirection: old.document.pageDirection,
        tableOfContents: old.document.tableOfContents,
        chapters: [
          for (var i = 0; i < old.document.chapters.length; i++)
            await loadSearch(i),
        ],
      );
      checkCancelled();
      // 预检仍比较完整正文；仅保留文字证明，不把所有章节渲染树重新常驻内存。
      final targetChapters = <FlowChapter>[];
      if (chapterArtifact != null) {
        for (var i = 0; i < artifact.book.document.chapters.length; i++) {
          checkCancelled();
          final chapter = await chapterArtifact.reader.loadChapter(i);
          targetChapters.add(
            FlowChapter(
              index: chapter.index,
              title: chapter.title,
              text: chapter.text,
              sourceKey: chapter.sourceKey,
            ),
          );
        }
      }
      final proofBook = chapterArtifact == null
          ? artifact.book
          : ConvertedFlowBook(
              document: FlowDocument(
                publicationId: artifact.book.document.publicationId,
                tableOfContents: artifact.book.document.tableOfContents,
                pageDirection: artifact.book.document.pageDirection,
                chapters: targetChapters,
              ),
              anchors: artifact.book.anchors,
              footnotes: artifact.book.footnotes,
              chapterKeyPrefixes: artifact.book.chapterKeyPrefixes,
            );
      final plan = FlowReadingMigrationPlan(
        legacy: before,
        target: proofBook.document,
        chapterAliases: epubFlowChapterAliases(before, artifact.book),
      );
      // 保留无范围章首、目录及配音的数字索引契约；首期不切换章节重排的书。
      if (!plan.documentsMatch ||
          before.chapters.any(
            (chapter) =>
                plan
                    .mapLocator(_chapterStart(chapter))
                    .replacement
                    ?.chapterIndex !=
                chapter.index,
          )) {
        return fallback(FlowCompatibilityReason.changedDocument);
      }
      final identityView = plan.legacyIdentityView(proofBook);
      final converted = selected = chapterArtifact == null
          ? ConvertedFlowReadingSession(
              identityView,
              registerFont: registerFont,
            )
          : ConvertedFlowReadingSession.chapters(
              chapterArtifact,
              chapterKeys: identityView.document.chapters
                  .map((chapter) => chapter.sourceKey!)
                  .toList(),
              registerFont: registerFont,
            );
      final anchorIssues = plan.compareAnchors(
        legacyAnchors: [
          for (var i = 0; i < before.chapters.length; i++) await loadAnchors(i),
        ],
        targetAnchors: [
          for (var i = 0; i < before.chapters.length; i++)
            await converted.loadUniqueAnchors(i),
        ],
      );
      checkCancelled();
      if (anchorIssues.isNotEmpty) {
        return fallback(FlowCompatibilityReason.changedAnchors);
      }
      // 校验旧身份视图，记录保留原样；不把新缓存身份写进用户数据库。
      final identity = FlowReadingMigrationPlan(
        legacy: before,
        target: identityView.document,
      );
      FlowReadingCompatibilityRecords records;
      try {
        records = await loadRecords(publication.id);
      } on Exception {
        return fallback(FlowCompatibilityReason.recordsUnavailable);
      }
      checkCancelled();
      if (!identity
              .mapData(
                progress: records.progress,
                bookmarks: records.bookmarks,
                annotations: records.annotations,
              )
              .canApply ||
          records.speechLocators.any(
            (locator) => identity.mapLocator(locator).issue != null,
          )) {
        return fallback(FlowCompatibilityReason.unsupportedRecords);
      }
      final media = old is FlowMediaOverlayReadingSession
          ? old as FlowMediaOverlayReadingSession
          : null;
      if (media?.hasMediaOverlay == true) {
        final overlay = await media!.loadMediaOverlay();
        if (overlay == null ||
            !await media.isMediaOverlayCurrent() ||
            overlay.cues.any((cue) {
              final result = identity.mapLocator(cue.locator);
              if (result.issue != null) return true;
              final position = result.replacement!;
              final index = FlowTextIndex(
                identityView.document.chapters[position.chapterIndex],
              );
              return FlowTextIndex.normalize(
                    index.textFor(position.textRange!) ?? '',
                  ) !=
                  FlowTextIndex.normalize(cue.text);
            })) {
          return fallback(FlowCompatibilityReason.mediaOverlayMismatch);
        }
        checkCancelled();
        transferred = true;
        return _SelectedFlowSession(converted, mediaDelegate: old);
      }
      legacyClosed = true;
      await old.close();
      checkCancelled();
      transferred = true;
      return _SelectedFlowSession(converted);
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
}

// 兼容性检查不依据布局坐标恢复位置，章首只用于核对一对一索引。
TextOffsetLocator _chapterStart(FlowChapter chapter) => TextOffsetLocator(
  chapterIndex: chapter.index,
  chapterId: chapter.sourceKey,
  offset: 0,
);

class _SelectedFlowSession
    implements
        FlowReadingSession,
        FlowSearchReadingSession,
        FlowLinkReadingSession,
        FlowAnchorReadingSession,
        FlowMediaOverlayReadingSession,
        FlowCompatibilityReadingSession {
  _SelectedFlowSession(
    this.reader, {
    this.mediaDelegate,
    this.compatibilityReason,
  });
  final FlowReadingSession reader;
  final FlowReadingSession? mediaDelegate;
  @override
  final FlowCompatibilityReason? compatibilityReason;
  var _closed = false;

  void _checkOpen() {
    if (_closed) throw StateError('Flow session is closed');
  }

  FlowMediaOverlayReadingSession? get _media {
    final source = mediaDelegate ?? reader;
    return source is FlowMediaOverlayReadingSession
        ? source as FlowMediaOverlayReadingSession
        : null;
  }

  @override
  FlowDocument get document => reader.document;
  @override
  Future<FlowChapter> loadChapter(int index) {
    _checkOpen();
    return reader.loadChapter(index);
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
      await mediaDelegate?.close();
    }
  }
}
