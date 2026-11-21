import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:fbooks/data/reader/epub_resource_path.dart';
import 'package:xml/xml.dart';

// EPUB 3.3 §4.4：只还原声明为字体的 IDPF 混淆资源，不处理正文或未知加密算法。
class EpubFontObfuscation {
  EpubFontObfuscation._(this._paths, this._key);

  static const algorithm = 'http://www.idpf.org/2008/embedding';
  static const _container = 'urn:oasis:names:tc:opendocument:xmlns:container';
  static const _encryption = 'http://www.w3.org/2001/04/xmlenc#';
  static const _opf = 'http://www.idpf.org/2007/opf';
  static const _dc = 'http://purl.org/dc/elements/1.1/';
  final Set<String> _paths;
  final List<int> _key;

  static bool isSupportedFont(String? mime) => const {
    'font/ttf',
    'font/otf',
    'font/truetype',
    'font/opentype',
    'application/font-sfnt',
    'application/vnd.ms-opentype',
    'application/x-font-ttf',
    'application/x-font-opentype',
  }.contains(mime?.toLowerCase());

  factory EpubFontObfuscation.parse({
    required String? encryptionXml,
    required XmlDocument package,
    required String packagePath,
  }) {
    if (encryptionXml == null) return EpubFontObfuscation._({}, const []);
    Never invalid() => throw const FormatException(
      'Unsupported or invalid EPUB font obfuscation',
    );
    final root = XmlDocument.parse(encryptionXml).rootElement;
    if (root.name.local != 'encryption' ||
        root.name.namespaceUri != _container) {
      invalid();
    }
    final types = <String, List<String?>>{};
    for (final manifest in package.rootElement.findElements(
      'manifest',
      namespace: _opf,
    )) {
      for (final item in manifest.findElements('item', namespace: _opf)) {
        final name = resolveEpubPath(packagePath, item.getAttribute('href'));
        if (name != null) {
          (types[name] ??= []).add(item.getAttribute('media-type'));
        }
      }
    }
    final paths = <String>{};
    for (final entry in root.childElements) {
      if (entry.name.local != 'EncryptedData' ||
          entry.name.namespaceUri != _encryption) {
        invalid();
      }
      final children = entry.childElements.toList();
      if (children.length != 2) invalid();
      final methods = entry
          .findElements('EncryptionMethod', namespace: _encryption)
          .toList();
      final cipherData = entry
          .findElements('CipherData', namespace: _encryption)
          .toList();
      if (methods.length != 1 ||
          cipherData.length != 1 ||
          methods.single.getAttribute('Algorithm') != algorithm ||
          methods.single.childElements.isNotEmpty) {
        invalid();
      }
      final references = cipherData.single.childElements.toList();
      if (references.length != 1 ||
          references.single.name.local != 'CipherReference' ||
          references.single.name.namespaceUri != _encryption ||
          references.single.childElements.isNotEmpty) {
        invalid();
      }
      final reference = references.single.getAttribute('URI');
      final uri = reference == null ? null : Uri.tryParse(reference);
      final name = resolveEpubPath('book.opf', reference);
      if (uri == null ||
          uri.hasQuery ||
          uri.hasFragment ||
          uri.path.startsWith('/') ||
          name == null ||
          !paths.add(name) ||
          types[name] == null ||
          !types[name]!.every(isSupportedFont)) {
        invalid();
      }
    }
    if (paths.isEmpty) return EpubFontObfuscation._({}, const []);
    final id = package.rootElement.getAttribute('unique-identifier');
    if (id == null || id.isEmpty) invalid();
    final identifiers = [
      for (final metadata in package.rootElement.findElements(
        'metadata',
        namespace: _opf,
      ))
        ...metadata
            .findElements('identifier', namespace: _dc)
            .where((element) => element.getAttribute('id') == id),
    ];
    if (identifiers.length != 1) invalid();
    // 规范仅移除 XML 空白；不能把 NBSP 等其他 Unicode 字符从密钥来源中删除。
    final identifier = identifiers.single.innerText.replaceAll(
      RegExp(r'[ \t\r\n]'),
      '',
    );
    if (identifier.isEmpty) invalid();
    return EpubFontObfuscation._(
      paths,
      sha1.convert(utf8.encode(identifier)).bytes,
    );
  }

  bool contains(String packagePath) => _paths.contains(packagePath);

  Uint8List decode(String packagePath, Uint8List bytes) {
    if (!contains(packagePath)) return bytes;
    final restored = Uint8List.fromList(bytes);
    for (var i = 0; i < restored.length && i < 1040; i++) {
      restored[i] ^= _key[i % _key.length];
    }
    return restored;
  }
}
