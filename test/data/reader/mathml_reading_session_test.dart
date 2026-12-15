import 'dart:io';

import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/local_document_bundle.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:fbooks/domain/library/library_source.dart';
import 'package:fbooks/domain/publication/publication.dart';
import 'package:fbooks/domain/publication/publication_asset.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;

import '../../support/mathml_fixture.dart';

import 'package:fbooks/application/reader/flow_formula_codec.dart';

void main() {
  late Directory directory;
  setUp(
    () async => directory = await Directory.systemTemp.createTemp(
      'fbooks-math-session-',
    ),
  );
  tearDown(() => directory.delete(recursive: true));
  test('EPUB formulas retain presentation, reading, search and heading/link coordinates', () async {
    final file = await File('${directory.path}/math.epub').writeAsBytes(
      epubMathMlFixture(
        body:
            '${mathMlArticle()}<math><menclose notation="radical"><mi>x</mi><mn>2</mn></menclose></math><fbooks-formula data-tex="bad">Ordinary source text</fbooks-formula>',
      ),
    );
    final session = await LocalFlowReadingSessionFactory().open(
      Publication(
        id: 'math',
        title: 'Math',
        format: PublicationFormat.epub,
        source: const LibrarySource(
          id: 'local',
          name: 'Local',
          kind: LibrarySourceKind.local,
        ),
        assets: [
          PublicationAsset(
            id: 'file',
            publicationId: 'math',
            kind: PublicationAssetKind.managedFile,
            location: file.uri,
          ),
        ],
      ),
    );
    addTearDown(session.close);
    final search = await (session as FlowSearchReadingSession)
        .loadSearchChapter(0);
    final chapter = await session.loadChapter(0);
    expect(chapter.text, search.text);
    expect(chapter.text, isNot(contains('unavailable')));
    expect(chapter.text, contains('Ordinary source text'));
    final document = html.parse(chapter.transitionalHtml!);
    expect(document.querySelectorAll('math'), isEmpty);
    expect(document.querySelectorAll(flowFormulaTag), hasLength(6));
    expect(document.querySelector('h1')!.text, 'Math  reader');
    final formulas = document
        .querySelectorAll(flowFormulaTag)
        .map((e) => decodeFlowFormula(e.attributes))
        .toList();
    expect(formulas[2].tex, contains(r'\sqrt'));
    expect(formulas[4].tex, isNull);
    expect(formulas.last.tex, r'\sqrt{x2}');
    final index = FlowTextIndex(chapter);
    for (final (anchor, text) in [
      ('after', 'Afterformula'),
      ('heading', 'Mathreader'),
    ]) {
      final content = await (session as FlowLinkReadingSession).loadLinkContent(
        FlowLinkTarget(chapterIndex: 0, anchor: anchor),
      );
      expect(content!.locator.textRange!.start, index.text.indexOf(text));
      expect(
        index.validate(content.locator.textRange!),
        TextRangeStatus.resolved,
      );
    }
  });

  for (final markdown in [false, true]) {
    test(
      'managed ${markdown ? 'Markdown' : 'HTML'} formulas survive source removal',
      () async {
        final folder = await Directory('${directory.path}/source').create();
        final entry = await File(
          '${folder.path}/article.${markdown ? 'md' : 'html'}',
        ).writeAsString(mathMlArticle());
        final output = await createLocalDocumentBundle(
          rootPath: folder.path,
          entryPath: entry.path,
          temporaryPath: '${directory.path}/staging',
        );
        await folder.delete(recursive: true);
        final book = await openLocalDocumentBundle(
          output,
          isMarkdown: markdown,
        );
        final chapter = await book.chapter(0);
        expect(chapter.text, (await book.chapter(0, textOnly: true)).text);
        expect(chapter.text, isNot(contains('unavailable')));
        expect(chapter.blocks.where((b) => b.formula != null), hasLength(2));
        expect(
          chapter.blocks
              .expand((b) => b.inlines)
              .where((r) => r.formula != null),
          hasLength(2),
        );
        expect(
          chapter.blocks
              .firstWhere((b) => b.table != null)
              .table!
              .cellInlines
              .last
              .last
              .single
              .formula!
              .tex,
          contains(r'\begin{matrix}'),
        );
      },
    );
  }
}
