import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as image;

import 'minimal_font_fixture.dart';

Future<void> writeDocumentFolderFixture(
  Directory root, {
  int paragraphs = 3,
  Uint8List? font,
}) async {
  Future<void> text(String name, String value) async {
    final file = File('${root.path}/$name');
    await file.parent.create(recursive: true);
    await file.writeAsString(value);
  }

  await text('docs/index.md', '''# 读物

[Next](../next.html#目标)

![封面](/images/封面.png)
![Missing](../missing.png)

<link rel="stylesheet" href="/styles/theme">

${List.generate(paragraphs, (index) => 'Paragraph $index. Stable Markdown reading. 中文正文保持稳定位置。\n').join('\n')}
''');
  await text(
    'next.html',
    '''<!doctype html><html><head><title>Linked book</title>
<link rel="stylesheet" href="styles/theme"></head><body><h1 id="目标">Linked chapter</h1>
<p id="ref">Body <strong>bold</strong> <a href="#note" role="doc-noteref">Note</a>.</p>
<img src="images/封面.png" alt="Book image">
${List.generate(paragraphs, (index) => '<p>Paragraph $index. Stable HTML reading. 中文正文保持稳定位置。</p>').join()}
<aside id="note"><p>Note text. <a href="#ref">Return</a></p></aside>
<a href="docs/index.md#读物">Back</a><a href="https://example.org">External</a>
<script>unreadableScript()</script></body></html>''',
  );
  await text(
    'styles/theme',
    '@import "nested.css"; body {font-family: "Book Font";} p {font-style: italic;}',
  );
  await text(
    'styles/nested.css',
    '@import "theme"; @font-face {font-family: "Book Font"; src:url("../fonts/body.ttf");}',
  );
  await text('unused.txt', 'Unreferenced content');
  final picture = File('${root.path}/images/封面.png');
  await picture.parent.create(recursive: true);
  await picture.writeAsBytes(
    image.encodePng(
      image.Image(width: 120, height: 60)..clear(image.ColorRgb8(70, 110, 160)),
    ),
  );
  final face = File('${root.path}/fonts/body.ttf');
  await face.parent.create(recursive: true);
  await face.writeAsBytes(font ?? containerFont());
}
