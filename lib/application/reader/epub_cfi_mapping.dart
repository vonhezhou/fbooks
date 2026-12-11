import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/reading/annotation_anchor_proof.dart';
import 'package:fbooks/domain/reading/epub_cfi_mapping.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

class EpubCfiMappingCancelled implements Exception {
  const EpubCfiMappingCancelled();
}

/// 原件与当前阅读会话必须具有相同强身份；关闭不释放调用方的阅读会话。
abstract interface class EpubCfiMappingSession {
  Future<EpubCfiMapping> resolve(
    String cfi, {
    AnnotationSourceIdentity? expectedSource,
    String? expectedQuote,
    bool Function()? isCancelled,
  });
  Future<EpubCfiMapping> encode(
    ReadingLocator locator, {
    AnnotationSourceIdentity? expectedSource,
    String? expectedQuote,
    bool Function()? isCancelled,
  });
  Future<void> close();
}

typedef EpubCfiMappingFactory = Future<EpubCfiMappingSession> Function(
  Publication publication,
  FlowReadingSession readingSession, {
  bool Function()? isCancelled,
});
