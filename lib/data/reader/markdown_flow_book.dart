import 'package:fbooks/data/reader/epub_style_resolver.dart';
import 'package:fbooks/data/reader/html_flow_book.dart';
import 'package:fbooks/data/reader/markup_document.dart';

HtmlFlowBook parseMarkdownForFlow(
  String source, {
  String sourcePath = 'index.md',
  Map<String, EpubStyleResource> resources = const {},
}) {
  final content = MarkupDocument(source, isMarkdown: true);
  return HtmlFlowBook(
    formatKey: 'markdown',
    files: [MapEntry(sourcePath, content.document.outerHtml)],
    resources: resources,
    inspection: content.inspection,
    resolvePath: resolveDocumentPath,
    navigation: [
      for (final heading in content.headings)
        (
          title: heading.title,
          reference: '#${Uri.encodeComponent(heading.anchor)}',
        ),
    ],
  );
}
