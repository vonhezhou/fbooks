import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 原生端只执行打包的测量脚本。书内正文、链接和作者样式都不拼进脚本。
class DesktopOriginalChannel extends MethodChannel {
  DesktopOriginalChannel(int id) : super('fbooks/epub-original/$id');

  @override
  Future<T?> invokeMethod<T>(String method, [Object? arguments]) async {
    if (method == 'open' || method == 'close' || method == 'bounds') {
      return super.invokeMethod<T>(method, arguments);
    }
    final value = switch (method) {
      'position' when arguments is int => arguments,
      'selection' => -2,
      'pagination' when arguments is int => {'page': arguments},
      'fontScale' when arguments is int => {'fontScale': arguments},
      'theme' when arguments is int => [arguments],
      'fixedZoom' ||
      'hit' ||
      'highlights' when arguments is List<int> => arguments,
      _ => null,
    };
    if (value == null) return null;
    final name = method == 'fixedZoom' ? 'epub_fixed_zoom' : 'epub_position';
    final script = await rootBundle.loadString('assets/reader/$name.js');
    return super.invokeMethod<T>('evaluate', '$script(${jsonEncode(value)})');
  }
}

/// 原生子窗口跟随正文区域。弹窗、菜单和预览路由覆盖时隐藏，防止截获点击。
class DesktopOriginalView extends StatefulWidget {
  const DesktopOriginalView({
    super.key,
    required this.onCreated,
    required this.onFailure,
  });
  final ValueChanged<DesktopOriginalChannel> onCreated;
  final VoidCallback onFailure;

  @override
  State<DesktopOriginalView> createState() => _DesktopOriginalViewState();
}

class _DesktopOriginalViewState extends State<DesktopOriginalView> {
  static const _factory = MethodChannel('fbooks/epub-desktop');
  static int _next = 0;
  final _id = ++_next;
  late final _channel = DesktopOriginalChannel(_id);
  List<int>? _last;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    unawaited(_create());
  }

  Future<void> _create() async {
    try {
      if (await _factory.invokeMethod<bool>('create', _id) != true) {
        if (mounted) widget.onFailure();
        return;
      }
      if (!mounted) {
        await _channel.invokeMethod<void>('close');
        return;
      }
      widget.onCreated(_channel);
      WidgetsBinding.instance.addPostFrameCallback(_sync);
      WidgetsBinding.instance.ensureVisualUpdate();
    } on Exception {
      if (mounted) widget.onFailure();
    }
  }

  void _sync(Duration time) {
    if (!mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    final bounds = <int>[];
    if (_visible && box != null && box.hasSize && !box.size.isEmpty) {
      final origin = box.localToGlobal(Offset.zero);
      // Win32 使用物理像素，GTK 使用逻辑坐标。
      final factor = defaultTargetPlatform == TargetPlatform.windows
          ? View.of(context).devicePixelRatio
          : 1.0;
      for (final v in [origin.dx, origin.dy, box.size.width, box.size.height]) {
        bounds.add((v * factor).round());
      }
    }
    if (!listEquals(bounds, _last)) {
      _last = bounds;
      unawaited(
        _channel.invokeMethod<void>('bounds', bounds).catchError((
          Object error,
        ) {
          if (mounted) widget.onFailure();
        }),
      );
    }
    WidgetsBinding.instance.addPostFrameCallback(_sync);
  }

  @override
  Widget build(BuildContext context) {
    _visible = ModalRoute.isCurrentOf(context) ?? true;
    return const SizedBox.expand();
  }
}

int? desktopLinkId(Uri page, String address) {
  final prefix = '$page?fbooks-link=';
  if (!address.startsWith(prefix)) return null;
  final index = int.tryParse(address.substring(prefix.length));
  return index != null &&
          index >= 0 &&
          index < 4096 &&
          address == '$prefix$index'
      ? index
      : null;
}
