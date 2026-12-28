import 'dart:typed_data';

import 'package:fbooks/domain/reading/flow_background_image.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/epub_original_page.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const automatic = TextReadingPreferences(epubEngine: EpubEngine.automatic);
  FlowChapter sample({
    FlowLayoutFeature? feature,
    String? markup,
    String key = 'epub:text.xhtml#',
    List<FlowInline> spans = const [],
  }) => FlowChapter(
    index: 0,
    title: 'test',
    text: '春',
    sourceKey: key,
    layoutFeatures: {?feature},
    fixedLayoutHtml: markup,
    inlines: spans,
  );

  test('自动选择保留普通横竖排，复杂竖排和固定页使用原版', () {
    expect(preferOriginalChapter(automatic, sample()), isFalse);
    expect(
      preferOriginalChapter(
        automatic,
        sample(
          feature: FlowLayoutFeature.verticalWriting,
          markup: '<style>body{writing-mode:vertical-rl}</style><p>春</p>',
        ),
      ),
      isFalse,
    );
    final complex = sample(
      feature: FlowLayoutFeature.verticalWriting,
      markup: '<p>春<img src="a.png"/></p>',
    );
    expect(preferOriginalChapter(automatic, complex), isTrue);
    expect(
      preferOriginalChapter(
        automatic.copyWith(epubWritingMode: EpubWritingMode.horizontal),
        complex,
      ),
      isFalse,
    );
    final fixed = sample(feature: FlowLayoutFeature.fixedLayout);
    expect(preferOriginalChapter(automatic, fixed), isTrue);
    expect(
      preferOriginalChapter(TextReadingPreferences.defaults, fixed),
      isFalse,
    );
    final original = automatic.copyWith(epubEngine: EpubEngine.original);
    expect(preferOriginalChapter(original, sample()), isTrue);
    expect(preferOriginalChapter(original, sample(key: 'fb2:1')), isFalse);
  });
  test('EPUB 和 KF8 的行内图标与浮动插图保留标准阅读，明确原版优先', () {
    for (final key in ['epub:text.xhtml#', 'mobi:part0001.html']) {
      for (final side in [null, FlowFloatSide.left, FlowFloatSide.right]) {
        final image = FlowInline(
          text: '',
          imageBytes: Uint8List(1),
          floating: side == null
              ? null
              : (side: side, margin: null, figure: false),
        );
        final chapter = sample(
          key: key,
          spans: [
            image,
            const FlowInline(text: '春'),
          ],
        );
        expect(preferOriginalChapter(automatic, chapter), isFalse);
        expect(
          preferOriginalChapter(
            automatic.copyWith(epubEngine: EpubEngine.original),
            chapter,
          ),
          isTrue,
        );
      }
    }
  });

  test('装饰背景不触发原版，坐标标注仅在自动模式下改变首选引擎', () {
    for (final key in ['epub:map.xhtml#', 'mobi:part0001.html']) {
      for (final positioned in [false, true]) {
        final chapter = FlowChapter(
          index: 0,
          title: 'Map',
          sourceKey: key,
          text: '港口',
          requiresSpatialLayout: positioned,
          blocks: [
            FlowBlock.group(const [
              FlowBlock.text([FlowInline(text: '港口')]),
            ], background: FlowBackgroundImage(bytes: Uint8List(1))),
          ],
        );
        expect(preferOriginalChapter(automatic, chapter), positioned);
        expect(
          preferOriginalChapter(TextReadingPreferences.defaults, chapter),
          isFalse,
        );
        expect(
          preferOriginalChapter(
            automatic.copyWith(epubEngine: EpubEngine.original),
            chapter,
          ),
          isTrue,
        );
      }
    }
  });

  test('缺少图片资源时只为同段图文尝试原版', () {
    const missing = FlowInline(
      text: '',
      imageLayout: (
        width: null,
        height: null,
        alignment: 'baseline',
        alt: '图示',
        intrinsicWidth: null,
        intrinsicHeight: null,
      ),
    );
    expect(preferOriginalChapter(automatic, sample(spans: [missing])), isFalse);
    expect(
      preferOriginalChapter(
        automatic,
        sample(
          spans: [
            missing,
            const FlowInline(text: '春'),
          ],
        ),
      ),
      isTrue,
    );
  });

  test('旧版拆块丢失图文位置时保留原版兜底', () {
    final chapter = FlowChapter(
      index: 0,
      title: 'test',
      text: '春',
      sourceKey: 'epub:text.xhtml#',
      hasMixedImages: true,
      blocks: [
        FlowBlock.image(Uint8List(1)),
        const FlowBlock.text([FlowInline(text: '春')]),
      ],
    );
    expect(preferOriginalChapter(automatic, chapter), isTrue);
    expect(
      preferOriginalChapter(TextReadingPreferences.defaults, chapter),
      isFalse,
    );
  });
}
