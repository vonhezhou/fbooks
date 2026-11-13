import 'dart:isolate';

import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/data/reader/local_document_bundle.dart';
import 'package:fbooks/domain/publication/publication.dart';

class LocalDocumentPublicationInspector implements PublicationFormatInspector {
  @override
  bool supports(PublicationFormat format) =>
      format == PublicationFormat.markdown || format == PublicationFormat.html;

  @override
  Future<PublicationInspection?> inspect({
    required PublicationFormat format,
    required Uri location,
  }) async {
    if (!supports(format) || location.scheme != 'file') return null;
    final filePath = location.toFilePath();
    return Isolate.run(
      () async => (await openLocalDocumentBundle(
        filePath,
        isMarkdown: format == PublicationFormat.markdown,
      )).inspection,
    );
  }
}
