import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

const mathMlFixture = '''<math xmlns="http://www.w3.org/1998/Math/MathML" display="block" alttext="Quadratic formula">
<mrow><mi>x</mi><mo>=</mo><mfrac><mrow><mo>−</mo><mi>b</mi><mo>±</mo><msqrt><mrow><msup><mi>b</mi><mn>2</mn></msup><mo>−</mo><mn>4</mn><mi>a</mi><mi>c</mi></mrow></msqrt></mrow><mrow><mn>2</mn><mi>a</mi></mrow></mfrac></mrow></math>''';

String mathMlArticle({int paragraphs = 4}) =>
    '''<h1 id="heading">Math <math><msup><mi>x</mi><mn>2</mn></msup></math> reader</h1>
<p>Before <math><mfrac><mn>1</mn><mn>2</mn></mfrac></math> after. Stable selection.</p>$mathMlFixture
<table><tr><td>Matrix</td><td><math><mfenced open="[" close="]"><mtable><mtr><mtd><mi>a</mi></mtd><mtd><mi>b</mi></mtd></mtr><mtr><mtd><mi>c</mi></mtd><mtd><mi>d</mi></mtd></mtr></mtable></mfenced></math></td></tr></table>
<math display="block" alttext="Original unsupported equation"><maction><mi>unavailable</mi></maction></math>
<p id="after">After formula. Stable source position.</p>
${List.generate(paragraphs, (index) => '<p>Stable passage $index. Math rendering retains text positions. 中文正文保持稳定定位与阅读进度。</p>').join()}
<p><a href="#after">Return to text</a></p>''';

Uint8List epubMathMlFixture({int paragraphs = 4, String? body}) {
  final archive = Archive();
  void text(String path, String value) {
    final bytes = utf8.encode(value);
    archive.addFile(ArchiveFile(path, bytes.length, bytes));
  }

  text('mimetype', 'application/epub+zip');
  text(
    'META-INF/container.xml',
    '<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="book.opf"/></rootfiles></container>',
  );
  text(
    'book.opf',
    '''<package xmlns="http://www.idpf.org/2007/opf" version="2.0"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>MathML EPUB Acceptance</dc:title></metadata><manifest><item id="body" href="body.xhtml" media-type="application/xhtml+xml"/><item id="toc" href="toc.ncx" media-type="application/x-dtbncx+xml"/></manifest><spine toc="toc"><itemref idref="body"/></spine></package>''',
  );
  text(
    'toc.ncx',
    '<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/"><head/><docTitle><text>Math</text></docTitle><navMap><navPoint id="body" playOrder="1"><navLabel><text>Math</text></navLabel><content src="body.xhtml"/></navPoint></navMap></ncx>',
  );
  text(
    'body.xhtml',
    '<html><body>${body ?? mathMlArticle(paragraphs: paragraphs)}</body></html>',
  );
  return Uint8List.fromList(ZipEncoder().encode(archive));
}
