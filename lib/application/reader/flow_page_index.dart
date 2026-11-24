import 'dart:math' as math;

/// 全书页码由章节估算和当前排版配置下的实测页数共同组成。
class FlowPageIndex {
  FlowPageIndex({
    required this.characterCounts,
    required this.charactersPerPage,
  });

  final List<int> characterCounts;
  final double charactersPerPage;
  final _measured = <int, int>{};
  final _windowEstimates = <int, int>{};
  double? _cachedDensity;

  bool get isEstimated => _measured.length < characterCounts.length;

  double get _estimatedDensity {
    final cached = _cachedDensity;
    if (cached != null) return cached;
    var characters = 0;
    var pages = 0;
    for (final entry in _measured.entries) {
      // 短章中的标题、留白和不足一页的正文不适合校准全书密度。
      if (entry.value >= 3 && characterCounts[entry.key] > 0) {
        characters += characterCounts[entry.key];
        pages += entry.value;
      }
    }
    return _cachedDensity = pages == 0 ? charactersPerPage : characters / pages;
  }

  // 章节字符量决定全书权重，字号和窗口变化不会改变章节间的权重。
  double progression(int chapter, double chapterProgression) {
    if (characterCounts.isEmpty) return 0;
    final index = chapter.clamp(0, characterCounts.length - 1);
    final weights = characterCounts.map((count) => math.max(1, count)).toList();
    final total = weights.fold(0, (sum, count) => sum + count);
    final preceding = weights.take(index).fold(0, (sum, count) => sum + count);
    return ((preceding + weights[index] * chapterProgression.clamp(0.0, 1.0)) /
            total)
        .clamp(0.0, 1.0);
  }

  ({int chapter, double progression}) locateProgression(double progression) {
    if (characterCounts.isEmpty) return (chapter: 0, progression: 0);
    final weights = characterCounts.map((count) => math.max(1, count)).toList();
    final total = weights.fold(0, (sum, count) => sum + count);
    var offset = progression.clamp(0.0, 1.0) * total;
    for (var chapter = 0; chapter < weights.length; chapter++) {
      if (offset < weights[chapter] || chapter == weights.length - 1) {
        return (
          chapter: chapter,
          progression: (offset / weights[chapter]).clamp(0.0, 1.0),
        );
      }
      offset -= weights[chapter];
    }
    return (chapter: 0, progression: 0);
  }

  int pageCount(int chapter) =>
      _measured[chapter] ??
      _windowEstimates[chapter] ??
      math.max(1, (characterCounts[chapter] / _estimatedDensity).ceil());

  int get totalPages => List.generate(
    characterCounts.length,
    pageCount,
  ).fold(0, (total, count) => total + count);

  int firstPage(int chapter) {
    var offset = 0;
    for (var index = 0; index < chapter; index++) {
      offset += pageCount(index);
    }
    return offset;
  }

  bool update(int chapter, int count, {bool estimated = false}) {
    if (estimated) {
      if (_measured.containsKey(chapter) ||
          _windowEstimates[chapter] == count) {
        return false;
      }
      _windowEstimates[chapter] = math.max(1, count);
      return true;
    }
    _windowEstimates.remove(chapter);
    if (_measured[chapter] == count) return false;
    _measured[chapter] = math.max(1, count);
    _cachedDensity = null;
    return true;
  }

  ({int chapter, int page}) locate(int bookPage) {
    var page = bookPage.clamp(0, math.max(0, totalPages - 1)).toInt();
    for (var chapter = 0; chapter < characterCounts.length; chapter++) {
      final count = pageCount(chapter);
      if (page < count) return (chapter: chapter, page: page);
      page -= count;
    }
    return (chapter: 0, page: 0);
  }
}
