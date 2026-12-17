import 'package:fbooks/domain/audio/media_overlay.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';

abstract interface class FlowReadingSession {
  FlowDocument get document;

  /// Loads a chapter only when the reader needs to display it.
  ///
  /// EPUB sessions use this boundary to defer XHTML parsing and resource
  /// extraction; plain text sessions return their already-loaded chapter.
  Future<FlowChapter> loadChapter(int index);

  /// Releases reader resources held outside the UI isolate.
  Future<void> close();
}

/// 相邻章在物理书页上的位置，与应用界面语言无关。
typedef FixedSpreadPartner = ({int index, bool onLeft});

abstract interface class FlowFixedSpreadSource implements FlowReadingSession {
  Future<FixedSpreadPartner?> fixedSpreadPartner(int index);
}

// 静态叠图可引用整本书共用的定位样式。该预算不放宽单图、正文或竖排的限制。
const fixedLayerLimit = 16;
const fixedLayerCssLimit = 512 * 1024;
const fixedLayerMarkupLimit = fixedLayerCssLimit + 16 * 1024;

/// 只向已核对输入摘要和章节顺序的阅读会话提供版式预览原文。
abstract interface class FlowFixedLayoutSource
    implements FlowSourceDigestReadingSession, FlowFixedSpreadSource {
  Future<String?> loadFixedLayoutHtml(int index, {bool vertical = false});
}

abstract interface class FlowReadingSessionFactory {
  Future<FlowReadingSession> open(Publication publication);
}

abstract interface class CancellableFlowReadingSessionFactory {
  Future<FlowReadingSession> openCancellable(
    Publication publication, {
    bool Function()? isCancelled,
  });
}

enum FlowCompatibilityReason {
  conversionUnavailable,
  changedDocument,
  changedAnchors,
  unsupportedRecords,
  recordsUnavailable,
  mediaOverlayMismatch,
}

abstract interface class FlowCompatibilityReadingSession {
  FlowCompatibilityReason? get compatibilityReason;
}

/// 为全书搜索提供不保留渲染资源的章节正文。
abstract interface class FlowSearchReadingSession {
  Future<FlowChapter> loadSearchChapter(int index);
}

/// 当前句柄已固定的原始输入摘要，仅供查询派生产物；不能替代原件最终复核。
abstract interface class FlowSourceDigestReadingSession {
  String get sourceDigest;
}

/// 只有实际读取固定输入的实现才能提供；缓存键摘要不能自动升级为此证明。
abstract interface class FlowAnnotationEvidenceReadingSession {
  AnnotationSourceIdentity? get annotationSourceIdentity;
}

/// 按需解析出版物链接目标，重复或缺失锚点返回空值。
abstract interface class FlowLinkReadingSession {
  Future<FlowLinkContent?> loadLinkContent(FlowLinkTarget target);
}

abstract interface class FlowAnchorReadingSession {
  Future<Map<String, int>> loadUniqueAnchors(int chapterIndex);
}

/// 包内同步配音的时间映射和按需音频缓存。
abstract interface class FlowMediaOverlayReadingSession {
  bool get hasMediaOverlay;
  Future<bool> isMediaOverlayCurrent();
  Future<MediaOverlayPlan?> loadMediaOverlay();
  Future<Uri> prepareOverlayAudio(String resource, Uri cacheRoot);
}
