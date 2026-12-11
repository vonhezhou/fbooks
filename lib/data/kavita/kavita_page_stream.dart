import 'dart:convert';
import 'dart:typed_data';

import 'package:fbooks/application/sources/source_catalog.dart';
import 'package:xml/xml.dart';

const _atom = 'http://www.w3.org/2005/Atom';
const _pse = 'http://vaemendis.net/opds-pse/ns';

CatalogPageStream parseKavitaPageStream(
  Uint8List bytes, {
  required String chapter,
  required Object? expectedPages,
  required Uri expectedTemplate,
}) {
  try {
    final root = XmlDocument.parse(utf8.decode(bytes)).rootElement;
    if (root.name.local != 'feed' || root.name.namespaceUri != _atom) {
      throw const FormatException();
    }
    final entries = root.childElements
        .where((e) => e.name.local == 'entry' && e.name.namespaceUri == _atom)
        .where(
          (e) =>
              e.childElements
                  .where(
                    (c) => c.name.local == 'id' && c.name.namespaceUri == _atom,
                  )
                  .single
                  .innerText
                  .trim() ==
              chapter,
        )
        .toList();
    if (entries.length != 1) throw const FormatException();
    final entry = entries.single;
    final links = entry.childElements
        .where(
          (e) =>
              e.name.local == 'link' &&
              e.name.namespaceUri == _atom &&
              e.getAttribute('rel') == 'http://vaemendis.net/opds-pse/stream',
        )
        .toList();
    if (links.length != 1) throw const FormatException();
    final link = links.single;
    String? attribute(String key) => link.attributes
        .where((a) => a.name.local == key && a.name.namespaceUri == _pse)
        .singleOrNull
        ?.value;
    final count = int.tryParse(attribute('count') ?? '');
    final last = attribute('lastRead');
    final lastRead = last == null ? null : int.tryParse(last);
    final href = link.getAttribute('href');
    if (href == null || href.isEmpty) throw const FormatException();
    final template = expectedTemplate.resolve(href);
    final expectedQuery = expectedTemplate.queryParameters;
    final query = template.queryParametersAll;
    if (count == null ||
        count <= 0 ||
        count > 100000 ||
        count != expectedPages ||
        (last != null &&
            (lastRead == null || lastRead < 0 || lastRead > count)) ||
        template.origin != expectedTemplate.origin ||
        template.path != expectedTemplate.path ||
        template.hasFragment ||
        template.userInfo.isNotEmpty ||
        query.length != expectedQuery.length ||
        !expectedQuery.entries.every(
          (e) => query[e.key]?.length == 1 && query[e.key]!.single == e.value,
        ) ||
        !(link.getAttribute('type') ?? '').startsWith('image/')) {
      throw const FormatException();
    }
    final title = entry.childElements
        .where((e) => e.name.local == 'title' && e.name.namespaceUri == _atom)
        .single
        .innerText
        .trim();
    final icon = const [
      '⭘',
      '◔',
      '◑',
      '◕',
      '⬤',
    ].where((value) => title.startsWith('$value ')).firstOrNull;
    // 原始模板含凭据，验证后只返回无密钥的页数／位置／图标。
    return CatalogPageStream(
      pageCount: count,
      lastRead: lastRead,
      progressIcon: icon,
    );
  } catch (_) {
    // XML 和 URI 解析错误可能携带原始密钥，不向外传播原异常。
    throw const FormatException('Invalid Kavita OPDS page stream');
  }
}

bool isKavitaPageImage(Uint8List bytes, String? contentType) {
  if (contentType == null || !contentType.toLowerCase().startsWith('image/')) {
    return false;
  }
  bool starts(List<int> prefix) =>
      bytes.length >= prefix.length &&
      Iterable<int>.generate(prefix.length).every((i) => bytes[i] == prefix[i]);
  return starts([137, 80, 78, 71, 13, 10, 26, 10]) ||
      starts([255, 216, 255]) ||
      starts([71, 73, 70, 56]) ||
      (starts([82, 73, 70, 70]) &&
          bytes.length >= 12 &&
          ascii.decode(bytes.sublist(8, 12), allowInvalid: true) == 'WEBP') ||
      starts([66, 77]);
}
