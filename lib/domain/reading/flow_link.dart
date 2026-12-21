import 'package:fbooks/domain/reading/reading_locator.dart';

class FlowLinkTarget {
  const FlowLinkTarget({
    required this.chapterIndex,
    this.anchor,
    this.mediaIndex,
    this.isFootnote = false,
  });
  final int chapterIndex;
  final String? anchor;
  final int? mediaIndex;
  final bool isFootnote;
}

class FlowFootnoteLink {
  const FlowFootnoteLink({required this.label, required this.target});
  final String label;
  final FlowLinkTarget target;
}

class FlowFootnote {
  const FlowFootnote({required this.text, this.links = const []});
  final String text;
  final List<FlowFootnoteLink> links;
}

class FlowLinkContent {
  const FlowLinkContent({required this.locator, this.footnote, this.text});
  final TextOffsetLocator locator;
  final FlowFootnote? footnote;
  final String? text;
}
