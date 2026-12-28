part of 'epub_fixed_page.dart';

/// 每组基字和注音在画面上并排，正文索引里仍按原文先后排列。
typedef _VerticalRun = ({
  String base,
  String ruby,
  int start,
  bool combined,
  double? latinWidth,
});

typedef _VerticalColumn = ({List<_VerticalRun> runs, bool sideways});

class VerticalTextPreview extends EpubLayoutPreview {
  VerticalTextPreview._(
    this.chapter,
    this._index,
    this._rows,
    this.rightToLeft,
  );

  final bool rightToLeft;

  @override
  final FlowChapter chapter;
  final FlowTextIndex _index;
  final List<List<_VerticalRun>> _rows;

  @override
  bool get canSelect => true;

  // 强制竖排只转换能完整映射的纯文字段落，不能丢弃图片、表格或链接。
  static VerticalTextPreview? fromText(FlowChapter chapter) {
    if (chapter.layoutFeatures.isNotEmpty ||
        chapter.hasTransitionalHtml ||
        chapter.text.length > 32768 ||
        chapter.text.contains('\uFFFC')) {
      return null;
    }
    bool plain(FlowInline span) =>
        !span.isImage &&
        span.table == null &&
        span.formula == null &&
        span.media == null &&
        span.linkTarget == null &&
        span.linkTargetChapterIndex == null &&
        span.script == FlowInlineScript.normal;
    bool supported(FlowBlock block) =>
        block.background == null &&
        block.rightToLeft != true &&
        switch (block.kind) {
          FlowBlockKind.paragraph ||
          FlowBlockKind.heading ||
          FlowBlockKind.quote => block.inlines.every(plain),
          FlowBlockKind.group =>
            !block.isListContainer && block.children.every(supported),
          _ => false,
        };
    if (!chapter.inlines.every(plain) || !chapter.blocks.every(supported)) {
      return null;
    }
    return _parse(chapter, null);
  }

  static VerticalTextPreview? parse(FlowChapter chapter) {
    final source = chapter.fixedLayoutHtml;
    if (chapter.layoutFeatures.length != 1 ||
        !chapter.layoutFeatures.contains(FlowLayoutFeature.verticalWriting) ||
        source == null ||
        source.length > 256 * 1024 ||
        chapter.text.length > 32768) {
      return null;
    }
    return _parse(chapter, source);
  }

  static VerticalTextPreview? _parse(FlowChapter chapter, String? source) {
    final doc = html.parse(
      source ?? '<body style="writing-mode:vertical-rl"></body>',
    );
    if (source == null) {
      for (final line in chapter.text.split(RegExp(r'[\r\n]+'))) {
        doc.body!.append(dom.Element.tag('p')..text = line);
      }
    }
    final body = doc.body;
    if (body == null ||
        doc.querySelector(
              'script, base, link, [hidden], [aria-hidden], [inert], [dir]',
            ) !=
            null ||
        doc.querySelectorAll('*').length > 4096) {
      return null;
    }
    for (final sheet in doc.querySelectorAll('style')) {
      if (sheet.parent != doc.head ||
          sheet.attributes.isNotEmpty ||
          sheet.text.length > 16384 ||
          sheet.text.toLowerCase().contains('@import')) {
        return null;
      }
    }
    final styles = resolveFlowCss(
      doc,
      properties: const {
        'writing-mode',
        'display',
        'visibility',
        'opacity',
        'position',
        'direction',
        'text-combine-upright',
      },
      // 旧式 EPUB 和 WebKit 声明也按同一属性参加级联，保留显式 none 覆盖。
      expandDeclaration: (property, value) {
        if (property == '-epub-text-combine' ||
            property == '-webkit-text-combine') {
          return {
            'text-combine-upright': value.toLowerCase() == 'horizontal'
                ? 'all'
                : value,
          };
        }
        return {property: value};
      },
    );
    // 全章须使用同一列序。只有局部竖排或存在显式横排覆盖时保留原提示。
    final mode =
        styles[body]?['writing-mode'] ??
        styles[doc.documentElement]?['writing-mode'];
    if (mode != 'vertical-rl' && mode != 'vertical-lr') return null;
    for (final node in [
      doc.documentElement!,
      body,
      ...body.querySelectorAll('*'),
    ]) {
      final css = styles[node];
      if (node.attributes.keys.any((k) => k.toString().startsWith('on')) ||
          (css?['writing-mode'] ?? mode) != mode ||
          css?['display'] == 'none' ||
          css?['visibility'] != null ||
          css?['opacity'] != null ||
          css?['position'] != null ||
          css?['direction'] == 'rtl') {
        return null;
      }
    }
    final heading = body.querySelector('h1,h2,h3');
    if (heading != null) {
      if (heading.children.isNotEmpty || heading.text.trim() != chapter.title) {
        return null;
      }
      heading.remove();
    }
    final index = FlowTextIndex(chapter);
    final rows = <List<_VerticalRun>>[];
    var row = <_VerticalRun>[];
    void flush() {
      if (row.isNotEmpty) rows.add(row);
      row = <_VerticalRun>[];
    }

    var cursor = 0;
    var space = false;
    // 按字素排版，原文定位仍以 UTF-16 码元计。仅接受有基字的变体选择符和假名浊点。
    final supported = RegExp(
      r'^(?:[\x21-\x7e\u3001-\u301f\uff01-\uff60\uac00-\ud7a3—―…×“”□﹛﹜]'
      r'|[\u3041-\u3096\u30a1-\u30fe][\u3099\u309a]?'
      r'|[\u3400-\u9fff\uf900-\ufaff\u{20000}-\u{2a6df}\u{2a700}-\u{2ee5f}'
      r'\u{2f800}-\u{2fa1f}\u{30000}-\u{3347f}][\ufe00-\ufe0f\u{e0100}-\u{e01ef}]?)+$',
      unicode: true,
    );
    bool add(String base, {String ruby = '', bool combined = false}) {
      final raw = base + ruby;
      if (!supported.hasMatch(raw) || !index.text.startsWith(raw, cursor)) {
        return false;
      }
      // 规范索引忽略空白，但英文单词之间仍要留空，空格不生成点击范围。
      if (space &&
          row.isNotEmpty &&
          row.last.base.codeUnitAt(0) < 128 &&
          base.codeUnitAt(0) < 128) {
        row.add((
          base: ' ',
          ruby: '',
          start: cursor,
          combined: false,
          latinWidth: null,
        ));
      }
      space = false;
      row.add((
        base: base,
        ruby: ruby,
        start: cursor,
        combined: combined,
        latinWidth: null,
      ));
      cursor += raw.length;
      return true;
    }

    final digits = RegExp(r'^[0-9０-９]{1,2}$');
    bool visit(dom.Node node, int depth) {
      if (depth > 32) return false;
      if (node is dom.Text) {
        for (final glyph in node.data.characters) {
          if (FlowTextIndex.normalize(glyph).isEmpty) {
            space = true;
          } else if (!add(glyph)) {
            return false;
          }
        }
        return true;
      }
      if (node is! dom.Element) return node is dom.Comment;
      final tag = node.localName;
      if (tag == 'ruby') {
        // 旧版外字图片可能以注释保留在基字和注音之间，不参与正文坐标。
        final parts = node.nodes.where((n) => n is! dom.Comment).toList();
        if (parts.length != 2 || parts.first is! dom.Text) return false;
        final rt = parts.last;
        if (rt is! dom.Element ||
            rt.localName != 'rt' ||
            rt.children.isNotEmpty) {
          return false;
        }
        final base = FlowTextIndex.normalize(parts.first.text!);
        final ruby = FlowTextIndex.normalize(rt.text);
        return base.isNotEmpty &&
            base.characters.length <= 6 &&
            ruby.isNotEmpty &&
            ruby.characters.length <= 12 &&
            add(base, ruby: ruby);
      }
      final block = const {
        'body',
        'section',
        'div',
        'p',
        'br',
        'blockquote',
      }.contains(tag);
      if (!block && !const {'span', 'strong', 'em', 'b', 'i'}.contains(tag)) {
        return false;
      }
      // 仅合并作者直接标记的纯数字行内元素，不从 class 名或邻近数字推断。
      if (!block && node.children.isEmpty) {
        final combine = styles[node]?['text-combine-upright']?.toLowerCase();
        if (const {'all', 'digits', 'digits 2'}.contains(combine) &&
            digits.hasMatch(node.text)) {
          return add(node.text, combined: true);
        }
      }
      if (block) flush();
      for (final child in node.nodes) {
        if (!visit(child, depth + 1)) return false;
      }
      if (block) flush();
      return true;
    }

    if (!visit(body, 0) || cursor == 0 || cursor != index.end) return null;
    return VerticalTextPreview._(chapter, index, rows, mode == 'vertical-rl');
  }

  @override
  Future<reading.TextOffsetLocator?> show(
    BuildContext context,
    FlowReadingSession session,
  ) {
    return Navigator.of(context).push<reading.TextOffsetLocator>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _VerticalPreviewPage(layout: this),
      ),
    );
  }

  static double _height(_VerticalRun run, double size) {
    if (run.combined) return size;
    if (run.latinWidth case final width?) return width;
    if (run.ruby.isEmpty) return size;
    final base = run.base.characters.length * 2;
    final ruby = run.ruby.characters.length;
    return (base > ruby ? base : ruby) * size / 2;
  }

  // 混排段落只合并连续的 ASCII 字母和词内数字。注音和纵中横始终独立占格。
  Iterable<_VerticalRun> _mixedRuns(
    List<_VerticalRun> row,
    double extent,
    TextStyle style,
    Map<String, double> widths,
  ) sync* {
    final word = RegExp('[a-zA-Z0-9]');
    final letter = RegExp('[a-zA-Z]');
    bool part(_VerticalRun run) =>
        !run.combined && run.ruby.isEmpty && word.hasMatch(run.base);
    final painter = TextPainter(textDirection: TextDirection.ltr);
    try {
      for (int i = 0; i < row.length;) {
        if (!part(row[i])) {
          yield row[i++];
          continue;
        }
        final start = i++;
        while (i < row.length && part(row[i])) {
          i++;
        }
        if (i == start + 1) {
          yield row[start];
          continue;
        }
        final group = row.sublist(start, i);
        final text = group.map((r) => r.base).join();
        if (!letter.hasMatch(text)) {
          yield* group;
          continue;
        }
        final width = widths.putIfAbsent(text, () {
          painter.text = TextSpan(text: text, style: style);
          painter.layout();
          return painter.width;
        });
        // 单词超过整列时仍允许逐字换列，避免挤压成不可读的小字。
        if (width > extent || width <= 0) {
          yield* group;
          continue;
        }
        yield (
          base: text,
          ruby: '',
          start: row[start].start,
          combined: false,
          latinWidth: width,
        );
      }
    } finally {
      painter.dispose();
    }
  }

  Iterable<_VerticalColumn> _columns(double extent, TextStyle style) sync* {
    final letters = RegExp('[a-zA-Z]');
    final widths = <String, double>{};
    for (final source in _rows) {
      final hasLetters = source.any((run) => letters.hasMatch(run.base));
      if (hasLetters &&
          source.every(
            (run) =>
                !run.combined &&
                run.ruby.isEmpty &&
                run.base.codeUnitAt(0) < 128,
          )) {
        yield* _latinColumns(source, extent, style);
        continue;
      }
      final row = hasLetters
          ? _mixedRuns(source, extent, style, widths).toList()
          : source;
      for (int start = 0; start < row.length;) {
        int end = start;
        double used = 0;
        while (end < row.length) {
          final height = _height(row[end], style.fontSize!);
          if (used + height > extent) break;
          used += height;
          end++;
        }
        // 尽量不让句读、闭括号出现在列首，也不让开括号落在列尾。
        final limit = end;
        while (end > start &&
            end < row.length &&
            ('、。，．？！：；”」』）】》〉〕］｝﹜ーぁぃぅぇぉっゃゅょァィゥェォッャュョ'.contains(row[end].base) ||
                '“「『（【《〈〔［｛﹛'.contains(row[end - 1].base))) {
          end--;
        }
        if (end == start) end = limit;
        yield (runs: row.sublist(start, end), sideways: false);
        start = end;
        if (start < row.length && row[start].base == ' ') start++;
      }
    }
  }

  // 每个 ASCII 字符对应一个 run，包含不产生正文坐标的词间空格。
  // 用一次整行排版取得换行边界，超长单词由 Flutter 在字形之间换列。
  Iterable<_VerticalColumn> _latinColumns(
    List<_VerticalRun> row,
    double extent,
    TextStyle style,
  ) sync* {
    final text = row.map((run) => run.base).join();
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    );
    try {
      painter.layout(maxWidth: extent);
      for (int start = 0; start < row.length;) {
        final boundary = painter.getLineBoundary(TextPosition(offset: start));
        var end = boundary.end;
        if (end <= start) end = start + 1;
        if (row[end - 1].base == ' ') end--;
        yield (runs: row.sublist(start, end), sideways: true);
        start = end;
        if (start < row.length && row[start].base == ' ') start++;
      }
    } finally {
      painter.dispose();
    }
  }

  Widget buildColumns(
    ValueChanged<reading.TextRange> onHit, {
    bool paged = false,
    ValueChanged<reading.TextRange>? onStart,
    reading.TextRange? selection,
    int? selectionAnchor,
    double? fontSize,
    Color? Function(int, int)? highlight,
    VerticalBodyBuilder? bodyBuilder,
  }) => _VerticalViewport(
    fontSize: fontSize,
    highlight: highlight,
    bodyBuilder: bodyBuilder,
    key: ObjectKey(this),
    layout: this,
    onHit: onHit,
    onStart: onStart,
    selection: selection,
    selectionAnchor: selectionAnchor,
    paged: paged,
  );
}

class _VerticalPreviewPage extends StatefulWidget {
  const _VerticalPreviewPage({required this.layout});

  final VerticalTextPreview layout;

  @override
  State<_VerticalPreviewPage> createState() => _VerticalPreviewPageState();
}

class _VerticalPreviewPageState extends State<_VerticalPreviewPage> {
  bool _paged = false;
  reading.TextRange? _first;
  reading.TextRange? _range;
  (Size, EdgeInsets, TextScaler)? _geometry;

  void _clear() {
    _first = null;
    _range = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final geometry = (
      MediaQuery.sizeOf(context),
      MediaQuery.paddingOf(context),
      MediaQuery.textScalerOf(context),
    );
    if (_geometry != geometry) _clear();
    _geometry = geometry;
  }

  void _navigate(reading.TextRange range) {
    if (ModalRoute.of(context)?.isCurrent != true) return;
    Navigator.of(context).pop(
      reading.TextOffsetLocator(
        chapterIndex: widget.layout.chapter.index,
        chapterId: range.chapterKey,
        offset: 0,
        textRange: range,
      ),
    );
  }

  void _tap(reading.TextRange hit) {
    final first = _first;
    if (first == null) return _navigate(hit);
    // 按原文顺序合并两个完整命中范围，保留中间注音和端点的纵中横数字。
    setState(() {
      _range = widget.layout._index.range(
        first.start < hit.start ? first.start : hit.start,
        first.end > hit.end ? first.end : hit.end,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final range = _range;
    // 给关闭按钮留出空间。只缩放放不下的标签，保留按钮的点击高度。
    Widget selectionAction(String label, VoidCallback onPressed) {
      final width =
          MediaQuery.sizeOf(context).width -
          MediaQuery.paddingOf(context).horizontal -
          kToolbarHeight;
      return ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: (width / 2).clamp(0.0, double.infinity),
        ),
        child: TextButton(
          onPressed: onPressed,
          child: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        leading: const CloseButton(),
        title: Text(
          _first != null && range == null
              ? strings.verticalSelectEnd
              : widget.layout.chapter.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (_first == null)
            IconButton(
              tooltip: _paged ? strings.textScrollMode : strings.textPagedMode,
              icon: Icon(
                _paged ? Icons.view_column_outlined : Icons.menu_book_outlined,
              ),
              onPressed: () => setState(() => _paged = !_paged),
            )
          else ...[
            selectionAction(strings.cancel, () => setState(_clear)),
            if (range != null)
              selectionAction(strings.verticalGoToText, () => _navigate(range)),
          ],
        ],
      ),
      body: SafeArea(
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: (update) {
            // 分页按钮翻页时保留起点，避免确认已滑出视口的旧终点。
            if (_first != null && (update.scrollDelta ?? 0) != 0) {
              if (!_paged) {
                setState(_clear);
              } else if (_range != null) {
                setState(() => _range = null);
              }
            }
            return false;
          },
          child: widget.layout.buildColumns(
            _tap,
            paged: _paged,
            selection: range ?? _first,
            selectionAnchor: _first?.start,
            onStart: (hit) => setState(() {
              _first = hit;
              _range = null;
            }),
          ),
        ),
      ),
    );
  }
}

typedef VerticalBodyBuilder = Widget Function(
  List<int> starts,
  double pitch,
  Widget Function(int) columnAt,
);

class _VerticalViewport extends StatefulWidget {
  const _VerticalViewport({
    required super.key,
    required this.layout,
    required this.paged,
    required this.onHit,
    required this.onStart,
    required this.selection,
    required this.selectionAnchor,
    required this.fontSize,
    required this.highlight,
    required this.bodyBuilder,
  });

  final VerticalTextPreview layout;
  final bool paged;
  final ValueChanged<reading.TextRange> onHit;
  final ValueChanged<reading.TextRange>? onStart;
  final reading.TextRange? selection;
  final int? selectionAnchor;
  final double? fontSize;
  final Color? Function(int, int)? highlight;
  final VerticalBodyBuilder? bodyBuilder;

  @override
  State<_VerticalViewport> createState() => _VerticalViewportState();
}

class _VerticalViewportState extends State<_VerticalViewport> {
  final _scroll = _VerticalScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Color get _highlight =>
      Theme.of(context).colorScheme.primary.withValues(alpha: 0.25);

  Widget _cell(int start, int end, Widget child) {
    final selection = widget.selection;
    final selected =
        selection != null && start < selection.end && end > selection.start;
    final color = selected ? _highlight : widget.highlight?.call(start, end);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => widget.onHit(widget.layout._index.range(start, end)),
      onLongPress: widget.onStart == null
          ? null
          : () => widget.onStart!(widget.layout._index.range(start, end)),
      child: color == null ? child : ColoredBox(color: color, child: child),
    );
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: LayoutBuilder(
      builder: (context, box) {
        final size = MediaQuery.textScalerOf(context)
            .scale(widget.fontSize ?? 22)
            .clamp(widget.fontSize == null ? 18.0 : 14.0, 36.0);
        final style = DefaultTextStyle.of(context).style
            .copyWith(fontSize: size, height: 1);
        final bar = widget.paged ? kMinInteractiveDimension : 0.0;
        final extent = (box.maxHeight - bar - 24).clamp(6 * size, 256 * size);
        final columns = widget.layout._columns(extent, style).toList();
        final pitch = size * 1.95;
        final anchor = _scroll.reflow(columns, pitch, box.maxWidth);
        final key = ValueKey((extent, size, box.maxWidth, style));
        Widget columnAt(int i) {
          final column = columns[i];
          if (column.sideways) {
            return _latinText(
              column.runs.map((r) => r.base).join(),
              column.runs.first.start,
              style,
            );
          }
          final cells = <Widget>[];
          double y = 0;
          for (final run in column.runs) {
            final height = VerticalTextPreview._height(run, size);
            void strip(String text, double left, double em, int offset) {
              final glyphs = text.characters;
              var top = y + (height - glyphs.length * em) / 2;
              for (final c in glyphs) {
                final end = offset + c.length;
                cells.add(
                  Positioned(
                    left: left,
                    top: top,
                    width: em,
                    height: em,
                    child: _cell(offset, end, _glyph(c, em)),
                  ),
                );
                offset = end;
                top += em;
              }
            }

            if (run.latinWidth != null) {
              cells.add(
                Positioned(
                  left: 0,
                  top: y,
                  width: size,
                  height: height,
                  child: _latinText(run.base, run.start, style),
                ),
              );
            } else if (run.combined) {
              cells.add(
                Positioned(
                  left: 0,
                  top: y,
                  width: size,
                  height: size,
                  child: _cell(
                    run.start,
                    run.start + run.base.length,
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        run.base,
                        style: style,
                        textScaler: TextScaler.noScaling,
                      ),
                    ),
                  ),
                ),
              );
            } else if (run.base != ' ') {
              strip(run.base, 0, size, run.start);
              strip(
                run.ruby,
                size * 1.05,
                size / 2,
                run.start + run.base.length,
              );
            }
            y += height;
          }
          return Stack(children: cells);
        }

        final Widget view;
        if (widget.bodyBuilder case final builder?) {
          view = builder(
            [for (final c in columns) c.runs.first.start],
            pitch,
            columnAt,
          );
        } else if (widget.paged) {
          final perPage = ((box.maxWidth - 24) / pitch).floor().clamp(
            1,
            columns.length,
          );
          final count = (columns.length + perPage - 1) ~/ perPage;
          // 反向选取时范围左端是终点，翻页限制始终以长按的原文位置为准。
          final origin = widget.selectionAnchor ?? widget.selection?.start;
          view = _VerticalPages(
            key: key,
            reverse: widget.layout.rightToLeft,
            originPage: origin == null
                ? null
                : columns.lastIndexWhere((c) => c.runs.first.start <= origin) ~/
                      perPage,
            initialPage: anchor ~/ perPage,
            count: count,
            onChanged: (page) =>
                _scroll.rememberPage(page * perPage, page == count - 1),
            buildPage: (page) => Stack(
              children: [
                for (int slot = 0; slot < perPage; slot++)
                  if (page * perPage + slot < columns.length)
                    Positioned(
                      right: widget.layout.rightToLeft
                          ? 12 + slot * pitch
                          : null,
                      left: widget.layout.rightToLeft
                          ? null
                          : 12 + slot * pitch,
                      top: 12,
                      bottom: 12,
                      width: pitch,
                      child: columnAt(page * perPage + slot),
                    ),
              ],
            ),
          );
        } else {
          view = ListView.builder(
            key: key,
            controller: _scroll,
            physics: widget.selection == null
                ? null
                : const _SelectionScrollPhysics(),
            scrollDirection: Axis.horizontal,
            reverse: widget.layout.rightToLeft,
            padding: const EdgeInsets.all(12),
            itemExtent: pitch,
            itemCount: columns.length,
            itemBuilder: (context, i) => columnAt(i),
          );
        }
        final minHeight = 6 * size + 24 + bar;
        return box.maxHeight >= minHeight
            ? view
            : SingleChildScrollView(
                physics: widget.selection == null
                    ? null
                    : const _SelectionScrollPhysics(),
                child: SizedBox(height: minHeight, child: view),
              );
      },
    ),
  );

  Widget _latinText(String text, int start, TextStyle style) {
    final selection = widget.selection;
    var span = TextSpan(text: text, style: style);
    if (selection != null || widget.highlight != null) {
      // 英文空格不计入原文坐标。连续同色字形合并绘制，保留字距。
      final parts = <TextSpan>[];
      var cursor = start;
      int from = 0;
      Color? color;
      void flush(int end) {
        if (from == end) return;
        parts.add(
          TextSpan(
            text: text.substring(from, end),
            style: color == null ? null : TextStyle(backgroundColor: color),
          ),
        );
        from = end;
      }

      for (int i = 0; i < text.length; i++) {
        if (text[i] == ' ') continue;
        final next =
            selection != null &&
                cursor >= selection.start &&
                cursor < selection.end
            ? _highlight
            : widget.highlight?.call(cursor, cursor + 1);
        if (next != color) {
          flush(i);
          color = next;
        }
        cursor++;
      }
      flush(text.length);
      span = TextSpan(style: style, children: parts);
    }
    void hit(Offset point, ValueChanged<reading.TextRange> callback) {
      // 旋转和缩放已由命中测试逆变换，空格不产生坐标。
      final painter = TextPainter(text: span, textDirection: TextDirection.ltr);
      try {
        painter.layout();
        final glyph = painter.getClosestGlyphForOffset(point);
        if (glyph == null ||
            !glyph.graphemeClusterLayoutBounds.contains(point)) {
          return;
        }
        final i = glyph.graphemeClusterCodeUnitRange.start;
        if (text[i] == ' ') return;
        final at = start + FlowTextIndex.normalize(text.substring(0, i)).length;
        callback(widget.layout._index.range(at, at + 1));
      } finally {
        painter.dispose();
      }
    }

    return Align(
      alignment: Alignment.topLeft,
      child: RotatedBox(
        quarterTurns: 1,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) => hit(details.localPosition, widget.onHit),
            onLongPressStart: widget.onStart == null
                ? null
                : (details) => hit(details.localPosition, widget.onStart!),
            child: RichText(
              text: span,
              softWrap: false,
              textDirection: TextDirection.ltr,
            ),
          ),
        ),
      ),
    );
  }

  Widget _glyph(String c, double em) {
    const forms = {
      '“': '﹃',
      '”': '﹄',
      '「': '﹁',
      '」': '﹂',
      '『': '﹃',
      '』': '﹄',
      '（': '︵',
      '）': '︶',
      '【': '︻',
      '】': '︼',
      '《': '︽',
      '》': '︾',
      '〈': '︿',
      '〉': '﹀',
      '〔': '︹',
      '〕': '︺',
      '［': '﹇',
      '］': '﹈',
      '｛': '︷',
      '｝': '︸',
      '﹛': '︷',
      '﹜': '︸',
    };
    final offset = '、。，．'.contains(c)
        ? const Offset(.55, -.55)
        : 'ぁぃぅぇぉっゃゅょァィゥェォッャュョ'.contains(c)
        ? const Offset(.08, -.08)
        : Offset.zero;
    return ClipRect(
      child: FractionalTranslation(
        translation: offset,
        child: RotatedBox(
          quarterTurns: 'ー…—―'.contains(c) || c.codeUnitAt(0) < 128 ? 1 : 0,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              forms[c] ?? c,
              textScaler: TextScaler.noScaling,
              style: TextStyle(fontSize: em, height: 1),
            ),
          ),
        ),
      ),
    );
  }
}

// 每次重新分列都按原文位置选页，预览内的页码不写入正文进度或 PageStorage。
class _VerticalPages extends StatefulWidget {
  const _VerticalPages({
    required super.key,
    required this.originPage,
    required this.reverse,
    required this.initialPage,
    required this.count,
    required this.onChanged,
    required this.buildPage,
  });

  final int? originPage;
  final bool reverse;
  final int initialPage;
  final int count;
  final ValueChanged<int> onChanged;
  final Widget Function(int page) buildPage;

  @override
  State<_VerticalPages> createState() => _VerticalPagesState();
}

class _VerticalPagesState extends State<_VerticalPages> {
  late int _page = widget.initialPage;
  late final _controller = PageController(initialPage: _page, keepPage: false);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  VoidCallback? _turnTo(int target) {
    final origin = widget.originPage;
    if (target < 0 || target >= widget.count) return null;
    if (origin != null && (target - origin).abs() > 1) return null;
    return () => _controller.jumpToPage(target);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Column(
      children: [
        Expanded(
          child: PageView.builder(
            controller: _controller,
            physics: widget.originPage != null
                ? const NeverScrollableScrollPhysics()
                : null,
            reverse: widget.reverse,
            itemCount: widget.count,
            itemBuilder: (_, i) => widget.buildPage(i),
            onPageChanged: (page) {
              setState(() => _page = page);
              widget.onChanged(page);
            },
          ),
        ),
        SizedBox(
          height: kMinInteractiveDimension,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              textDirection: widget.reverse
                  ? TextDirection.ltr
                  : TextDirection.rtl,
              children: [
                IconButton(
                  tooltip: strings.nextPage,
                  onPressed: _turnTo(_page + 1),
                  icon: Icon(
                    widget.reverse ? Icons.chevron_left : Icons.chevron_right,
                  ),
                ),
                Text(strings.pageOfTotal(_page + 1, widget.count)),
                IconButton(
                  tooltip: strings.previousPage,
                  onPressed: _turnTo(_page - 1),
                  icon: Icon(
                    widget.reverse ? Icons.chevron_right : Icons.chevron_left,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// 选取时只锁定用户滚动。切换隐式滚动会让 iOS 重建无障碍容器，取消后文字可能无法再次命中。
class _SelectionScrollPhysics extends ScrollPhysics {
  const _SelectionScrollPhysics({super.parent});

  @override
  _SelectionScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      _SelectionScrollPhysics(parent: buildParent(ancestor));

  @override
  bool get allowUserScrolling => false;
}

// 列宽或每列字数变化时重建列表。只在滚动时更新原文锚点，避免反复重排向前漂移。
class _VerticalScrollController extends ScrollController {
  _VerticalScrollController() : super(keepScrollOffset: false) {
    addListener(_rememberAnchor);
  }

  int _anchor = 0;
  bool _atEnd = false;
  late List<_VerticalColumn> _columns;
  late double _pitch;
  double _start = 0;

  @override
  double get initialScrollOffset => _start;

  int reflow(List<_VerticalColumn> columns, double pitch, double width) {
    _columns = columns;
    _pitch = pitch;
    final last = (columns.length * pitch + 24 - width).clamp(
      0.0,
      double.infinity,
    );
    final column = columns
        .lastIndexWhere((column) => column.runs.first.start <= _anchor)
        .clamp(0, columns.length - 1);
    _start = _atEnd ? last : (column * pitch).clamp(0.0, last);
    return _atEnd ? columns.length - 1 : column;
  }

  void rememberPage(int column, bool atEnd) {
    _anchor = _columns[column].runs.first.start;
    _atEnd = atEnd;
  }

  void _rememberAnchor() {
    if (positions.length == 1 && position.hasContentDimensions) {
      final column = (offset / _pitch).round().clamp(0, _columns.length - 1);
      _anchor = _columns[column].runs.first.start;
      _atEnd = offset > 0 && offset >= position.maxScrollExtent;
    }
  }
}
