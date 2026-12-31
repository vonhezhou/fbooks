import 'dart:async';

import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/speech/speech_controller.dart';
import 'package:fbooks/domain/speech/mimo_api_key_store.dart';
import 'package:fbooks/domain/speech/speech_playback.dart';
import 'package:fbooks/features/speech/presentation/speech_player.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../application/speech/speech_controller_test.dart' as support;

class _Keys implements MimoApiKeyStore {
  String? value;
  int reads = 0;
  bool unavailable = false;
  bool invalid = false;
  Completer<void>? gate;

  void _check() {
    if (unavailable) throw StateError('sensitive storage error');
  }

  @override
  Future<bool> hasKey() async {
    reads++;
    await gate?.future;
    _check();
    return value != null;
  }

  @override
  Future<void> save(String key) async {
    _check();
    if (invalid) throw const FormatException('sensitive key error');
    value = key;
  }

  @override
  Future<void> clear() async {
    _check();
    value = null;
  }
}

class _Mimo extends support.SpeechTestEngine {
  int loads = 0;
  Completer<void>? stopGate;

  @override
  Future<List<SpeechVoice>> initialize() {
    loads++;
    return super.initialize();
  }

  @override
  Future<void> stop() async {
    await stopGate?.future;
    await super.stop();
  }
}

Future<SpeechController> _pumpPlayer(
  WidgetTester tester,
  _Keys keys,
  _Mimo mimo, {
  Locale locale = const Locale('zh'),
}) async {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final controller = SpeechController(
    engine: support.SpeechTestEngine(),
    onlineEngines: {
      SpeechSource.edge: support.SpeechTestEngine(),
      SpeechSource.mimo: mimo,
    },
    repository: support.SpeechTestStore(),
    publications: support.SpeechTestPublications(),
    sessions: support.SpeechTestSessions(),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        speechControllerProvider.overrideWithValue(controller),
        mimoApiKeyStoreProvider.overrideWithValue(keys),
      ],
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: SpeechPlayer(start: support.book('one'))),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  if (target.hitTestable().evaluate().isEmpty) {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _close(WidgetTester tester, SpeechController controller) async {
  await tester.pumpWidget(const SizedBox());
  await controller.close();
}

void main() {
  final mimo = find.byKey(const Key('speech-mimo'));
  final edge = find.byKey(const Key('speech-edge'));
  final keyField = find.byType(TextField);
  final enable = find.text('本次启用');
  final save = find.text('保存');

  testWidgets('手机、平板、桌面调整窗口时保留 MiMo 授权与可操作按钮', (tester) async {
    final keys = _Keys()..value = 'test-key';
    final controller = await _pumpPlayer(
      tester,
      keys,
      _Mimo(),
      locale: const Locale('en'),
    );
    await _tap(tester, mimo);
    final consent = find.text('Enable for this session');
    for (final size in [
      const Size(390, 760),
      const Size(800, 1024),
      const Size(1280, 900),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(consent.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    expect(keys.reads, 1);
    await _tap(tester, consent);
    expect(controller.source, SpeechSource.mimo);
    expect(find.byTooltip('MiMo API key').hitTestable(), findsOneWidget);
    await _close(tester, controller);
  });

  testWidgets('首次配置需掩码输入，保存后取消不授权，切换在线源分别授权', (tester) async {
    final engine = _Mimo();
    final keys = _Keys();
    final controller = await _pumpPlayer(tester, keys, engine);
    await _tap(tester, edge);
    await _tap(tester, enable);
    expect(keys.reads, 0);
    await _tap(tester, mimo);
    expect(keys.reads, 1);
    expect(find.textContaining('逐段发送给小米 MiMo'), findsOneWidget);
    expect(find.textContaining('产生费用'), findsOneWidget);
    expect(tester.widget<TextField>(keyField).obscureText, isTrue);
    expect(enable, findsNothing);
    await tester.enterText(keyField, '   ');
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, '保存'))
          .onPressed,
      isNull,
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.enterText(keyField, '  test-key  ');
    await tester.pumpAndSettle();
    await _tap(tester, save);
    tester.view.resetViewInsets();
    expect(keys.value, 'test-key');
    expect(keyField, findsNothing);
    expect(find.textContaining('test-key'), findsNothing);
    await _tap(tester, find.text('取消'));
    expect(controller.source, SpeechSource.edge);
    expect(engine.loads, 0);
    await _tap(tester, mimo);
    expect(keyField, findsNothing);
    await _tap(tester, enable);
    expect(controller.source, SpeechSource.mimo);
    expect(engine.loads, 1);
    expect(find.byType(Slider), findsNothing);
    await _tap(tester, edge);
    await _tap(tester, find.text('取消'));
    expect(controller.source, SpeechSource.mimo);
    await _tap(tester, find.byKey(const Key('speech-system')));
    expect(controller.source, SpeechSource.system);
    expect(find.byType(Slider), findsOneWidget);
    await _close(tester, controller);
  });

  testWidgets('更新或删除密钥先等待 MiMo 停止，删除需确认，修改后不自动续播', (tester) async {
    final engine = _Mimo();
    final keys = _Keys()..value = 'original-key';
    final controller = await _pumpPlayer(tester, keys, engine);
    await _tap(tester, mimo);
    await _tap(tester, enable);
    await _tap(tester, find.text('从当前位置朗读'));
    expect(controller.state.status, SpeechPlaybackStatus.playing);
    final settings = find.byTooltip('MiMo API 密钥');
    await _tap(tester, settings);
    await _tap(tester, find.text('编辑'));
    expect(tester.widget<TextField>(keyField).controller!.text, isEmpty);
    await tester.enterText(keyField, 'replacement');
    await tester.pump();
    final gate = engine.stopGate = Completer<void>();
    await tester.tap(save);
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(keyField, findsOneWidget);
    expect(keys.value, 'original-key');
    gate.complete();
    await tester.pumpAndSettle();
    expect(controller.source, SpeechSource.system);
    expect(controller.state.status, SpeechPlaybackStatus.paused);
    expect(keys.value, 'replacement');
    await _tap(tester, enable);
    await _tap(tester, settings);
    await _tap(tester, find.text('删除'));
    await _tap(tester, find.text('取消'));
    expect(keys.value, 'replacement');
    expect(controller.source, SpeechSource.mimo);
    await _tap(tester, settings);
    await _tap(tester, find.text('删除'));
    keys.unavailable = true;
    await _tap(tester, find.text('删除'));
    expect(controller.source, SpeechSource.system);
    expect(keys.value, 'replacement');
    expect(find.textContaining('系统凭据存储访问失败'), findsOneWidget);
    keys.unavailable = false;
    await _tap(tester, find.text('删除'));
    expect(keys.value, isNull);
    await _tap(tester, mimo);
    expect(keyField, findsOneWidget);
    expect(enable, findsNothing);
    await _close(tester, controller);
  });

  testWidgets('查询或写入安全存储失败不泄漏异常，可重试，在线加载失败显示 MiMo 提示', (tester) async {
    final keys = _Keys()..unavailable = true;
    final engine = _Mimo()..fail = true;
    final controller = await _pumpPlayer(tester, keys, engine);
    await _tap(tester, mimo);
    expect(enable, findsNothing);
    expect(find.textContaining('sensitive'), findsNothing);
    keys.unavailable = false;
    await _tap(tester, find.text('重试'));
    await tester.enterText(keyField, 'test-key');
    await tester.pump();
    keys.unavailable = true;
    await _tap(tester, save);
    expect(find.textContaining('sensitive'), findsNothing);
    expect(find.textContaining('系统凭据存储访问失败'), findsOneWidget);
    expect(enable, findsNothing);
    expect(engine.loads, 0);
    keys.unavailable = false;
    keys.invalid = true;
    await _tap(tester, save);
    expect(find.textContaining('无效字符'), findsOneWidget);
    expect(find.textContaining('sensitive'), findsNothing);
    expect(enable, findsNothing);
    keys.invalid = false;
    await _tap(tester, save);
    await _tap(tester, enable);
    expect(controller.source, SpeechSource.mimo);
    expect(find.textContaining('MiMo 朗读失败'), findsOneWidget);
    expect(find.textContaining('Speech unavailable'), findsNothing);
    expect(find.textContaining('Edge 线上朗读'), findsNothing);
    engine.fail = false;
    await _tap(tester, find.text('从当前位置朗读'));
    expect(controller.state.status, SpeechPlaybackStatus.playing);
    await _close(tester, controller);
  });

  testWidgets('查询密钥期间返回，迟到的结果不会启用线上朗读', (tester) async {
    final keys = _Keys()
      ..value = 'test-key'
      ..gate = Completer<void>();
    final engine = _Mimo();
    final controller = await _pumpPlayer(tester, keys, engine);
    await tester.tap(mimo);
    await tester.pump();
    expect(keys.reads, 1);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    keys.gate!.complete();
    await tester.pumpAndSettle();
    expect(enable, findsNothing);
    expect(controller.source, SpeechSource.system);
    expect(engine.loads, 0);
    await _close(tester, controller);
  });
}
