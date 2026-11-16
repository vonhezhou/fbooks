import 'package:fbooks/domain/reading/flow_formula.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';

/// 公式作为不可分割的图形，周围文字继续使用正文的稳定范围。
class ReaderFormula extends StatelessWidget {
  const ReaderFormula({
    super.key,
    required this.formula,
    this.style,
    this.maxWidth,
    this.tableCell = false,
  });

  final FlowFormula formula;
  final TextStyle? style;
  final double? maxWidth;
  final bool tableCell;

  @override
  Widget build(BuildContext context) {
    final unavailable = AppLocalizations.of(context).readerFormulaUnavailable;
    final effectiveStyle = DefaultTextStyle.of(context).style.merge(style);
    final tex = formula.tex;
    final width =
        maxWidth ??
        (MediaQuery.sizeOf(context).width - 64).clamp(48, double.infinity);
    return Semantics(
      image: true,
      label: formula.alternativeText.isEmpty
          ? unavailable
          : formula.alternativeText,
      child: SelectionContainer.disabled(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            // 伸缩围栏和根式依赖 LayoutBuilder，固定公式列宽可避免
            // 表格的固有宽度查询下探到公式布局。长式在列内滚动。
            minWidth: tableCell ? (width / 2).clamp(48, 300) : 0,
            maxWidth: tableCell ? (width / 2).clamp(48, 300) : width,
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: tex == null
                ? Text(unavailable, style: effectiveStyle)
                : Math.tex(
                    tex,
                    mathStyle: formula.displayStyle
                        ? MathStyle.display
                        : MathStyle.text,
                    textStyle: effectiveStyle,
                    onErrorFallback: (_) =>
                        Text(unavailable, style: effectiveStyle),
                  ),
          ),
        ),
      ),
    );
  }
}
