import 'package:fbooks/domain/reading/flow_formula.dart';

const flowFormulaTag = 'fbooks-formula';
const maxFormulaTexLength = 16384;

Map<String, String> encodeFlowFormula(FlowFormula formula) => {
  'data-tex': formula.tex ?? '',
  'data-alt': formula.alternativeText,
  'data-display': '${formula.displayStyle}',
};

FlowFormula decodeFlowFormula(Map<Object, String> attributes) {
  final tex = attributes['data-tex'] ?? '';
  return FlowFormula(
    tex: tex.isEmpty || tex.length > maxFormulaTexLength ? null : tex,
    alternativeText: String.fromCharCodes(
      (attributes['data-alt'] ?? '').runes.take(512),
    ),
    displayStyle: attributes['data-display'] == 'true',
  );
}
