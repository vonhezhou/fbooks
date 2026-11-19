import 'dart:typed_data';

import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:flutter/material.dart';

TextSpan _span(
  List<FlowListMarkerPart> parts,
  TextStyle style,
  double size, {
  Widget Function(FlowListMarkerRaster part)? image,
}) => TextSpan(
  style: style,
  children: [
    for (final part in parts)
      switch (part) {
        FlowListMarkerText() => TextSpan(text: part.text),
        FlowListMarkerRaster() => WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: SizedBox.square(dimension: size, child: image?.call(part)),
        ),
      },
  ],
);

/// WidgetSpan 在外层统一缩放；这里度量未缩放的文字和固定一 em 图像槽。
Size measureReaderCounterMarker(
  List<FlowListMarkerPart> parts, {
  required TextStyle style,
  required double size,
  required TextDirection direction,
}) {
  final painter =
      TextPainter(
        text: _span(parts, style, size),
        textDirection: direction,
        maxLines: 1,
      )..setPlaceholderDimensions([
        for (final part in parts)
          if (part is FlowListMarkerRaster)
            PlaceholderDimensions(
              size: Size.square(size),
              alignment: PlaceholderAlignment.middle,
            ),
      ]);
  painter.layout();
  final result = painter.size;
  painter.dispose();
  return result;
}

/// 混合装饰整体就绪后才显示；任一图像失败显示完整文字回退并保持原槽尺寸。
class ReaderCounterMarker extends StatefulWidget {
  const ReaderCounterMarker({
    super.key,
    required this.parts,
    required this.size,
    required this.style,
    required this.direction,
    required this.fallback,
  });
  final List<FlowListMarkerPart> parts;
  final double size;
  final TextStyle style;
  final TextDirection direction;
  final String fallback;

  @override
  State<ReaderCounterMarker> createState() => _ReaderCounterMarkerState();
}

class _ReaderCounterMarkerState extends State<ReaderCounterMarker> {
  List<Uint8List>? _sources;
  var _generation = 0;
  var _ready = false;
  var _failed = false;
  var _failureScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void didUpdateWidget(ReaderCounterMarker oldWidget) {
    super.didUpdateWidget(oldWidget);
    _load();
  }

  void _load() {
    final seen = Set<Uint8List>.identity();
    final sources = [
      for (final part in widget.parts)
        if (part is FlowListMarkerRaster && seen.add(part.bytes)) part.bytes,
    ];
    if (_sources case final previous?
        when previous.length == sources.length &&
            List.generate(
              sources.length,
              (index) => identical(previous[index], sources[index]),
            ).every((same) => same)) {
      return;
    }
    _sources = sources;
    final generation = ++_generation;
    _ready = sources.isEmpty;
    _failed = false;
    _failureScheduled = false;
    if (_ready) return;
    var failed = false;
    Future.wait([
      for (final bytes in sources)
        precacheImage(
          MemoryImage(bytes),
          context,
          onError: (_, _) => failed = true,
        ),
    ]).then((_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _ready = true;
        _failed = failed;
      });
    });
  }

  void _lateFailure(int generation) {
    if (_failed || _failureScheduled || generation != _generation) return;
    _failureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != _generation) return;
      setState(() => _failed = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final show = _ready && !_failed;
    final generation = _generation;
    return Directionality(
      textDirection: widget.direction,
      child: Semantics(
        excludeSemantics: true,
        child: SelectionContainer.disabled(
          child: Stack(
            clipBehavior: Clip.none,
            textDirection: widget.direction,
            children: [
              Opacity(
                opacity: show ? 1 : 0,
                child: Text.rich(
                  _span(
                    widget.parts,
                    widget.style,
                    widget.size,
                    image: show
                        ? (part) => Image.memory(
                            part.bytes,
                            fit: BoxFit.contain,
                            excludeFromSemantics: true,
                            errorBuilder: (_, _, _) {
                              _lateFailure(generation);
                              return const SizedBox.shrink();
                            },
                          )
                        : null,
                  ),
                  textDirection: widget.direction,
                  textScaler: TextScaler.noScaling,
                  softWrap: false,
                  maxLines: 1,
                  overflow: TextOverflow.visible,
                ),
              ),
              if (!show)
                Positioned.fill(
                  child: IgnoreBaseline(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                        widget.fallback,
                        style: widget.style,
                        textDirection: widget.direction,
                        textScaler: TextScaler.noScaling,
                        softWrap: false,
                        maxLines: 1,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
