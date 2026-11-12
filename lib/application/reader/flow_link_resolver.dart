import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';

FlowLinkTarget? decodeFlowLink(String? value) {
  final uri = value == null ? null : Uri.tryParse(value);
  if (uri == null ||
      uri.scheme != 'fbooks' ||
      uri.host != 'chapter' ||
      uri.pathSegments.length != 1) {
    return null;
  }
  return FlowLinkTarget(
    chapterIndex: int.tryParse(uri.pathSegments.single) ?? -1,
    anchor: uri.queryParameters['anchor'],
    isFootnote: uri.queryParameters['note'] == '1',
  );
}

String encodeFlowLink(FlowLinkTarget target) => Uri(
  scheme: 'fbooks',
  host: 'chapter',
  path: '/${target.chapterIndex}',
  queryParameters: {
    if (target.anchor case final anchor? when anchor.isNotEmpty)
      'anchor': anchor,
    if (target.isFootnote) 'note': '1',
  },
).toString();

Future<FlowLinkContent?> resolveFlowLink(
  FlowReadingSession session,
  FlowLinkTarget target,
) async {
  if (target.chapterIndex < 0 ||
      target.chapterIndex >= session.document.chapters.length) {
    return null;
  }
  if (session is FlowLinkReadingSession) {
    return (session as FlowLinkReadingSession).loadLinkContent(target);
  }
  if (target.anchor?.isNotEmpty == true || target.isFootnote) return null;
  final chapter = await session.loadChapter(target.chapterIndex);
  final index = FlowTextIndex(chapter);
  return FlowLinkContent(
    locator: TextOffsetLocator(
      chapterIndex: target.chapterIndex,
      offset: 0,
      chapterId: index.chapterKey,
      textRange: index.range(0, 0),
    ),
  );
}
