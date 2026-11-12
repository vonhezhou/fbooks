import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';

Future<void> writeEpubLinkFixture(File file) async {
  ArchiveFile textFile(String name, String value) {
    final bytes = utf8.encode(value);
    return ArchiveFile(name, bytes.length, bytes);
  }

  final paragraphs = List.generate(
    100,
    (i) =>
        '<p>Paragraph $i. Enough text to verify exact internal link navigation through a long chapter.</p>',
  ).join();
  final archive = Archive()
    ..addFile(textFile('mimetype', 'application/epub+zip'))
    ..addFile(
      textFile(
        'META-INF/container.xml',
        '<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OPS/book.opf"/></rootfiles></container>',
      ),
    )
    ..addFile(
      textFile(
        'OPS/book.opf',
        '<package xmlns="http://www.idpf.org/2007/opf" version="2.0"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>Link fixture</dc:title></metadata><manifest><item id="first" href="first.xhtml" media-type="application/xhtml+xml"/><item id="notes" href="notes.xhtml" media-type="application/xhtml+xml"/><item id="toc" href="toc.ncx" media-type="application/x-dtbncx+xml"/></manifest><spine toc="toc"><itemref idref="first"/><itemref idref="notes"/></spine></package>',
      ),
    )
    ..addFile(
      textFile(
        'OPS/toc.ncx',
        '<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/"><head/><docTitle><text>Links</text></docTitle><navMap><navPoint id="first" playOrder="1"><navLabel><text>First</text></navLabel><content src="first.xhtml"/></navPoint><navPoint id="notes" playOrder="2"><navLabel><text>Notes</text></navLabel><content src="notes.xhtml"/></navPoint></navMap></ncx>',
      ),
    )
    ..addFile(
      textFile(
        'OPS/first.xhtml',
        '<html xmlns:epub="http://www.idpf.org/2007/ops"><body><h1 id="heading">First</h1><p id="ref">Reference <a epub:type="noteref" href="notes.xhtml#fn1">Read note</a> <a href="#same">Same chapter</a> <a href="notes.xhtml#end">Other chapter</a> <a href="#missing">Missing</a> <a href="#duplicate">Duplicate</a> <a href="#%E7%BB%93">Encoded anchor</a> <a href="absent.xhtml#id">Absent chapter</a> <a href="https://example.com">External</a></p>$paragraphs<p id="same">Same chapter target.</p><p id="结">Unicode target.</p><a name="legacy">Legacy target.</a><p id="duplicate">One.</p><p id="duplicate">Two.</p></body></html>',
      ),
    )
    ..addFile(
      textFile(
        'OPS/notes.xhtml',
        '<html xmlns:epub="http://www.idpf.org/2007/ops"><body><h1>Notes</h1><p>Notes introduction.</p><aside id="fn1" epub:type="footnote">First footnote text. <a href="first.xhtml#ref">Back to reference</a> <a epub:type="noteref" href="#fn2">Nested note</a></aside><aside id="fn2" role="doc-footnote">Second footnote text. <a href="first.xhtml#same">Go to passage</a></aside><p id="end">Other chapter target.</p></body></html>',
      ),
    );
  await file.writeAsBytes(ZipEncoder().encode(archive));
}
