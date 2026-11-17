import 'dart:typed_data';

import 'package:epub_pro/epub_pro.dart';
import 'package:fbooks/data/reader/markup_document.dart';
import 'package:fbooks/domain/reading/flow_reading_direction.dart';
import 'package:xml/xml.dart';

/// 读取包声明，保留第三方解析器尚未暴露的原始属性。
({String path, XmlDocument document})? readEpubPackageXml(EpubBookRef book) {
  final container = book.epubArchive.findFile('META-INF/container.xml');
  if (container == null) return null;
  final document = XmlDocument.parse(
    decodeMarkupText(Uint8List.fromList(container.content)),
  );
  final root = document.descendants
      .whereType<XmlElement>()
      .where((element) => element.name.local == 'rootfile')
      .firstOrNull;
  final sourcePath = root?.getAttribute('full-path');
  final file = book.epubArchive.findFile(sourcePath ?? '');
  if (sourcePath == null || file == null) return null;
  return (
    path: sourcePath,
    document: XmlDocument.parse(
      decodeMarkupText(Uint8List.fromList(file.content)),
    ),
  );
}

/// 原始 OPF 保留声明缺省与 default 的区别，epub_pro 的 ltr 布尔值会丢失该信息。
FlowReadingDirection epubReadingDirection(EpubBookRef book) {
  final package = readEpubPackageXml(book);
  final spine = package?.document.rootElement.childElements
      .where((element) => element.name.local == 'spine')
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
