import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'epub_conversion_fixture.dart';

Uint8List epubNavPropertiesFixture({
  String properties = 'nav scripted',
  Uint8List? base,
}) {
  final archive = ZipDecoder().decodeBytes(
    base ??
        epubConversionFixture(
          first: '<html><body><p id="first">Before</p><hr/><p>After</p></body></html>',
        ),
  );
  final opf = utf8
      .decode(archive.findFile('OPS/book.opf')!.content)
      .replaceFirst('version="2.0"', 'version="3.0"')
      .replaceFirst(
        '</manifest>',
        '<item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="$properties"/></manifest>',
      );
  archive.addFile(ArchiveFile.string('OPS/book.opf', opf));
  archive.addFile(
    ArchiveFile.string(
      'OPS/nav.xhtml',
      '<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops">'
          '<head><title>Contents</title></head><body><nav epub:type="toc"><ol>'
          '<li><a href="text/a.xhtml#first">First</a></li>'
          '<li><a href="text/b.xhtml#target">Second</a></li>'
          '</ol></nav></body></html>',
    ),
  );
  return Uint8List.fromList(ZipEncoder().encode(archive));
}
