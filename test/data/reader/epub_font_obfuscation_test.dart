import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:fbooks/data/reader/epub_font_obfuscation.dart';
import 'package:fbooks/data/reader/flow_document_codec.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xml/xml.dart';

import '../../support/epub_obfuscated_font_fixture.dart';
import '../../support/minimal_font_fixture.dart';

EpubFontObfuscation readPlan(Uint8List bytes) {
  final archive = ZipDecoder().decodeBytes(bytes);
  return EpubFontObfuscation.parse(
    encryptionXml: utf8.decode(
      archive.findFile('META-INF/encryption.xml')!.content,
    ),
    package: XmlDocument.parse(
      utf8.decode(archive.findFile('OPS/book.opf')!.content),
    ),
    packagePath: 'OPS/book.opf',
  );
}

void main() {
  test('known SHA-1 vector uses selected identifier and only changes the 1040 byte prefix', () {
    final plain = Uint8List.fromList(List.generate(1500, (i) => i % 256));
    final bytes = obfuscatedFontFixture(font: plain);
    final encoded = Uint8List.fromList(
      ZipDecoder().decodeBytes(bytes).findFile('OPS/fonts/font.ttf')!.content,
    );
    final original = Uint8List.fromList(encoded);
    final decoded = readPlan(bytes).decode('OPS/fonts/font.ttf', encoded);
    expect(decoded, plain);
    expect(encoded, original);
    expect(encoded.sublist(1040), plain.sublist(1040));
    expect(encoded[1039], isNot(plain[1039]));
    expect(decoded[1040], plain[1040]);
  });

  test('non XML Unicode whitespace stays in the key and UTF-8 encoding is preserved', () {
    // SHA-1("a\u00a0bc")，与移除 NBSP 后的 abc 密钥不同。
    const key = [
      0x61,
      0xbf,
      0xf2,
      0xd6,
      0x10,
      0x51,
      0x57,
      0x53,
      0xe6,
      0xd6,
      0x18,
      0x7a,
      0xb5,
      0x01,
      0x44,
      0x2f,
      0xe0,
      0xdb,
      0x7f,
      0x95,
    ];
    final plain = containerFont();
    final bytes = obfuscatedFontFixture(
      font: plain,
      identifier: 'a\u00a0bc',
      key: key,
    );
    final encoded = Uint8List.fromList(
      ZipDecoder().decodeBytes(bytes).findFile('OPS/fonts/font.ttf')!.content,
    );
    expect(readPlan(bytes).decode('OPS/fonts/font.ttf', encoded), plain);
  });

  for (final mime in [
    'font/ttf',
    'font/otf',
    'application/font-sfnt',
    'font/truetype',
  ]) {
    test(
      'real ZIP restores $mime before style resolution and encoding',
      () async {
        final plain = Uint8List(1500)..setAll(0, containerFont());
        final bytes = obfuscatedFontFixture(
          font: plain,
          mime: mime,
          fontName: 'Book Font.ttf',
        );
        final before = Uint8List.fromList(bytes);
        final converted = await EpubFlowConverter().convert(bytes);
        final snapshot = await converted.book.snapshot('book');
        final chapter = snapshot.document.chapters.first;
        expect(chapter.embeddedFonts.single.faces.single, plain);
        expect(chapter.text, 'First 中文 bold');
        expect(converted.unavailableResources, isEmpty);
        final codec = FlowDocumentCodec();
        final restored = codec.decode(codec.encode(snapshot.document));
        expect(
          restored.chapters.first.embeddedFonts.single.faces.single,
          plain,
        );
        expect(
          FlowTextIndex(restored.chapters.first).revision,
          FlowTextIndex(chapter).revision,
        );
        expect(bytes, before);
      },
    );
  }

  test(
    'invalid restored font and missing optional font preserve readable text',
    () async {
      for (final bytes in [
        obfuscatedFontFixture(font: Uint8List(1200)),
        obfuscatedFontFixture(includeFont: false),
      ]) {
        final converted = await EpubFlowConverter().convert(bytes);
        final chapter = await converted.book.chapter(0);
        expect(chapter.text, 'First 中文 bold');
        expect(chapter.embeddedFonts, isEmpty);
        expect(converted.unavailableResources, {'fonts/font.ttf'});
      }
    },
  );

  for (final reference in [
    '../font.ttf',
    '/OPS/fonts/font.ttf',
    'https://example.invalid/font.ttf',
    'OPS/fonts/font.ttf#part',
    'OPS/fonts/font.ttf?key=1',
    'OPS/text/a.xhtml',
  ]) {
    test('rejects non-font or unsafe cipher reference $reference', () async {
      await expectLater(
        EpubFlowConverter().convert(
          obfuscatedFontFixture(reference: reference),
        ),
        throwsFormatException,
      );
    });
  }
  for (final algorithm in [
    'http://www.w3.org/2001/04/xmlenc#aes128-cbc',
    'http://ns.adobe.com/pdf/enc#RC',
    'unknown',
  ]) {
    test('unknown or actual encryption remains rejected: $algorithm', () async {
      await expectLater(
        EpubFlowConverter().convert(
          obfuscatedFontFixture(algorithm: algorithm),
        ),
        throwsFormatException,
      );
    });
  }
  test('font extension cannot disguise a non-font media type', () async {
    await expectLater(
      EpubFlowConverter().convert(
        obfuscatedFontFixture(mime: 'application/xhtml+xml'),
      ),
      throwsFormatException,
    );
  });

  test('missing selected identifier and duplicate cipher declarations are rejected', () async {
    final source = obfuscatedFontFixture();
    for (final variant in [
      'identifier',
      'duplicate',
      'transform',
      'namespace',
      'alias',
      'conflicting-type',
    ]) {
      final archive = ZipDecoder().decodeBytes(source);
      var opf = utf8.decode(archive.findFile('OPS/book.opf')!.content);
      var encryption = utf8.decode(
        archive.findFile('META-INF/encryption.xml')!.content,
      );
      if (variant == 'identifier') {
        opf = opf.replaceFirst(
          'unique-identifier="id"',
          'unique-identifier="missing"',
        );
      }
      if (variant == 'conflicting-type') {
        opf = opf.replaceFirst(
          '</manifest>',
          '<item id="not-font" href="fonts/font.ttf" media-type="application/xhtml+xml"/></manifest>',
        );
      }
      if (variant == 'duplicate') {
        encryption = encryption.replaceFirst(
          '</encryption>',
          '${encryption.substring(encryption.indexOf('<e:EncryptedData>'), encryption.indexOf('</encryption>'))}</encryption>',
        );
      }
      if (variant == 'transform') {
        encryption = encryption.replaceFirst(
          'URI="OPS/fonts/font.ttf"/>',
          'URI="OPS/fonts/font.ttf"><e:Transforms/></e:CipherReference>',
        );
      }
      if (variant == 'namespace') {
        encryption = encryption.replaceAll(
          'http://www.w3.org/2001/04/xmlenc#',
          'urn:untrusted',
        );
      }
      archive.addFile(ArchiveFile.string('OPS/book.opf', opf));
      if (variant == 'alias') {
        archive.removeFile(archive.findFile('META-INF/encryption.xml')!);
        archive.addFile(
          ArchiveFile.string('META-INF/./encryption.xml', encryption),
        );
      } else {
        archive.addFile(
          ArchiveFile.string('META-INF/encryption.xml', encryption),
        );
      }
      await expectLater(
        EpubFlowConverter().convert(
          Uint8List.fromList(ZipEncoder().encode(archive)),
        ),
        throwsFormatException,
        reason: variant,
      );
    }
    expect(
      (await (await EpubFlowConverter().convert(source)).book.chapter(0))
          .embeddedFonts,
      isNotEmpty,
    );
  });
}
