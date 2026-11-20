import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_link.dart';

class ConvertedFlowBook {
  const ConvertedFlowBook({
    required this.document,
    required this.anchors,
    required this.footnotes,
  });

  final FlowDocument document;
  final List<Map<String, List<int>>> anchors;
  final List<Map<String, FlowFootnote>> footnotes;
}

class FlowConversionCancelled implements Exception {
  const FlowConversionCancelled();
}
