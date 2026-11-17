import 'dart:io';

import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/domain/publication/publication.dart';

/// TXT 没有内嵌封面，由展示层根据当前书名和作者绘制默认封面。
class TextPublicationInspector implements PublicationFormatInspector {
  @override
  bool supports(PublicationFormat format) => format == PublicationFormat.text;

  @override
  Future<PublicationInspection?> inspect({
    required PublicationFormat format,
    required Uri location,
  }) async {
    if (!supports(format) || location.scheme != 'file') {
      return null;
    }
    if (!await File.fromUri(location).exists()) {
      return null;
    }
    return const PublicationInspection();
  }
}
