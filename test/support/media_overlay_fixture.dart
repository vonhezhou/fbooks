import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'layout_fixture.dart';

Uint8List mediaOverlayFixture({
  String body = '<h1 id="heading">Narration</h1><p id="one">First <strong>narrated</strong> passage 😀.</p><p id="two">Second narrated passage.</p>',
  String smil = '<smil xmlns="http://www.w3.org/ns/SMIL"><body><seq><par><text src="../body.xhtml#one"/><audio src="../audio/book.m4a" clipBegin="0s" clipEnd="4s"/></par><par><text src="../body.xhtml#two"/><audio src="../audio/book.m4a" clipBegin="4s" clipEnd="8s"/></par></seq></body></smil>',
  List<int> audio = const [1, 2, 3, 4],
  String audioName = 'book.m4a',
}) {
  final archive = ZipDecoder().decodeBytes(epubLayoutFixture(body: body));
  void text(String name, String value) {
    final old = archive.findFile(name);
    if (old != null) archive.removeFile(old);
    final bytes = utf8.encode(value);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  final package = utf8
      .decode(archive.findFile('OPS/book.opf')!.content)
      .replaceFirst('version="2.0"', 'version="3.0"')
      .replaceFirst(
        'id="body" href="body.xhtml"',
        'id="body" href="body.xhtml" media-overlay="mo"',
      )
      .replaceFirst(
        '</manifest>',
        '<item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/><item id="mo" href="overlays/book.smil" media-type="application/smil+xml"/><item id="audio" href="audio/${Uri.encodeComponent(audioName)}" media-type="audio/mp4"/></manifest>',
      );
  text('OPS/book.opf', package);
  text(
    'OPS/nav.xhtml',
    '<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops"><head><title>Contents</title></head><body><nav epub:type="toc"><ol><li><a href="body.xhtml">Narration</a></li></ol></nav></body></html>',
  );
  text('OPS/overlays/book.smil', smil);
  archive.addFile(ArchiveFile('OPS/audio/$audioName', audio.length, audio));
  return Uint8List.fromList(ZipEncoder().encode(archive));
}
