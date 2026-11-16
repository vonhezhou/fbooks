import 'dart:typed_data';

import 'package:epub_pro/epub_pro.dart';
import 'package:fbooks/data/reader/markup_document.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:xml/xml.dart';

/// 原始 OPF 保留声明缺省与 default 的区别，epub_pro 的 ltr 布尔值会丢失该信息。
FlowReadingDirection epubReadingDirection(EpubBookRef book) {
  final container = book.epubArchive.findFile('META-INF/container.xml');
  if (container == null) return FlowReadingDirection.automatic;
  final document = XmlDocument.parse(
    decodeMarkupText(Uint8List.fromList(container.content)),
  );
  final root = document.descendants
      .whereType<XmlElement>()
      .where((e) => e.name.local == 'rootfile')
      .firstOrNull;
  final file = book.epubArchive.findFile(root?.getAttribute('full-path') ?? '');
  if (file == null) return FlowReadingDirection.automatic;
  final package = XmlDocument.parse(
    decodeMarkupText(Uint8List.fromList(file.content)),
  );
  final spine = package.rootElement.childElements
      .where((e) => e.name.local == 'spine')
      .firstOrNull;
  return switch (spine
      ?.getAttribute('page-progression-direction')
      ?.trim()
      .toLowerCase()) {
    'ltr' => FlowReadingDirection.leftToRight,
    'rtl' => FlowReadingDirection.rightToLeft,
    _ => FlowReadingDirection.automatic,
  };
}
