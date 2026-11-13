import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:charset/charset.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/local_document_bundle.dart';
import 'package:fbooks/data/reader/markup_document.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/document_folder_fixture.dart';

void main() {
  late Directory directory;
  late Directory root;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('fbooks-document-test-');
    root = Directory('${directory.path}/book');
    await writeDocumentFolderFixture(root);
  });
  tearDown(() => directory.delete(recursive: true));

  Future<String> bundle(String entry) => createLocalDocumentBundle(
    rootPath: root.path,
    entryPath: '${root.path}/$entry',
    temporaryPath: '${directory.path}/staging',
  );

  test(
    'plain Markdown beginning with PK is distinct from a ZIP header',
    () async {
      final file = await File('${directory.path}/plain.md')
          .writeAsString('PK manuscript\n\nA normal paragraph.');
      final book = await openLocalDocumentBundle(file.path, isMarkdown: true);
      expect((await book.chapter(0)).text, contains('PK manuscript'));
    },
  );

  test('folder snapshot retains referenced documents, CSS, fonts and images after source removal', () async {
    final output = await bundle('docs/index.md');
    final archive = ZipDecoder().decodeBytes(await File(output).readAsBytes());
    expect(
      archive.files.map((entry) => entry.name),
      containsAll([
        'content/docs/index.md',
        'content/next.html',
        'content/styles/theme',
        'content/styles/nested.css',
        'content/fonts/body.ttf',
        'content/images/封面.png',
      ]),
    );
    expect(archive.files.any((entry) => entry.name.contains('unused')), false);
    archive.clear();
    await root.delete(recursive: true);
    final book = await openLocalDocumentBundle(output, isMarkdown: true);
    final document = book.document('book');
    expect(document.chapters, hasLength(2));
    expect(document.tableOfContents.map((entry) => entry.anchor), ['读物', '目标']);
    final first = await book.chapter(0);
    final search = await book.chapter(0, textOnly: true);
    expect(first.text, search.text);
    expect(first.embeddedFonts, hasLength(1));
    expect(search.embeddedFonts, isEmpty);
    final images = first.blocks
        .where((block) => block.kind == FlowBlockKind.image)
        .toList();
    expect(images.first.imageBytes, isNotEmpty);
    expect(images.last.imageBytes, isNull);
    expect(
      first.blocks
          .expand((block) => block.inlines)
          .firstWhere((run) => run.text.startsWith('Paragraph'))
          .emphasized,
      true,
    );
    final target = first.blocks
        .expand((block) => block.inlines)
        .firstWhere((run) => run.text == 'Next')
        .linkTarget!;
    expect(target.chapterIndex, 1);
    expect(target.anchor, '目标');
    final content = await book.linkContent(target);
    expect(
      FlowTextIndex(await book.chapter(1))
          .validate(content!.locator.textRange!),
      TextRangeStatus.resolved,
    );
    final second = await book.chapter(1);
    final note = second.blocks
        .expand((block) => block.inlines)
        .firstWhere((run) => run.text == 'Note')
        .linkTarget!;
    expect(
      (await book.linkContent(note))!.footnote!.text,
      contains('Note text.'),
    );
  });

  test('root-relative URLs stay within the selected directory and outside symlinks are excluded', () async {
    final outside = await File('${directory.path}/outside.png')
        .writeAsString('Outside data');
    await Link('${root.path}/images/escape.png').create(outside.path);
    await File('${root.path}/docs/index.md').writeAsString('''# Scope

![Outside](../../outside.png)
![Link](/images/escape.png)
![Local](/images/封面.png)
[Missing](missing.md)
''');
    final output = await bundle('docs/index.md');
    final archive = ZipDecoder().decodeBytes(await File(output).readAsBytes());
    expect(
      archive.files.any(
        (file) => file.name.contains('outside') || file.name.contains('escape'),
      ),
      false,
    );
    archive.clear();
    final book = await openLocalDocumentBundle(output, isMarkdown: true);
    expect(book.document('scope').chapters, hasLength(1));
    final pictures = (await book.chapter(0)).blocks
        .where((block) => block.kind == FlowBlockKind.image)
        .toList();
    expect(pictures.map((block) => block.imageBytes != null), [
      false,
      false,
      true,
    ]);
    for (final reference in [
      '../../outside.png',
      '%2e%2e/%2e%2e/outside.png',
      'file:///outside.png',
      '//example.org/a.png',
      '%FF.png',
      r'..\outside.png',
    ]) {
      expect(
        resolveDocumentPath('docs/index.md', reference),
        isNull,
        reason: reference,
      );
    }
    expect(
      resolveDocumentPath('docs/index.md', '/images/封面.png?v=2'),
      'images/封面.png',
    );
    await expectLater(
      createLocalDocumentBundle(
        rootPath: root.path,
        entryPath: outside.path,
        temporaryPath: '${directory.path}/invalid',
      ),
      throwsFormatException,
    );
  });

  test('standalone HTML and Markdown decode inline raster data without loading it for search', () async {
    const picture =
        'data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7';
    for (final markdown in [false, true]) {
      final source = markdown
          ? '# Inline\n\n![Image]($picture)'
          : '<title>Inline</title><h1>Body</h1><img src="$picture">';
      final file = await File('${directory.path}/inline').writeAsString(source);
      final book = await openLocalDocumentBundle(
        file.path,
        isMarkdown: markdown,
      );
      expect(
        (await book.chapter(0)).blocks
            .any((block) => block.imageBytes?.isNotEmpty == true),
        true,
      );
      final search = await book.chapter(0, textOnly: true);
      expect(search.embeddedFonts, isEmpty);
      expect(search.blocks, isEmpty);
      expect(search.text, (await book.chapter(0)).text);
    }
  });

  test('declared HTML encodings are honored and Markdown code cannot change its encoding', () {
    final legacy = Uint8List.fromList(
      windows1251.encode('<meta charset="windows-1251"><p>Привет</p>'),
    );
    expect(decodeMarkupText(legacy), contains('Привет'));
    const markdown = '# 中文\n\n`charset=windows-1251`';
    expect(
      decodeMarkupText(
        Uint8List.fromList(utf8.encode(markdown)),
        declarations: false,
      ),
      markdown,
    );
    expect(
      () => decodeMarkupText(Uint8List.fromList([0xff, 0x20])),
      throwsFormatException,
    );
  });

  test('bundle validation rejects bad versions, manifest types, escapes and mismatched formats', () async {
    Future<void> rejects(
      Object manifest, {
      String name = 'content/index.md',
      bool isMarkdown = true,
    }) async {
      final manifestBytes = utf8.encode(jsonEncode(manifest));
      final bytes = utf8.encode('# Body');
      final archive = Archive()
        ..addFile(
          ArchiveFile(
            'fbooks-document.json',
            manifestBytes.length,
            manifestBytes,
          ),
        )
        ..addFile(ArchiveFile(name, bytes.length, bytes));
      final file = await File('${directory.path}/bad.fbooksdoc')
          .writeAsBytes(ZipEncoder().encode(archive));
      await expectLater(
        openLocalDocumentBundle(file.path, isMarkdown: isMarkdown),
        throwsFormatException,
      );
    }

    final valid = {
      'version': 1,
      'format': 'markdown',
      'entry': 'index.md',
      'documents': ['index.md'],
      'styles': [],
    };
    await rejects({...valid, 'version': 9});
    await rejects([valid]);
    await rejects({
      ...valid,
      'documents': [4],
    });
    await rejects(valid, name: 'content/../outside.md');
    await rejects(valid, isMarkdown: false);
    await rejects({
      ...valid,
      'styles': ['missing.css'],
    });
  });
}
