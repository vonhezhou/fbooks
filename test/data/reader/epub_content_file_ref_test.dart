import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:epub_pro/epub_pro.dart';
import 'package:epub_pro/src/ref_entities/epub_text_content_file_ref.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  EpubTextContentFileRef reference(Archive archive) => EpubTextContentFileRef(
    epubBookRef: EpubBookRef(
      epubArchive: archive,
      schema: const EpubSchema(contentDirectoryPath: 'OPS'),
    ),
    fileName: 'body.xhtml',
  );

  for (final compressed in [false, true]) {
    test(
      'chapter bytes retain independent mutable growable copy compressed=$compressed',
      () async {
        final original = Uint8List.fromList([0, 127, 128, 255, 13, 10]);
        final source = Archive()
          ..addFile(ArchiveFile('OPS/body.xhtml', original.length, original));
        addTearDown(source.clear);
        final archive = compressed
            ? ZipDecoder().decodeBytes(ZipEncoder().encode(source))
            : source;
        if (compressed) addTearDown(archive.clear);
        final ref = reference(archive);
        final first = await ref.readContentAsBytes();
        expect(first, original);
        first[0] = 42;
        first.add(7);
        expect(first.removeLast(), 7);
        final second = await ref.readContentAsBytes();
        expect(second, original);
        expect(archive.findFile('OPS/body.xhtml')!.content, original);
        archive.findFile('OPS/body.xhtml')!.content[1] = 3;
        expect(first[1], 127);
        expect(second[1], 127);
      },
    );
  }

  test(
    'UTF8 text and split chapter override retain complete content',
    () async {
      const text = '\ufeff<h1>标题</h1>\r\n<p>正文😀</p>';
      final bytes = utf8.encode(text);
      final archive = Archive()
        ..addFile(ArchiveFile('OPS/body.xhtml', bytes.length, bytes));
      addTearDown(archive.clear);
      final chapter = EpubChapterRef(
        epubTextContentFileRef: reference(archive),
      );
      expect(await chapter.readHtmlContent(), utf8.decode(bytes));
      final split = EpubChapterSplitRef(
        originalChapter: chapter,
        partNumber: 1,
        totalParts: 2,
        title: 'Part',
        contentFileName: 'body.xhtml',
        partContent: '<p>Only this part</p>',
      );
      expect(await split.readHtmlContent(), '<p>Only this part</p>');
    },
  );

  test('empty entry keeps existing missing-content error', () async {
    final archive = Archive()
      ..addFile(ArchiveFile('OPS/body.xhtml', 0, <int>[]));
    addTearDown(archive.clear);
    await expectLater(
      reference(archive).readContentAsText(),
      throwsA(
        predicate<Object>(
          (error) => error.toString() == 'Exception: Incorrect EPUB file: content file "body.xhtml" specified in manifest is not found.',
        ),
      ),
    );
  });

  test('malformed UTF8 remains a decoding failure', () async {
    final archive = Archive()
      ..addFile(ArchiveFile('OPS/body.xhtml', 2, [0xc3, 0x28]));
    addTearDown(archive.clear);
    await expectLater(
      reference(archive).readContentAsText(),
      throwsFormatException,
    );
  });

  test('missing entry keeps existing archive lookup error', () async {
    final archive = Archive();
    addTearDown(archive.clear);
    await expectLater(
      reference(archive).readContentAsBytes(),
      throwsA(
        predicate<Object>(
          (error) => error.toString() == 'Exception: EPUB parsing error: file OPS/body.xhtml not found in archive.',
        ),
      ),
    );
  });
}
