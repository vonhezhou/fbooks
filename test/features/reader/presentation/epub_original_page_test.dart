import 'dart:typed_data';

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
  test('独立插图保留标准阅读，图文同段交由原版', () {
    final image = FlowInline(text: '', imageBytes: Uint8List(1));
    expect(preferOriginalChapter(automatic, sample(spans: [image])), isFalse);
    final kf8 = sample(
      key: 'mobi:part0001.html',
      spans: [image, const FlowInline(text: '春')],
    );
    expect(preferOriginalChapter(TextReadingPreferences.defaults, kf8), isFalse);
    expect(preferOriginalChapter(automatic, kf8), isTrue);
    expect(
      preferOriginalChapter(
        automatic,
        sample(
          spans: [
            image,
            const FlowInline(text: '春'),
          ],
        ),
      ),
      isTrue,
    );
  });
}
