import 'package:fbooks/domain/reading/flow_background_image.dart';
import 'package:flutter/material.dart';

/// 只绘制背景，不参与命中、语义或正文测量；父级决定实际容器边界。
class ReaderBackgroundImage extends StatelessWidget {
  const ReaderBackgroundImage({super.key, required this.background});
  final FlowBackgroundImage background;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          image: DecorationImage(
            image: MemoryImage(background.bytes),
            fit: switch (background.fit) {
              FlowBackgroundFit.cover => BoxFit.cover,
              FlowBackgroundFit.contain => BoxFit.contain,
              FlowBackgroundFit.natural => BoxFit.none,
            },
            repeat: switch (background.repeat) {
              FlowBackgroundRepeat.both => ImageRepeat.repeat,
              FlowBackgroundRepeat.horizontal => ImageRepeat.repeatX,
              FlowBackgroundRepeat.vertical => ImageRepeat.repeatY,
              FlowBackgroundRepeat.none => ImageRepeat.noRepeat,
            },
            alignment: Alignment(background.x * 2 - 1, background.y * 2 - 1),
            colorFilter: Theme.of(context).brightness == Brightness.dark
                ? const ColorFilter.mode(Color(0xff505050), BlendMode.modulate)
                : null,
            onError: (_, _) {},
          ),
        ),
      ),
    ),
  );
}
