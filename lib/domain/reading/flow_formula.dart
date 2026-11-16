/// 公式作为独立的排版对象，周围正文继续使用文字范围定位。
class FlowFormula {
  const FlowFormula({
    required this.tex,
    required this.alternativeText,
    this.displayStyle = false,
  });

  final String? tex;
  final String alternativeText;
  final bool displayStyle;
}
