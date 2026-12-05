import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:fbooks/data/reader/epub_flow_converter.dart';
import 'package:fbooks/data/reader/flow_html_content.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;

import '../../support/epub_conversion_fixture.dart';

Iterable<FlowBlock> _blocks(Iterable<FlowBlock> blocks) sync* {
  for (final block in blocks) {
    yield block;
    yield* _blocks(block.children);
  }
}

void main() {
  final raster = image.Image(width: 12, height: 16)
    ..clear(image.ColorRgb8(40, 80, 120));
  final jpeg = image.encodeJpg(raster);
  final bmp = image.encodeBmp(raster);

  Uint8List fixture() {
    final archive = ZipDecoder().decodeBytes(
      epubConversionFixture(
        first:
            '<html><body><p>Before</p>'
            '<svg xmlns="http://www.w3.org/2000/svg" '
            'xmlns:xlink="http://www.w3.org/1999/xlink" '
            'width="100%" height="100%" viewBox="0 0 12 16">'
            '<image width="12" height="16" xlink:href="../images/cover.jpg"/>'
            '</svg><img src="../images/picture.bmp"/><p>After</p></body></html>',
      ),
    );
    final opf = utf8.decode(archive.findFile('OPS/book.opf')!.content);
    archive.addFile(
      ArchiveFile.string(
        'OPS/book.opf',
        opf.replaceFirst(
          '</manifest>',
          '<item id="cover" href="images/cover.jpg" media-type="image/jpeg"/>'
              '<item id="bmp" href="images/picture.bmp" media-type="image/x-ms-bmp"/>'
              '</manifest>',
        ),
      ),
    );
    archive.addFile(ArchiveFile('OPS/images/cover.jpg', jpeg.length, jpeg));
    archive.addFile(ArchiveFile('OPS/images/picture.bmp', bmp.length, bmp));
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  void verify(FlowChapter chapter) {
    final pictures = _blocks(chapter.blocks)
        .where((block) => block.kind == FlowBlockKind.image)
        .toList();
    expect(pictures, hasLength(2));
    expect(pictures[0].imageMediaType, 'image/svg+xml');
    expect(pictures[0].imageBytes, isNotNull);
    expect(
      utf8.decode(pictures[0].imageBytes!),
      contains('data:image/jpeg;base64,${base64Encode(jpeg)}'),
    );
    expect(pictures[1].imageBytes, bmp);
    expect(image.decodeImage(pictures[1].imageBytes!)!.width, 12);
    expect(chapter.text, contains('Before'));
    expect(chapter.text, contains('After'));
  }

  test(
    'EPUB conversion retains JPEG SVG covers and x-ms-bmp illustrations',
    () async {
      final conversion = await EpubFlowConverter().convert(fixture());
      verify(await conversion.book.chapter(0));
    },
  );

  test(
    'file-backed EPUB conversion retains the same local image resources',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'fbooks-public-images-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final file = await File('${directory.path}/book.epub')
          .writeAsBytes(fixture());
      await EpubFlowConverter().useFile(file, (conversion) async {
        verify(await conversion.book.chapter(0));
      });
    },
  );

  test(
    'legacy EPUB reading accepts the BMP MIME alias after inlining',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'fbooks-legacy-images-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final file = await File('${directory.path}/book.epub')
          .writeAsBytes(fixture());
      final session = await LocalFlowReadingSessionFactory().open(
        Publication(
          id: 'public-images',
          title: 'Public images',
          source: const LibrarySource(
            id: 'local',
            kind: LibrarySourceKind.local,
            name: 'Local',
          ),
          format: PublicationFormat.epub,
          assets: [
            PublicationAsset(
              id: 'asset',
              publicationId: 'public-images',
              kind: PublicationAssetKind.localFile,
              location: file.uri,
            ),
          ],
        ),
      );
      addTearDown(session.close);
      final chapter = await session.loadChapter(0);
      final content = parseFlowHtml(chapter.transitionalHtml!);
      final pictures = _blocks(content.blocks)
          .where((block) => block.kind == FlowBlockKind.image)
          .toList();
      expect(pictures, hasLength(2));
      expect(pictures[0].imageBytes, isNotEmpty);
      expect(pictures[1].imageBytes, bmp);
    },
  );
}
