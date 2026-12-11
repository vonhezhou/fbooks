import 'dart:typed_data';

/// 固定原件的一章／一页；坐标为未经空白归一化的 UTF-16 半开范围。
class ContentChapter {
  const ContentChapter({
    required this.index,
    required this.text,
    this.sourceKey,
    this.title = '',
  });
  final int index;
  final String text;
  final String? sourceKey;
  final String title;
}

class UnchangedContentSpan {
  const UnchangedContentSpan(
    this.oldStart,
    this.newStart,
    this.length, {
    this.structural = true,
  });
  final int oldStart;
  final int newStart;
  final int length;
  final bool structural;
}

class ContentDifferenceCancelled implements Exception {
  const ContentDifferenceCancelled();
}

/// 每个章节对只计算一次；范围只有在全部字符的对应唯一且连续时才恢复。
class ChapterContentDifference {
  ChapterContentDifference(
    ContentChapter original,
    ContentChapter target, {
    int maxCells = 1000000,
    bool Function()? isCancelled,
  }) : _originalLength = original.text.length,
       _targetLength = target.text.length,
       _oldSplitSurrogates = _splitSurrogates(original.text),
       _newSplitSurrogates = _splitSurrogates(target.text) {
    if (maxCells < 1) throw ArgumentError.value(maxCells);
    void check() {
      if (isCancelled?.call() == true) {
        throw const ContentDifferenceCancelled();
      }
    }

    check();
    final oldText = original.text;
    final newText = target.text;
    if (oldText == newText) {
      _spans.add(UnchangedContentSpan(0, 0, oldText.length));
      return;
    }
    var remainingCells = maxCells;
    void compare(int oldFrom, int oldTo, int newFrom, int newTo) {
      check();
      final n = oldTo - oldFrom;
      final m = newTo - newFrom;
      if (n == 0 || m == 0) return;
      if (oldText.substring(oldFrom, oldTo) ==
          newText.substring(newFrom, newTo)) {
        _append(oldFrom, newFrom, n);
        return;
      }
      // 字符级最长匹配不能跨越未确定的段落对应，否则可能借用新增重复段落
      // 拼出更长匹配，把原批注静默挂到另一段。多段歧义只保留待确认。
      int paragraphCount(String text, int from, int to) => text
          .substring(from, to)
          .split('\n')
          .where((p) => p.trim().isNotEmpty)
          .length;
      if (paragraphCount(oldText, oldFrom, oldTo) != 1 ||
          paragraphCount(newText, newFrom, newTo) != 1) {
        return;
      }
      final cells = (n + 1) * (m + 1);
      if (cells > remainingCells) {
        budgetExceeded = true;
        return;
      }
      remainingCells -= cells;
      final width = m + 1;
      final forward = Uint32List((n + 1) * width);
      final reverse = Uint32List((n + 1) * width);
      for (var i = 0; i < n; i++) {
        check();
        for (var j = 0; j < m; j++) {
          final above = forward[i * width + j + 1];
          final left = forward[(i + 1) * width + j];
          forward[(i + 1) * width + j + 1] =
              oldText.codeUnitAt(oldFrom + i) == newText.codeUnitAt(newFrom + j)
              ? forward[i * width + j] + 1
              : (above > left ? above : left);
        }
      }
      for (var i = n - 1; i >= 0; i--) {
        check();
        for (var j = m - 1; j >= 0; j--) {
          final below = reverse[(i + 1) * width + j];
          final right = reverse[i * width + j + 1];
          reverse[i * width + j] =
              oldText.codeUnitAt(oldFrom + i) == newText.codeUnitAt(newFrom + j)
              ? reverse[(i + 1) * width + j + 1] + 1
              : (below > right ? below : right);
        }
      }
      final optimum = forward.last;
      for (var i = 0; i < n; i++) {
        check();
        var candidate = -1;
        var ambiguous = false;
        for (var j = 0; j <= m; j++) {
          // 某条最优路径可删除该字符，即便另一路匹配唯一也不能自动恢复。
          if (forward[i * width + j] + reverse[(i + 1) * width + j] ==
              optimum) {
            ambiguous = true;
            break;
          }
          if (j < m &&
              oldText.codeUnitAt(oldFrom + i) ==
                  newText.codeUnitAt(newFrom + j) &&
              forward[i * width + j] + 1 + reverse[(i + 1) * width + j + 1] ==
                  optimum) {
            if (candidate != -1) {
              ambiguous = true;
              break;
            }
            candidate = j;
          }
        }
        if (!ambiguous && candidate >= 0) {
          _append(oldFrom + i, newFrom + candidate, 1, structural: false);
        }
      }
    }

    // 先用唯一完整段落固定结构；重复段落只能在两侧上下文约束下处理。
    final oldParagraphs = _paragraphs(oldText);
    final newParagraphs = _paragraphs(newText);
    final anchors = <(int, int, int)>[];
    for (final entry in oldParagraphs.entries) {
      check();
      final targets = newParagraphs[entry.key];
      if (entry.value.length == 1 && targets?.length == 1) {
        anchors.add((entry.value.single, targets!.single, entry.key.length));
      }
    }
    anchors.sort((a, b) => a.$1.compareTo(b.$1));
    final ordered = anchors.indexed.every(
      (entry) => entry.$1 == 0 || anchors[entry.$1 - 1].$2 < entry.$2.$2,
    );
    if (!ordered) {
      // 唯一完整段落可跨序移动；不从交叉的锚点推断中间重复文字的归属。
      for (final a in anchors) {
        _append(a.$1, a.$2, a.$3);
      }
    } else {
      var oldFrom = 0;
      var newFrom = 0;
      for (final a in [...anchors, (oldText.length, newText.length, 0)]) {
        compare(oldFrom, a.$1, newFrom, a.$2);
        if (a.$3 > 0) _append(a.$1, a.$2, a.$3);
        oldFrom = a.$1 + a.$3;
        newFrom = a.$2 + a.$3;
      }
    }
  }

  // 计算后只留稀疏映射与边界，不把已处理章节的完整正文长期留在批量计划中。
  final int _originalLength;
  final int _targetLength;
  final Set<int> _oldSplitSurrogates;
  final Set<int> _newSplitSurrogates;
  final _spans = <UnchangedContentSpan>[];
  bool budgetExceeded = false;
  List<UnchangedContentSpan> get spans => List.unmodifiable(_spans);

  /// 只供新旧对照展示；这段上下文不是已经确认的目标范围。
  ({int start, int end}) reviewContext(int start, int end) {
    var from = 0;
    var to = _targetLength;
    for (final span in _spans) {
      if (span.oldStart + span.length <= start) {
        from = span.newStart + span.length;
      } else if (span.oldStart >= end) {
        to = span.newStart;
        break;
      }
    }
    return from <= to ? (start: from, end: to) : (start: 0, end: _targetLength);
  }

  bool hasStructuralRange(int start, int end) => _spans.any(
    (span) =>
        span.structural &&
        span.oldStart <= start &&
        span.oldStart + span.length >= end,
  );

  void _append(
    int oldStart,
    int newStart,
    int length, {
    bool structural = true,
  }) {
    if (length == 0) return;
    if (_spans.isNotEmpty) {
      final previous = _spans.last;
      if (previous.oldStart + previous.length == oldStart &&
          previous.newStart + previous.length == newStart &&
          previous.structural == structural) {
        _spans[_spans.length - 1] = UnchangedContentSpan(
          previous.oldStart,
          previous.newStart,
          previous.length + length,
          structural: structural,
        );
        return;
      }
    }
    _spans.add(
      UnchangedContentSpan(oldStart, newStart, length, structural: structural),
    );
  }

  ({int start, int end})? mapRange(int start, int end) {
    if (start < 0 || end <= start || end > _originalLength) return null;
    if (_oldSplitSurrogates.contains(start) ||
        _oldSplitSurrogates.contains(end)) {
      return null;
    }
    var low = 0;
    var high = _spans.length;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (_spans[mid].oldStart <= start) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    if (low == 0) return null;
    final span = _spans[low - 1];
    if (end > span.oldStart + span.length) return null;
    final from = span.newStart + start - span.oldStart;
    final to = from + end - start;
    if (_newSplitSurrogates.contains(from) ||
        _newSplitSurrogates.contains(to)) {
      return null;
    }
    return (start: from, end: to);
  }
}

/// 标题与旧序号只用于展示，不单独作为章节身份。
class ContentChapterIdentity {
  ContentChapterIdentity({
    required this.index,
    required this.contentIdentity,
    required Iterable<String> paragraphIdentities,
    this.sourceKey,
  }) : paragraphIdentities = Set.unmodifiable(paragraphIdentities);
  final int index;
  final String contentIdentity;
  final String? sourceKey;
  final Set<String> paragraphIdentities;
}

/// 只持有章节摘要与段落身份；正文可由外层逐章读取并及时释放。
class ContentChapterCorrespondence {
  ContentChapterCorrespondence({
    required Iterable<ContentChapterIdentity> originals,
    required Iterable<ContentChapterIdentity> targets,
  }) : originals = List.unmodifiable(originals),
       targets = List.unmodifiable(targets) {
    if (this.originals.map((c) => c.index).toSet().length !=
            this.originals.length ||
        this.targets.map((c) => c.index).toSet().length !=
            this.targets.length) {
      throw ArgumentError('Duplicate chapter indices');
    }
    void match(String? Function(ContentChapterIdentity) identity) {
      Map<String, List<ContentChapterIdentity>> group(
        List<ContentChapterIdentity> chapters,
      ) {
        final result = <String, List<ContentChapterIdentity>>{};
        for (final c in chapters) {
          final key = identity(c);
          if (key != null && key.isNotEmpty) {
            result.putIfAbsent(key, () => []).add(c);
          }
        }
        return result;
      }

      final oldGroups = group(this.originals);
      final newGroups = group(this.targets);
      for (final entry in oldGroups.entries) {
        final candidates = newGroups[entry.key];
        if (entry.value.length != 1 || candidates?.length != 1) continue;
        final from = entry.value.single;
        final to = candidates!.single;
        if (!_pairs.containsKey(from.index) &&
            !_pairs.values.any((c) => c.index == to.index)) {
          _pairs[from.index] = to;
        }
      }
    }

    // 内容不变的改名／重排先确定，不能再被旧文件名反向覆盖。
    match((c) => c.contentIdentity);
    match((c) => c.sourceKey);
    if (this.originals.length == 1 && this.targets.length == 1) {
      _pairs[this.originals.single.index] = this.targets.single;
    }

    // 改名且内容变化时，要求共享完整段落的候选在两个方向均唯一。
    Map<String, Set<int>> paragraphOwners(
      List<ContentChapterIdentity> chapters,
    ) {
      final owners = <String, Set<int>>{};
      for (final c in chapters) {
        for (final p in c.paragraphIdentities) {
          owners.putIfAbsent(p, () => {}).add(c.index);
        }
      }
      return owners;
    }

    final oldOwners = paragraphOwners(this.originals);
    final newOwners = paragraphOwners(this.targets);
    final candidates = <int, Set<int>>{};
    final reverse = <int, Set<int>>{};
    for (final entry in oldOwners.entries) {
      final other = newOwners[entry.key];
      if (entry.value.length != 1 || other?.length != 1) continue;
      final from = entry.value.single;
      final to = other!.single;
      candidates.putIfAbsent(from, () => {}).add(to);
      reverse.putIfAbsent(to, () => {}).add(from);
    }
    for (final entry in candidates.entries) {
      if (entry.value.length != 1 || _pairs.containsKey(entry.key)) continue;
      final to = entry.value.single;
      if (reverse[to]!.length == 1 &&
          !_pairs.values.any((c) => c.index == to)) {
        _pairs[entry.key] = this.targets.singleWhere((c) => c.index == to);
      }
    }
  }

  final List<ContentChapterIdentity> originals;
  final List<ContentChapterIdentity> targets;
  final _pairs = <int, ContentChapterIdentity>{};
  ContentChapterIdentity? targetFor(int oldIndex) => _pairs[oldIndex];
}

bool _boundary(String text, int at) =>
    at == 0 ||
    at == text.length ||
    !(text.codeUnitAt(at - 1) >= 0xd800 &&
        text.codeUnitAt(at - 1) <= 0xdbff &&
        text.codeUnitAt(at) >= 0xdc00 &&
        text.codeUnitAt(at) <= 0xdfff);

Set<int> _splitSurrogates(String text) => {
  for (var i = 1; i < text.length; i++)
    if (!_boundary(text, i)) i,
};

Map<String, List<int>> _paragraphs(String text) {
  final result = <String, List<int>>{};
  var from = 0;
  while (from < text.length) {
    final newline = text.indexOf('\n', from);
    final end = newline < 0 ? text.length : newline + 1;
    final paragraph = text.substring(from, end);
    if (paragraph.trim().isNotEmpty) {
      result.putIfAbsent(paragraph, () => []).add(from);
    }
    from = end;
  }
  return result;
}
