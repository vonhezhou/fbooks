import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/html_flow_book.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'snapshot notes preserve nested group table links and legacy name aliases',
    () async {
      final book = HtmlFlowBook(
        formatKey: 'test',
        preserveBlockStyles: true,
        inspection: const PublicationInspection(),
        files: [
          const MapEntry(
            'a.html',
            '<p id="first">Before <a epub:type="noteref" href="b.html#note">Note</a><a epub:type="noteref" href="b.html#legacy">Legacy</a></p>',
          ),
          const MapEntry(
            'b.html',
            '<div id="note" style="padding:1em"><p>Note <a href="a.html#first">Return</a></p><table><tr><td><a href="a.html#first">Cell return</a></td></tr></table></div><a id="different" name="legacy">Legacy target</a>',
          ),
        ],
      );
      final snapshot = await book.snapshot('book');
      expect(snapshot.footnotes[1]['note']!.links.map((link) => link.label), [
        'Return',
        'Cell return',
      ]);
      expect(snapshot.footnotes[1]['legacy']!.text, 'Legacy target');
      final live = await book.linkContent(
        const FlowLinkTarget(chapterIndex: 1, anchor: 'note', isFootnote: true),
      );
      expect(live!.footnote!.links.map((link) => link.label), [
        'Return',
        'Cell return',
      ]);
    },
  );

  test(
    'packaged links decode Unicode and literal percent anchors exactly once',
    () async {
      final book = HtmlFlowBook(
        formatKey: 'test',
        files: [
          const MapEntry(
            'chapters/body.html',
            '<p>Before.</p><p id="中文">Unicode target.</p><p id="literal%20id">Literal target.</p>',
          ),
        ],
        inspection: const PublicationInspection(),
        navigation: [
          (title: 'Unicode', reference: '#${Uri.encodeComponent('中文')}'),
        ],
      );
      expect(book.document('book').tableOfContents.single.anchor, '中文');
      final chapter = await book.chapter(0);
      final index = FlowTextIndex(chapter);
      for (final anchor in ['中文', 'literal%20id']) {
        final target = book.link(
          'chapters/body.html',
          '#${Uri.encodeComponent(anchor)}',
        );
        expect(target?.anchor, anchor);
        final content = await book.linkContent(target!);
        expect(content, isNotNull);
        expect(
          index.validate(content!.locator.textRange!),
          TextRangeStatus.resolved,
        );
      }
    },
  );

  test('invalid URL encoding disables links while preserving readable text', () async {
    final book = HtmlFlowBook(
      formatKey: 'test',
      inspection: const PublicationInspection(),
      files: [
        const MapEntry(
          'index.html',
          '<p><a href="#%FF">Bad anchor</a><a href="%FF.html">Bad path</a></p>',
        ),
      ],
    );
    final chapter = await book.chapter(0);
    expect(chapter.text, 'Bad anchorBad path');
    expect(
      chapter.blocks
          .expand((block) => block.inlines)
          .every((run) => run.linkTarget == null),
      true,
    );
    expect(
      await book.linkContent(
        const FlowLinkTarget(chapterIndex: 0, anchor: 'missing'),
      ),
      isNull,
    );
  });
}
