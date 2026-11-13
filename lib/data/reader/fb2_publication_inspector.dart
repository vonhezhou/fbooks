import 'dart:isolate';

import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/data/reader/fb2_flow_book.dart';
import 'package:fbooks/domain/publication/publication.dart';

class Fb2PublicationInspector implements PublicationFormatInspector {
  @override
  bool supports(PublicationFormat format) => format == PublicationFormat.fb2;

  @override
  Future<PublicationInspection?> inspect({
    required PublicationFormat format,
    required Uri location,
  }) async {
    if (!supports(format) || location.scheme != 'file') return null;
    final filePath = location.toFilePath();
    return Isolate.run(
      () async => (await openFb2FlowBook(filePath)).inspection,
    );
  }
}
