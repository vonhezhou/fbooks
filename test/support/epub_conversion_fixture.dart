import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

Uint8List epubConversionFixture({
  String? first,
  String extraManifest = '',
  Map<String, String> extraFiles = const {},
  String spine = '<itemref idref="a"/><itemref idref="b"/>',
  String extraName = 'unused.txt',
}) {
  final files = <String, String>{
    'mimetype': 'application/epub+zip',
    'META-INF/container.xml': '<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OPS/book.opf"/></rootfiles></container>',
    'OPS/book.opf':
        '''<package xmlns="http://www.idpf.org/2007/opf" version="2.0" unique-identifier="id"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:identifier id="id">conversion</dc:identifier><dc:title>Conversion</dc:title><dc:language>en</dc:language></metadata><manifest>
      <item id="a" href="text/a.xhtml" media-type="application/xhtml+xml"/>
      <item id="b" href="text/b.xhtml" media-type="application/xhtml+xml"/>
      <item id="css" href="styles/main.css" media-type="text/css"/>
      <item id="image" href="images/pixel.gif" media-type="image/gif"/>
      <item id="toc" href="toc.ncx" media-type="application/x-dtbncx+xml"/>
      $extraManifest</manifest><spine toc="toc" page-progression-direction="rtl">$spine</spine></package>''',
    'OPS/toc.ncx': '<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/"><head/><docTitle><text>Conversion</text></docTitle><navMap><navPoint id="b" playOrder="1"><navLabel><text>Second</text></navLabel><content src="text/b.xhtml#target"/></navPoint><navPoint id="a" playOrder="2"><navLabel><text>First</text></navLabel><content src="text/a.xhtml#first"/></navPoint></navMap></ncx>',
    'OPS/text/a.xhtml':
        first ??
        '''<html><head><link rel="stylesheet" href="../styles/main.css"/></head><body>
      <p id="first" onclick="danger()">First 中文 <strong>bold</strong></p>
      <div class="beyond"><p>Beyond boundary</p></div>
      <ol start="3"><li>List item</li></ol>
      <p><a href="b.xhtml#target">Next</a></p>
      <img src="../images/pixel.gif" alt="Local pixel"/>
      <script>POISON_SCRIPT</script><iframe>POISON_FRAME</iframe>
      </body></html>''',
    'OPS/text/b.xhtml': '<html><body><p id="target">Second target</p><p id="duplicate">One</p><p id="duplicate">Two</p></body></html>',
    'OPS/styles/main.css': '.beyond{display:grid;transform:rotate(20deg);background-image:linear-gradient(red,blue)}p{font-style:italic}',
    extraName: 'unused',
    ...extraFiles,
  };
  final archive = Archive();
  for (final entry in files.entries) {
    archive.addFile(ArchiveFile.string(entry.key, entry.value));
  }
  final image = base64Decode(
    'R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==',
  );
  archive.addFile(ArchiveFile('OPS/images/pixel.gif', image.length, image));
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

/// 同一 spine 连续经过四种版式，竖排的独立插图和横排的行内插图分别触发不同规则。
Uint8List mixedLayoutEpubFixture() {
  const titles = ['Plain', 'Vertical', 'Inline', 'Fixed'];
  final navigation = [
    for (final (i, title) in titles.indexed)
      '<navPoint id="n$i" playOrder="${i + 1}"><navLabel><text>$title</text></navLabel>'
          '<content src="text/${"abcd"[i]}.xhtml"/></navPoint>',
  ].join();
  const pixel = '<img src="../images/pixel.gif" width="32" height="32"/>';
  const head =
      '<html><head><meta name="viewport" content="width=device-width, initial-scale=1"/></head>';
  return epubConversionFixture(
    first: '$head<body><p>Plain opening</p></body></html>',
    extraManifest: '''
      <item id="c" href="text/c.xhtml" media-type="application/xhtml+xml"/>
      <item id="d" href="text/d.xhtml" media-type="application/xhtml+xml"/>
    ''',
    spine: '''
      <itemref idref="a"/><itemref idref="b"/><itemref idref="c"/>
      <itemref idref="d" properties="rendition:layout-pre-paginated"/>
    ''',
    extraFiles: {
      'OPS/toc.ncx':
          '<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/"><head/>'
          '<docTitle><text>Layouts</text></docTitle><navMap>'
          '$navigation'
          '</navMap></ncx>',
      'OPS/text/b.xhtml':
          '$head<body style="writing-mode:vertical-rl">'
          '<p>春江花月夜</p><p>$pixel</p><p>海上明月共潮生</p></body></html>',
      'OPS/text/c.xhtml':
          '$head<body><p>Before $pixel after</p>'
          '${List.generate(64, (i) => '<p>River paragraph $i.</p>').join()}</body></html>',
      'OPS/text/d.xhtml': '$head<body><p>Fixed canvas</p></body></html>',
    },
  );
}
