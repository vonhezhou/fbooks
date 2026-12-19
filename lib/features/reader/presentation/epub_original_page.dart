import 'dart:async';

import 'package:fbooks/application/reader/epub_original.dart';
import 'package:fbooks/application/reader/flow_reading_session.dart';
import 'package:fbooks/domain/reading/flow_document.dart';
import 'package:fbooks/domain/reading/flow_layout_feature.dart';
import 'package:fbooks/domain/reading/text_reading_preferences.dart';
import 'package:fbooks/features/reader/presentation/epub_fixed_page.dart';
import 'package:fbooks/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _viewType = 'fbooks/epub-original';

bool get originalPlatformSupported =>
    !kIsWeb &&
    const {
      TargetPlatform.iOS,
      TargetPlatform.macOS,
      TargetPlatform.android,
    }.contains(defaultTargetPlatform);

bool supportsOriginalView(FlowReadingSession session) =>
    originalPlatformSupported &&
    session is FlowAnnotationEvidenceReadingSession &&
    (session as FlowAnnotationEvidenceReadingSession)
            .annotationSourceIdentity
            ?.scope ==
        'original-file';

bool preferOriginalChapter(
  TextReadingPreferences preferences,
  FlowChapter chapter,
) {
  if (chapter.sourceKey?.startsWith('epub:') != true) return false;
  switch (preferences.epubEngine) {
    case EpubEngine.standard:
      return false;
    case EpubEngine.original:
      return true;
    case EpubEngine.automatic:
      if (chapter.layoutFeatures.contains(FlowLayoutFeature.fixedLayout)) {
        return true;
      }
      if (chapter.layoutFeatures.contains(FlowLayoutFeature.verticalWriting)) {
        return preferences.epubWritingMode != EpubWritingMode.horizontal &&
            VerticalTextPreview.parse(chapter) == null;
      }
      // 只有文字与图片共用段落或背景时才依赖作者布局，独立插图仍走标准阅读。
      bool mixed(List<FlowInline> spans) =>
          spans.any((span) => span.isImage) &&
          spans.any((span) => !span.isImage && span.text.trim().isNotEmpty);
      bool requiresLayout(FlowBlock block) =>
          (block.background != null && block.text.trim().isNotEmpty) ||
          mixed(block.inlines) ||
          block.children.any(requiresLayout);
      return chapter.blocks.isEmpty
          ? mixed(chapter.inlines)
          : chapter.blocks.any(requiresLayout);
  }
}

/// 独立视图不发布临时滚动坐标。关闭或加载失败时原阅读器仍持有原文位置。
class EpubOriginalPage extends StatefulWidget {
  const EpubOriginalPage({
    super.key,
    required this.session,
    required this.initialChapter,
    required this.open,
  });

  final FlowReadingSession session;
  final int initialChapter;
  final OpenEpubOriginal open;

  @override
  State<EpubOriginalPage> createState() => _EpubOriginalPageState();
}

class _EpubOriginalPageState extends State<EpubOriginalPage> {
  late int _chapter = widget.initialChapter;
  int _attempt = 0;
  bool _failed = false;

  void _show(int index) => setState(() {
    _chapter = index;
    _attempt++;
    _failed = false;
  });

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final chapters = widget.session.document.chapters;
    final attempt = _attempt;
    final chapter = _chapter;
    return Scaffold(
      appBar: AppBar(
        leading: const CloseButton(),
        actions: [
          if (!_failed && chapter != widget.initialChapter)
            IconButton(
              tooltip: strings.epubOpenChapter,
              onPressed: () => Navigator.pop(context, chapter),
              icon: const Icon(Icons.menu_book),
            ),
        ],
        title: Text(chapters[chapter].title, overflow: TextOverflow.ellipsis),
      ),
      body: SafeArea(
        child: _failed
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(strings.epubOriginalFailed),
                      TextButton(
                        onPressed: () => _show(chapter),
                        child: Text(strings.retry),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(strings.epubStandard),
                      ),
                    ],
                  ),
                ),
              )
            : _OriginalChapter(
                key: ValueKey(attempt),
                open: (cancelled) =>
                    widget.open(widget.session, chapter, cancelled),
                onFailure: () {
                  if (mounted && attempt == _attempt) {
                    setState(() => _failed = true);
                  }
                },
              ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              strings.epubOriginalPosition,
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            Row(
              children: [
                IconButton(
                  tooltip: strings.previousChapter,
                  onPressed: chapter == 0 ? null : () => _show(chapter - 1),
                  icon: const Icon(Icons.skip_previous),
                ),
                Expanded(
                  child: Text(
                    strings.chapterProgress(chapter + 1, chapters.length),
                    textAlign: TextAlign.center,
                  ),
                ),
                IconButton(
                  tooltip: strings.nextChapter,
                  onPressed: chapter + 1 == chapters.length
                      ? null
                      : () => _show(chapter + 1),
                  icon: const Icon(Icons.skip_next),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OriginalChapter extends StatefulWidget {
  const _OriginalChapter({
    super.key,
    required this.open,
    required this.onFailure,
  });
  final Future<EpubOriginal> Function(bool Function() cancelled) open;
  final VoidCallback onFailure;

  @override
  State<_OriginalChapter> createState() => _OriginalChapterState();
}

class _OriginalChapterState extends State<_OriginalChapter> {
  EpubOriginal? _source;
  MethodChannel? _channel;
  bool _ready = false;
  Timer? _deadline;

  @override
  void initState() {
    super.initState();
    _deadline = Timer(const Duration(seconds: 15), _fail);
    unawaited(_open());
  }

  void _fail() {
    if (mounted) widget.onFailure();
  }

  Future<void> _open() async {
    try {
      final source = await widget.open(() => !mounted);
      if (!mounted) {
        await source.close();
        return;
      }
      setState(() => _source = source);
    } catch (_) {
      _fail();
    }
  }

  Future<void> _created(int id) async {
    if (!mounted) return;
    final source = _source!;
    final channel = _channel = MethodChannel('$_viewType/$id');
    channel.setMethodCallHandler((call) async {
      if (!mounted || channel != _channel) return null;
      switch (call.method) {
        case 'read':
          final uri = Uri.tryParse(call.arguments as String);
          if (uri == null) return null;
          final result = await source.read(uri);
          if (!mounted || result == null || channel != _channel) return null;
          return {'type': result.mimeType, 'bytes': result.bytes};
        case 'ready':
          _deadline?.cancel();
          setState(() => _ready = true);
        case 'failed':
          _fail();
      }
      return null;
    });
    try {
      final opened = await channel.invokeMethod<bool>('open', {
        'url': source.location.toString(),
        'fixed': source.fixed,
      });
      if (opened != true) _fail();
    } on Exception {
      _fail();
    }
  }

  Future<void> _closeChannel(MethodChannel channel) async {
    channel.setMethodCallHandler(null);
    try {
      await channel.invokeMethod<void>('close');
    } on PlatformException {
      // 宿主销毁与路由关闭可能同时发生。
    } on MissingPluginException {
      // 原生视图可能已经先于路由销毁。
    }
  }

  @override
  void dispose() {
    _deadline?.cancel();
    if (_channel case final channel?) unawaited(_closeChannel(channel));
    unawaited(_source?.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      if (_source != null)
        switch (defaultTargetPlatform) {
          TargetPlatform.iOS => UiKitView(
            viewType: _viewType,
            onPlatformViewCreated: _created,
          ),
          TargetPlatform.macOS => AppKitView(
            viewType: _viewType,
            onPlatformViewCreated: _created,
          ),
          TargetPlatform.android => AndroidView(
            viewType: _viewType,
            onPlatformViewCreated: _created,
          ),
          _ => const SizedBox.shrink(),
        },
      if (!_ready) const Center(child: CircularProgressIndicator()),
    ],
  );
}
