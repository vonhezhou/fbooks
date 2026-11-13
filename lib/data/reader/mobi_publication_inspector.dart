import 'dart:isolate';

import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/data/reader/mobi_flow_book.dart';
import 'package:fbooks/domain/publication/publication.dart';

class MobiPublicationInspector implements PublicationFormatInspector {
  @override
  bool supports(PublicationFormat format) => format == PublicationFormat.mobi;

  @override
  Future<PublicationInspection?> inspect({
    required PublicationFormat format,
    required Uri location,
  }) async {
    if (!supports(format) || location.scheme != 'file') return null;
    final filePath = location.toFilePath();
    // 完整解析验证容器和 DRM。异常交给导入流程清理托管副本。
    return Isolate.run(
      () async => (await MobiFlowBook.open(filePath)).inspection,
    );
  }
}
