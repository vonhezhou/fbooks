import 'package:epub_pro/epub_pro.dart';
import 'package:fbooks/data/reader/epub_reading_direction.dart';
import 'package:fbooks/data/reader/epub_resource_path.dart';
import 'package:xml/xml.dart';

/// 按当前 spine 文档解析固定版式声明，保留单项 reflowable 覆盖。
bool epubUsesFixedLayout(
  EpubBookRef book,
  String? contentFileName, {
  ({String path, XmlDocument document})? packageXml,
}) {
  final package = packageXml ?? readEpubPackageXml(book);
  if (package == null) return false;
  final root = package.document.rootElement;
  final metadata = root.childElements
      .where((e) => e.name.local == 'metadata')
      .firstOrNull;
  final declarations =
      metadata?.childElements.where((e) => e.name.local == 'meta').toList() ??
      <XmlElement>[];
  String? layout(String? refines) => declarations
      .where(
        (element) =>
            element.getAttribute('property') == 'rendition:layout' &&
            element.getAttribute('refines') == refines,
      )
      .lastOrNull
      ?.innerText
      .trim()
      .toLowerCase();
  final global = layout(null);
  final legacy = declarations.any(
    (element) =>
        element.getAttribute('name') == 'fixed-layout' &&
        element.getAttribute('content')?.toLowerCase() == 'true',
  );
  final manifest = root.childElements
      .where((e) => e.name.local == 'manifest')
      .firstOrNull;
  final item = manifest?.childElements
      .where(
        (e) =>
            e.name.local == 'item' &&
            contentFileName != null &&
            resolveEpubPath(package.path, e.getAttribute('href')) ==
                normalizeEpubPath(contentFileName),
      )
      .firstOrNull;
  final id = item?.getAttribute('id');
  final spine = root.childElements
      .where((e) => e.name.local == 'spine')
      .firstOrNull;
  final reference = spine?.childElements
      .where(
        (e) =>
            e.name.local == 'itemref' &&
            id != null &&
            e.getAttribute('idref') == id,
      )
      .firstOrNull;
  final properties = (reference?.getAttribute('properties') ?? '').split(
    RegExp(r'\s+'),
  );
  if (properties.contains('rendition:layout-reflowable')) return false;
  if (properties.contains('rendition:layout-pre-paginated')) return true;
  final referenceId = reference?.getAttribute('id');
  final refined =
      (referenceId == null ? null : layout('#$referenceId')) ??
      (id == null ? null : layout('#$id'));
  return switch (refined ?? global) {
    'pre-paginated' => true,
    'reflowable' => false,
    _ => legacy,
  };
}
