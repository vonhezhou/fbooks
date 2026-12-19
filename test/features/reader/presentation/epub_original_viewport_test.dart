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

  test('WebKit 传回的整数与浮点数对应同一原文位置', () async {
    response = ['山川', 1.0, -120.5, 0.0, 390.0, 700.0];
    final apple = await readOriginalViewport(channel);
    expect(apple?.start, 1);
    response = ['山川', 1, -120.5, 0, 390, 700];
    expect(await readOriginalViewport(channel), apple);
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
