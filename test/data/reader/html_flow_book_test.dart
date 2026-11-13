import 'package:fbooks/application/library/publication_format_inspector.dart';
import 'package:fbooks/application/reader/flow_text_index.dart';
import 'package:fbooks/data/reader/html_flow_book.dart';
import 'package:fbooks/domain/reading/flow_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
