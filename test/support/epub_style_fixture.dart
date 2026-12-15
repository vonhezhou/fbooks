import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

Uint8List epubStyleFixture(Uint8List font, {Uint8List? boldItalic}) {
  ArchiveFile text(String name, String content) =>
      ArchiveFile(name, utf8.encode(content).length, utf8.encode(content));
  final pixel = base64Decode(
    'R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==',
  );
  final unsupported = Uint8List.fromList(font)
    ..[font.length - 1] = font.last ^ 1;
  final archive = Archive()
    ..addFile(text('mimetype', 'application/epub+zip'))
    ..addFile(
      text(
        'META-INF/container.xml',
        '<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OPS/book.opf"/></rootfiles></container>',
      ),
    )
    ..addFile(
      text(
        'OPS/book.opf',
        '''<package xmlns="http://www.idpf.org/2007/opf" version="2.0"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>Packaged styles</dc:title></metadata><manifest>
      <item id="body" href="body.xhtml" media-type="application/xhtml+xml"/>
      <item id="second" href="second.xhtml" media-type="application/xhtml+xml"/>
      <item id="main" href="styles/main.css" media-type="text/css"/>
      <item id="base" href="styles/nested/base.css" media-type="text/css"/>
      <item id="font" href="fonts/book.ttf" media-type="font/ttf"/>
      <item id="unsupported" href="fonts/unsupported.ttf" media-type="font/ttf"/>
      ${boldItalic == null ? '' : '<item id="variant" href="fonts/bold-italic.ttf" media-type="font/ttf"/>'}
      <item id="image" href="images/pic.gif" media-type="image/gif"/>
      <item id="toc" href="toc.ncx" media-type="application/x-dtbncx+xml"/>
      </manifest><spine toc="toc"><itemref idref="body"/><itemref idref="second"/></spine></package>''',
      ),
    )
    ..addFile(
      text(
        'OPS/toc.ncx',
        '<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/"><head/><docTitle><text>Styles</text></docTitle><navMap><navPoint id="body" playOrder="1"><navLabel><text>Body</text></navLabel><content src="body.xhtml"/></navPoint><navPoint id="second" playOrder="2"><navLabel><text>Second</text></navLabel><content src="second.xhtml"/></navPoint></navMap></ncx>',
      ),
    )
    ..addFile(
      text('OPS/styles/main.css', '''@import "nested/base.css";
      @import "missing.css";
      @font-face {font-family:"\\50 ackaged Body";font-family:Bad,serif;src:url("../fonts/unsupported.ttf") format("woff2"),url("../fonts/unsupported.ttf") tech(incremental),url("../fonts/book.ttf") format("TRUETYPE");src:url("../fonts/invalid.ttf")!\\69 mportant;src:unknown(url("../fonts/hidden.ttf"))}
      ${boldItalic == null ? '' : '@font-face {font-family:"Packaged Body";font-weight:bold;font-style:italic;src:url("../fonts/bold-italic.ttf")}'}
      p {font-family:"Packaged Body",serif;font-style:italic}
      .missing{background-image:url("../images/missing.gif")}
      .remote{background-image:url("https://example.com/blocked.png")}
      '''),
    )
    ..addFile(
      text('OPS/styles/nested/base.css', '''@import "../main.css";
      p{margin-bottom:14px;background-image:url("../../images/pic.gif")}'''),
    )
    ..addFile(
      text(
        'OPS/body.xhtml',
        '''<html><head><link rel="stylesheet" href="styles/main.css"/><style>p{font-weight:bold}</style></head><body><h1>Packaged styles</h1>
      <style>p{letter-spacing:0.2px}</style>
      <p id="anchor">Styled source 中文正文。 Stable selection.</p>
      ${List.generate(80, (index) => '<p>Paragraph $index. Packaged fonts and nested CSS keep stable reading positions. 中文阅读资源回归。 Stable selection.</p>').join()}
      </body></html>''',
      ),
    )
    ..addFile(
      text(
        'OPS/second.xhtml',
        '<html><head><link rel="stylesheet" href="styles/main.css"/></head><body><h1>Second</h1><p>Second chapter with the same packaged font.</p></body></html>',
      ),
    )
    ..addFile(ArchiveFile('OPS/fonts/book.ttf', font.length, font))
    ..addFile(ArchiveFile('OPS/fonts/unsupported.ttf', unsupported.length, unsupported))
    ..addFile(ArchiveFile('OPS/images/pic.gif', pixel.length, pixel));
  if (boldItalic != null) {
    archive.addFile(
      ArchiveFile('OPS/fonts/bold-italic.ttf', boldItalic.length, boldItalic),
    );
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}
