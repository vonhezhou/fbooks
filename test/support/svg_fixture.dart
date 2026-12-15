import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:image/image.dart' as image;

const svgFixture =
    '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 480 240">
<title>Vector diagram</title>
<defs>
  <linearGradient id="paint"><stop offset="0" stop-color="#386e91"/><stop offset="1" stop-color="#84bd9b"/></linearGradient>
  <clipPath id="clip"><rect x="12" y="12" width="456" height="216" rx="20"/></clipPath>
  <path id="line" d="M30 175 L120 105 L220 150 L350 55 L450 95"/>
</defs>
<g clip-path="url(#clip)">
  <rect width="480" height="240" fill="url(#paint)"/>
  <circle cx="370" cy="80" r="55" fill="#ebd69e"/>
  <use href="#line" stroke="#fff" stroke-width="5" fill="none"/>
  <text x="32" y="65" fill="#fff" font-size="28">SVG 123</text>
</g></svg>''';

Uint8List epubSvgFixture({
  int paragraphs = 3,
  bool nestedRasterCover = false,
  bool malformedInline = false,
}) {
  final archive = Archive();
  void text(String name, String value) {
    final bytes = utf8.encode(value);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  text('mimetype', 'application/epub+zip');
  text(
    'META-INF/container.xml',
    '<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OPS/book.opf"/></rootfiles></container>',
  );
  text(
    'OPS/book.opf',
    '''<package xmlns="http://www.idpf.org/2007/opf" version="2.0"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>SVG EPUB Acceptance</dc:title></metadata><manifest>
  <item id="body" href="body.xhtml" media-type="application/xhtml+xml"/>
  <item id="diagram" href="images/diagram.svg" media-type="image/svg+xml"/>
  <item id="cover" href="images/cover.svg" media-type="image/svg+xml" ${nestedRasterCover ? 'properties="cover-image"' : ''}/>
  <item id="bad" href="images/bad.svg" media-type="image/svg+xml"/>
  <item id="pixel" href="images/pixel.png" media-type="image/png"/>
  <item id="toc" href="toc.ncx" media-type="application/x-dtbncx+xml"/>
  </manifest><spine toc="toc"><itemref idref="body"/></spine></package>''',
  );
  text(
    'OPS/toc.ncx',
    '<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/"><head/><docTitle><text>SVG</text></docTitle><navMap><navPoint id="body" playOrder="1"><navLabel><text>SVG chapter</text></navLabel><content src="body.xhtml"/></navPoint></navMap></ncx>',
  );
  text('OPS/images/diagram.svg', svgFixture);
  text(
    'OPS/images/cover.svg',
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 80 40"><image href="pixel.png" width="80" height="40"/></svg>',
  );
  text(
    'OPS/images/bad.svg',
    '<svg xmlns="http://www.w3.org/2000/svg"><foreignObject/></svg>',
  );
  final png = image.encodePng(
    image.Image(width: 80, height: 40)..clear(image.ColorRgb8(190, 110, 80)),
  );
  archive.addFile(ArchiveFile('OPS/images/pixel.png', png.length, png));
  text(
    'OPS/body.xhtml',
    '''<html><body><h1>SVG reader</h1><p>Before diagram. Stable selection.</p>
  <svg xmlns="http://www.w3.org/2000/svg" id="graphic" width="4in" viewBox="0 0 480 100"><rect width="480" height="100" fill="#386e91"/><text x="20" y="60" fill="#fff" font-size="26">Vector-only label</text></svg>
  <p id="after">After diagram. Stable source position.</p>
  <p><img src="images/diagram.svg" alt="Packaged vector"/></p>
  <p><img src="images/cover.svg" alt="Packaged raster wrapper"/></p>
  <p><img src="images/bad.svg" alt="Unsupported vector"/></p>
  ${malformedInline ? '<p><img src="data:image/svg+xml;base64,%%%" alt="Malformed inline vector"/></p>' : ''}
  ${List.generate(paragraphs, (index) => '<p>Stable passage $index. SVG rendering retains text positions. 中文正文保持稳定定位与阅读进度。</p>').join()}
  <p><a href="#after">Return to text</a></p></body></html>''',
  );
  return Uint8List.fromList(ZipEncoder().encode(archive));
}
