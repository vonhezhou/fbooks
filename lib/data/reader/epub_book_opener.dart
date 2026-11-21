import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:epub_pro/epub_pro.dart';
import 'package:fbooks/data/reader/markup_document.dart';
import 'package:xml/xml.dart';

// epub_pro 5.6.0 把合法的 properties token 列表按单字符串比较。
// 仅处理已确认的目录识别错误；普通书不重打包，其他解析错误原样传播。
Future<EpubBookRef> openEpubBook(Uint8List bytes) async {
  try {
    return await EpubReader.openBook(bytes);
  } on Exception catch (error) {
    if (error.toString() !=
        'Exception: EPUB parsing error: TOC item, not found in EPUB manifest.') {
      rethrow;
    }
    final archive = ZipDecoder().decodeBytes(bytes);
    final container = archive.findFile('META-INF/container.xml');
    if (container == null) rethrow;
    final rootfiles =
        XmlDocument.parse(
              decodeMarkupText(Uint8List.fromList(container.content)),
            ).rootElement.descendants
            .whereType<XmlElement>()
            .where((element) => element.name.local == 'rootfile');
    final packagePath = rootfiles.firstOrNull?.getAttribute('full-path');
    final original = packagePath == null ? null : archive.findFile(packagePath);
    if (original == null) rethrow;
    final originalBytes = Uint8List.fromList(original.content);
    final document = XmlDocument.parse(decodeMarkupText(originalBytes));
    const namespace = 'http://www.idpf.org/2007/opf';
    final candidates = [
      for (final manifest in document.rootElement.findElements(
        'manifest',
        namespace: namespace,
      ))
        ...manifest
            .findElements('item', namespace: namespace)
            .where(
              (item) => (item.getAttribute('properties') ?? '')
                  .split(RegExp(r'[ \t\r\n]+'))
                  .contains('nav'),
            ),
    ];
    if (candidates.isEmpty) rethrow;
    if (candidates.length != 1) {
      throw const FormatException('Ambiguous EPUB navigation declaration');
    }
    final navigation = candidates.single;
    final id = navigation.getAttribute('id');
    final properties = navigation.getAttribute('properties');
    if (id == null || id.isEmpty || properties == 'nav') rethrow;
    navigation.setAttribute('properties', 'nav');
    archive.addFile(ArchiveFile.string(packagePath!, document.toXmlString()));
    final parsed = await EpubReader.openBook(ZipEncoder().encode(archive));
    // 解析完成后恢复原始包字节与公开 schema，后续标识符、降级判断及追溯不读简化视图。
    parsed.epubArchive.addFile(
      ArchiveFile(packagePath, originalBytes.length, originalBytes),
    );
    final schema = parsed.schema!;
    final package = schema.package!;
    final manifest = EpubManifest(
      items: [
        for (final item in package.manifest!.items)
          if (item.id != id)
            item
          else
            EpubManifestItem(
              id: item.id,
              href: item.href,
              mediaType: item.mediaType,
              mediaOverlay: item.mediaOverlay,
              requiredNamespace: item.requiredNamespace,
              requiredModules: item.requiredModules,
              fallback: item.fallback,
              fallbackStyle: item.fallbackStyle,
              properties: properties,
            ),
      ],
    );
    return EpubBookRef(
      epubArchive: parsed.epubArchive,
      title: parsed.title,
      author: parsed.author,
      authors: parsed.authors,
      content: parsed.content,
      schema: EpubSchema(
        package: package.copyWith(manifest: manifest),
        navigation: schema.navigation,
        contentDirectoryPath: schema.contentDirectoryPath,
      ),
    );
  }
}
