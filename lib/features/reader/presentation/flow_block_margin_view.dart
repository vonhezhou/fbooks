import 'dart:math' as math;

import 'package:fbooks/application/reader/flow_margin_collapse.dart';
import 'package:fbooks/application/reader/flow_table_caption_group.dart';
import 'package:fbooks/domain/reading/flow_box_decoration.dart';
import 'package:fbooks/features/reader/presentation/flow_collapsed_table_box.dart';
import 'package:fbooks/features/reader/presentation/flow_pattern_border.dart';
import 'package:fbooks/domain/reading/flow_box_insets.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/flow_margin_layout.dart';
import 'package:fbooks/features/reader/presentation/reader_background_image.dart';
import 'package:flutter/material.dart';

typedef FlowMarginLeafBuilder = Widget Function(
  FlowBlock block,
  double width, {
  required bool removeQuoteIndent,
  required bool removeListIndent,
  required double markerGutterCredit,
});

/// 在同一原生盒树中解析长度、折叠边界并排布；文字外间距由盒树统一处理。
class FlowBlockMarginView extends StatelessWidget {
  const FlowBlockMarginView({
    super.key,
    required this.blocks,
    required this.preferences,
    required this.foreground,
    required this.buildLeaf,
  });
  final List<FlowBlock> blocks;
  final TextReadingPreferences preferences;
  final Color foreground;
  final FlowMarginLeafBuilder buildLeaf;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      double resolve(FlowLength? length, double width) =>
          length?.resolve(
            fontSize: preferences.fontSize,
            rootFontSize: preferences.fontSize,
            containingWidth: width,
          ) ??
          0;
      Color color(FlowBoxColor value) =>
          value.argb == null ? foreground : Color(value.argb!);
      FlowMarginNode<_Box> node(
        FlowBlock block,
        double width, {
        FlowBlockKind? spacingOwner,
        bool removeQuoteIndent = false,
        EdgeInsets? listGutter,
      }) {
        if (block.kind != FlowBlockKind.group ||
            flowTableCaptionGroup(block) != null) {
          final removeSpacing =
              spacingOwner != null &&
              spacingOwner == (block.boxKind ?? block.kind);
          final text =
              block.kind == FlowBlockKind.paragraph ||
              block.kind == FlowBlockKind.heading ||
              block.kind == FlowBlockKind.quote ||
              block.kind == FlowBlockKind.preformatted ||
              block.kind == FlowBlockKind.listItem;
          return FlowMarginNode(
            value: _Box(
              block: block,
              width: width,
              removeQuoteIndent: removeQuoteIndent,
              removeListIndent: listGutter != null,
              markerGutterCredit: (block.rightToLeft ?? preferences.rightToLeft)
                  ? listGutter?.right ?? 0
                  : listGutter?.left ?? 0,
            ),
            before:
                text && !removeSpacing && block.kind == FlowBlockKind.heading
                ? 12
                : 0,
            after:
                !text ||
                    removeSpacing ||
                    (listGutter != null &&
                        (block.boxKind ?? block.kind) == FlowBlockKind.listItem)
                ? 0
                : block.kind == FlowBlockKind.heading
                ? 12
                : preferences.paragraphSpacing,
            hasContent: true,
          );
        }
        final margin = block.margin?.resolve(preferences.rightToLeft);
        final left = resolve(margin?.left, width);
        final right = resolve(margin?.right, width);
        final boxWidth = math.max(0.0, width - left - right);
        final collapsed = collapsedFlowTableBox(block, preferences);
        final padding = collapsed == null
            ? block.padding?.resolve(preferences.rightToLeft)
            : null;
        final insets = EdgeInsets.fromLTRB(
          resolve(padding?.left, width),
          resolve(padding?.top, width),
          resolve(padding?.right, width),
          resolve(padding?.bottom, width),
        );
        final decoration = collapsed == null
            ? block.decoration?.resolve(preferences.rightToLeft)
            : null;
        BorderSide side(FlowBoxBorderSide? side) {
          final thickness = side == null || !side.visible
              ? 0.0
              : resolve(side.width, width);
          return thickness > 0
              ? BorderSide(width: thickness, color: color(side!.color))
              : BorderSide.none;
        }

        final border = flowPatternBorder(
          Border(
            top: side(decoration?.top),
            right: side(decoration?.right),
            bottom: side(decoration?.bottom),
            left: side(decoration?.left),
          ),
          decoration,
        );
        final contentWidth = math.max(
          0.0,
          boxWidth - insets.horizontal - border.dimensions.horizontal,
        );
        final authoredTextBox = margin != null && block.boxKind != null;
        return FlowMarginNode(
          value: _Box(
            block: block,
            width: boxWidth,
            left: left,
            right: right,
            padding: insets,
            collapsedTable: collapsed != null,
            decoration: BoxDecoration(
              color: decoration?.backgroundColor == null
                  ? null
                  : color(decoration!.backgroundColor!),
              border: border,
            ),
          ),
          before: resolve(margin?.top, width),
          after:
              margin != null &&
                  block.boxKind == FlowBlockKind.paragraph &&
                  preferences.paragraphSpacing > 0
              ? preferences.paragraphSpacing
              : resolve(margin?.bottom, width),
          collapseStart: insets.top + border.top.width == 0,
          collapseEnd: insets.bottom + border.bottom.width == 0,
          children: [
            for (final child in block.children)
              node(
                child,
                contentWidth,
                listGutter: block.isListContainer ? insets : listGutter,
                spacingOwner: authoredTextBox
                    ? block.boxKind
                    : block.boxKind == null
                    ? spacingOwner
                    : null,
                removeQuoteIndent:
                    (removeQuoteIndent &&
                        block.boxKind != FlowBlockKind.quote) ||
                    (authoredTextBox && block.boxKind == FlowBlockKind.quote),
              ),
          ],
        );
      }

      final plan = collapseFlowMargins(
        FlowMarginNode(
          value: _Box(width: constraints.maxWidth),
          collapseStart: false,
          collapseEnd: false,
          children: [
            for (final block in blocks) node(block, constraints.maxWidth),
          ],
        ),
      );
      Widget buildBox(FlowMarginPlan<_Box> plan) {
        final box = plan.value;
        final block = box.block;
        if (block != null &&
            (block.kind != FlowBlockKind.group ||
                flowTableCaptionGroup(block) != null)) {
          return buildLeaf(
            block,
            box.width,
            removeQuoteIndent: box.removeQuoteIndent,
            removeListIndent: box.removeListIndent,
            markerGutterCredit: box.markerGutterCredit,
          );
        }
        // 前窗退出后，重叠块继续使用原来的渲染与图像状态；重复实例按同级次数区分。
        final occurrences = Map<FlowBlock?, int>.identity();
        return FlowMarginLayout(
          includePaintOverflow: block == null,
          padding: box.padding,
          decoration: box.decoration,
          background: block?.background == null || box.collapsedTable
              ? null
              : ReaderBackgroundImage(background: block!.background!),
          children: [
            for (final child in plan.children)
              FlowMarginLayoutItem(
                key: ValueKey((
                  ObjectKey(child.value.block),
                  occurrences.update(
                    child.value.block,
                    (count) => count + 1,
                    ifAbsent: () => 0,
                  ),
                )),
                plan: child,
                left: child.value.left,
                right: child.value.right,
                child: buildBox(child),
              ),
          ],
        );
      }

      return buildBox(plan);
    },
  );
}

class _Box {
  const _Box({
    required this.width,
    this.block,
    this.left = 0,
    this.right = 0,
    this.padding = EdgeInsets.zero,
    this.decoration,
    this.collapsedTable = false,
    this.removeQuoteIndent = false,
    this.removeListIndent = false,
    this.markerGutterCredit = 0,
  });
  final FlowBlock? block;
  final double width;
  final double left;
  final double right;
  final EdgeInsets padding;
  final BoxDecoration? decoration;
  final bool collapsedTable;
  final bool removeQuoteIndent;
  final bool removeListIndent;
  final double markerGutterCredit;
}
