import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

Uint8List epubLayoutFixture({
  String? globalLayout,
  String spineProperties = '',
  String? refinedLayout,
  bool legacyFixedLayout = false,
  String body = '<h1>Layout reader</h1><p>Stable text. Source coordinates stay readable.</p>',
  String head = '',
  Map<String, String> styles = const {},
  String bodyStyle = '',
  Map<String, Uint8List> images = const {},
  Map<String, Uint8List> fonts = const {},
}) {
  final archive = Archive();
  void text(String name, String value) {
    final bytes = utf8.encode(value);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  final styleItems = [
    for (final (index, name) in fonts.keys.indexed)
      '<item id="font-$index" href="$name" media-type="font/ttf"/>',
    for (final (index, name) in images.keys.indexed)
      '<item id="image-$index" href="$name" media-type="image/${name.endsWith('.png') ? 'png' : 'jpeg'}"/>',
    for (final (index, name) in styles.keys.indexed)
      '<item id="style-$index" href="$name" media-type="text/css"/>',
  ].join();
  text('mimetype', 'application/epub+zip');
  text(
    'META-INF/container.xml',
    '<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OPS/book.opf"/></rootfiles></container>',
  );
  text(
    'OPS/book.opf',
    '''<package xmlns="http://www.idpf.org/2007/opf" version="2.0"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>Layout Acceptance</dc:title>
${globalLayout == null ? '' : '<meta property="rendition:layout">$globalLayout</meta>'}
${refinedLayout == null ? '' : '<meta property="rendition:layout" refines="#spine-body">$refinedLayout</meta>'}
${legacyFixedLayout ? '<meta name="fixed-layout" content="true"/>' : ''}</metadata><manifest>
<item id="body" href="body.xhtml" media-type="application/xhtml+xml"/>
<item id="toc" href="toc.ncx" media-type="application/x-dtbncx+xml"/>
$styleItems
</manifest><spine toc="toc"><itemref id="spine-body" idref="body" properties="$spineProperties"/></spine></package>''',
  );
  text(
    'OPS/toc.ncx',
    '<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/"><head/><docTitle><text>Layout</text></docTitle><navMap><navPoint id="body" playOrder="1"><navLabel><text>Layout</text></navLabel><content src="body.xhtml"/></navPoint></navMap></ncx>',
  );
  for (final entry in [...images.entries, ...fonts.entries]) {
    archive.addFile(
      ArchiveFile('OPS/${entry.key}', entry.value.length, entry.value),
    );
  }
  final style = bodyStyle.isEmpty ? '' : ' style="$bodyStyle"';
  text(
    'OPS/body.xhtml',
    '<html><head>$head</head><body$style>$body</body></html>',
  );
  for (final entry in styles.entries) {
    text('OPS/${entry.key}', entry.value);
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}
