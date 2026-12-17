import 'package:epub_pro/epub_pro.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/data/reader/epub_reading_direction.dart';
import 'package:fbooks/data/reader/epub_resource_path.dart';
import 'package:path/path.dart' as path;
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

/// 只按 OPF 明确声明的物理页配对。目录折叠、重排或跳章时不推算相邻页。
FixedSpreadPartner? epubFixedSpreadPartner(
  ({String path, XmlDocument document}) package,
  List<String?> chapters,
  int index,
) {
  final root = package.document.rootElement;
  final spine = root.findElements('spine').singleOrNull;
  final direction = spine?.getAttribute('page-progression-direction');
  if (spine == null || (direction != 'ltr' && direction != 'rtl')) return null;
  final metadata = root.findElements('metadata').singleOrNull;
  final spreads = metadata
      ?.findElements('meta')
      .where((e) => e.getAttribute('property') == 'rendition:spread');
  if (spreads == null ||
      spreads.length > 1 ||
      spreads.any(
        (e) =>
            e.getAttribute('refines') != null ||
            !const {'auto', 'both', 'landscape'}.contains(e.innerText.trim()),
      )) {
    return null;
  }
  final refs = spine.findElements('itemref').toList();
  if (refs.length != chapters.length || index < 0 || index >= refs.length) {
    return null;
  }
  final manifest = root.findElements('manifest').singleOrNull;
  if (manifest == null) return null;
  bool? left(int i) {
    if (i < 0 || i >= refs.length) return null;
    final ref = refs[i];
    final id = ref.getAttribute('idref');
    final chapter = chapters[i];
    if (id == null || chapter == null || ref.getAttribute('linear') == 'no') {
      return null;
    }
    final item = manifest
        .findElements('item')
        .where((e) => e.getAttribute('id') == id)
        .singleOrNull;
    // epub_pro 的章节路径相对 OPF，清单解析结果相对 ZIP 根目录。
    final entry = path.posix.join(path.posix.dirname(package.path), chapter);
    if (item == null ||
        resolveEpubPath(package.path, item.getAttribute('href')) !=
            normalizeEpubPath(entry)) {
      return null;
    }
    final tokens = (ref.getAttribute('properties') ?? '').split(RegExp(r'\s+'));
    if (tokens.any(
      (t) =>
          t == 'rendition:layout-reflowable' ||
          t.startsWith('rendition:spread-') ||
          t == 'rendition:page-spread-center',
    )) {
      return null;
    }
    return switch (tokens
        .where((t) => t.startsWith('page-spread-'))
        .singleOrNull) {
      'page-spread-left' => true,
      'page-spread-right' => false,
      _ => null,
    };
  }

  final current = left(index);
  if (current == null) return null;
  final other = index + (current == (direction == 'ltr') ? 1 : -1);
  final neighbor = left(other);
  if (neighbor == null ||
      neighbor == current ||
      chapters[index] == chapters[other]) {
    return null;
  }
  return (index: other, onLeft: neighbor);
}
