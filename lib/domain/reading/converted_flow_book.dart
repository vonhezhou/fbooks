import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_link.dart';

class ConvertedFlowBook {
  const ConvertedFlowBook({
    required this.document,
    required this.anchors,
    required this.footnotes,
    this.chapterKeyPrefixes = const {},
  });

  final FlowDocument document;
  final List<Map<String, List<int>>> anchors;
  final List<Map<String, FlowFootnote>> footnotes;
  final Map<String, String> chapterKeyPrefixes;
}

class FlowConversionCancelled implements Exception {
  const FlowConversionCancelled();
}
