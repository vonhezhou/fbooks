import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'epub_conversion_fixture.dart';
import 'minimal_font_fixture.dart';

// SHA-1("abc") 的已知向量，不调用被测密钥生成逻辑。
const idpfAbcKey = [
  0xa9,
  0x99,
  0x3e,
  0x36,
  0x47,
  0x06,
  0x81,
  0x6a,
  0xba,
  0x3e,
  0x25,
  0x71,
  0x78,
  0x50,
  0xc2,
  0x6c,
  0x9c,
  0xd0,
  0xd8,
  0x9d,
];

Uint8List obfuscatedFontFixture({
  Uint8List? font,
  String identifier = ' a\tb\rc\n ',
  List<int> key = idpfAbcKey,
  String algorithm = 'http://www.idpf.org/2008/embedding',
  String? reference,
  String fontName = 'font.ttf',
  String mime = 'font/ttf',
  String? encryptionXml,
  bool includeFont = true,
}) {
  final archive = ZipDecoder().decodeBytes(
    epubConversionFixture(
      first:
          '<html><head><link rel="stylesheet" href="../styles/main.css"/></head>'
          '<body><p id="first">First 中文 bold</p></body></html>',
    ),
  );
  final href = Uri(path: 'fonts/$fontName').toString();
  final opf = utf8
      .decode(archive.findFile('OPS/book.opf')!.content)
      .replaceFirst(
        '<dc:identifier id="id">conversion</dc:identifier>',
        '<dc:identifier id="other">not-the-key</dc:identifier>'
            '<dc:identifier id="id">$identifier</dc:identifier>',
      )
      .replaceFirst(
        '</manifest>',
        '<item id="font" href="$href" media-type="$mime"/></manifest>',
      );
  archive.addFile(ArchiveFile.string('OPS/book.opf', opf));
  archive.addFile(
    ArchiveFile.string(
      'OPS/styles/main.css',
      '@font-face{font-family:Book;src:url("../$href")}p{font-family:Book}',
    ),
  );
  final plain = font ?? (Uint8List(1500)..setAll(0, containerFont()));
  final encoded = Uint8List.fromList(plain);
  for (var i = 0; i < encoded.length && i < 1040; i++) {
    encoded[i] ^= key[i % key.length];
  }
  if (includeFont) {
    archive.addFile(
      ArchiveFile('OPS/fonts/$fontName', encoded.length, encoded),
    );
  }
  archive.addFile(
    ArchiveFile.string(
      'META-INF/encryption.xml',
      encryptionXml ??
          '<encryption xmlns="urn:oasis:names:tc:opendocument:xmlns:container" '
              'xmlns:e="http://www.w3.org/2001/04/xmlenc#"><e:EncryptedData>'
              '<e:EncryptionMethod Algorithm="$algorithm"/><e:CipherData>'
              '<e:CipherReference URI="${reference ?? 'OPS/$href'}"/>'
              '</e:CipherData></e:EncryptedData></encryption>',
    ),
  );
  return Uint8List.fromList(ZipEncoder().encode(archive));
}
