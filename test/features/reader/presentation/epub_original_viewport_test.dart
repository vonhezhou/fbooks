import 'package:fbooks/features/reader/presentation/epub_original_viewport.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('fbooks/epub-original/test');
  Object? response;
  setUp(() {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async => response,
    );
  });
  tearDown(() {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });

  test('原版字号只接受范围内的比例和对应平台回执', () async {
    response = '[125]';
    expect(await applyOriginalFontScale(channel, 125), isTrue);
    expect(await applyOriginalFontScale(channel, 100), isFalse);
    response = [100.0];
    expect(await applyOriginalFontScale(channel, 100), isTrue);
    response = [201];
    expect(await applyOriginalFontScale(channel, 201), isFalse);
  });

  test('主题核对宿主实际应用编号，图片与批注分开命中', () async {
    response = '[4]';
    expect(await applyOriginalTheme(channel, OriginalTheme.dark), isTrue);
    expect(await applyOriginalTheme(channel, OriginalTheme.book), isFalse);
    response = [0.0];
    expect(await applyOriginalTheme(channel, OriginalTheme.book), isTrue);
    final images = <int>[];
    for (final reply in [
      '[1]',
      [0.0],
      '[1.5]',
      '[-1]',
      '[4096]',
      '[[1,3]]',
    ]) {
      response = reply;
      await readOriginalHits(channel, .5, .4, onImage: images.add);
    }
    expect(images, [1, 0]);
  });

  test('双端只接收有序非空的 UTF-16 选区和完整高亮回执', () async {
    response = ['文𠮷', 1.0, 3.0];
    final selected = await readOriginalSelection(channel);
    expect(selected, (body: '文𠮷', start: 1, end: 3));
    response = '["文𠮷",1,3]';
    expect(await readOriginalSelection(channel), selected);
    for (final range in [
      [0, 0],
      [-1, 2],
      [2, 1],
      [1, 4],
      [1.5, 2],
    ]) {
      response = ['文𠮷', ...range];
      expect(await readOriginalSelection(channel), isNull);
    }
    response = '[1]';
    expect(await paintOriginalHighlights(channel, [1, 3, 0]), isTrue);
    expect(await paintOriginalHighlights(channel, [1, 3, 0, 4, 6, 1]), isFalse);
    response = [0.0];
    expect(await paintOriginalHighlights(channel, []), isTrue);
  });

  test('命中回执支持两端数字格式，重叠时保留两个范围，拒绝半损坏结果', () async {
    response = [
      [1.0, 3.0],
    ];
    expect(await readOriginalHits(channel, .4, .3), [(1, 3)]);
    response = '[[0,5],[1,3]]';
    expect(await readOriginalHits(channel, .4, .3), [(0, 5), (1, 3)]);
    expect(await readOriginalHits(channel, double.nan, .3), isEmpty);
    for (final bad in ['[[1,3],[2,1]]', '[[0.5,3]]', '[[0,262145]]', '[1]']) {
      response = bad;
      expect(await readOriginalHits(channel, .4, .3), isEmpty);
    }
  });

  test('WebKit 传回的整数与浮点数对应同一原文位置', () async {
    response = ['山川', 1.0, -120.5, 0.0, 390.0, 700.0];
    final apple = await readOriginalViewport(channel);
    expect(apple?.start, 1);
    response = ['山川', 1, -120.5, 0, 390, 700];
    expect(await readOriginalViewport(channel), apple);
  });
  test('Android JSON 保留扩展汉字、换行和负向滚动的原文坐标', () async {
    response = r'["𠮷\n川",3,-211.5,0,412.25,731.5]';
    final view = await readOriginalViewport(channel, seek: 3);
    expect(view?.body, '𠮷\n川');
    expect(view?.start, 3);
    expect(view?.scroll, (-211.5, 0));
    expect(view?.size, (412.25, 731.5));
  });

  test('Android 缺失或无效的测量结果不产生定位', () async {
    for (final invalid in [
      'null',
      '["未完成",',
      '["山川",1.5,0,0,390,700]',
      '["山川",2,0,0,390,700]',
      '["山川",1,0,0,0,700]',
    ]) {
      response = invalid;
      expect(await readOriginalViewport(channel), isNull);
    }
  });

  test('无法确认真实字符时不能截断或钳制偏移', () async {
    for (final value in [-1, 0.5, 2, double.nan, double.infinity]) {
      response = ['山川', value, 0, 0, 390, 700];
      expect(await readOriginalViewport(channel), isNull);
    }
    response = null;
    expect(await readOriginalViewport(channel), isNull);
  });
}
