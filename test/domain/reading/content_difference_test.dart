import 'package:fbooks/domain/reading/content_difference.dart';
import 'package:flutter_test/flutter_test.dart';

ContentChapter chapter(String text, {int index = 0, String? key}) =>
    ContentChapter(index: index, text: text, sourceKey: key);

void main() {
  test('前言增删不使未修改段落失效，范围跨新增内容则待确认', () {
    const old = 'Opening.\nAn unchanged paragraph.\nEnding.';
    const updated = 'New preface.\nOpening.\nAn unchanged paragraph.\nEnding.';
    final diff = ChapterContentDifference(chapter(old), chapter(updated));
    final start = old.indexOf('unchanged');
    expect(diff.mapRange(start, start + 9), (
      start: start + 13,
      end: start + 22,
    ));
    final reverse = ChapterContentDifference(chapter(updated), chapter(old));
    expect(reverse.mapRange(0, 11), isNull);
    final inserted = ChapterContentDifference(chapter('abc'), chapter('abXc'));
    expect(inserted.mapRange(0, 3), isNull);
    expect(inserted.mapRange(0, 2), (start: 0, end: 2));
  });

  test('段内增删保留唯一未修改范围，修改选文不能恢复', () {
    final diff = ChapterContentDifference(
      chapter('unique target remains'),
      chapter('new unique target stays'),
    );
    expect(diff.mapRange(0, 13), (start: 4, end: 17));
    expect(diff.mapRange(14, 21), isNull);
  });

  test('重复字符的多条最优路径不能绑定首个候选', () {
    final inserted = ChapterContentDifference(chapter('aba'), chapter('aaba'));
    expect(inserted.mapRange(0, 1), isNull);
    expect(inserted.mapRange(1, 3), (start: 2, end: 4));
    final deleted = ChapterContentDifference(chapter('aaba'), chapter('aba'));
    expect(deleted.mapRange(0, 1), isNull);
    expect(deleted.mapRange(1, 2), isNull);
    expect(deleted.mapRange(2, 4), (start: 1, end: 3));
  });

  test('不能跨新增重复段落拼接字符最长匹配来消歧', () {
    final difference = ChapterContentDifference(
      chapter('First target phrase.\nSecond target phrase.\n'),
      chapter(
        'First changed phrase.\nSecond target phrase.\nSecond target phrase.\n',
      ),
    );
    expect(difference.mapRange(21, 34), isNull);
    expect(difference.mapRange(6, 12), isNull);
  });

  test('重复段落在两侧唯一上下文间保持；新增重复段落不猜归属', () {
    final stable = ChapterContentDifference(
      chapter('Left\nrepeat\nrepeat\nRight\n'),
      chapter('Preface\nLeft\nrepeat\nrepeat\nRight\n'),
    );
    expect(stable.mapRange(5, 11), (start: 13, end: 19));
    final ambiguous = ChapterContentDifference(
      chapter('Left\nrepeat\nrepeat\nRight\n'),
      chapter('Left\nrepeat\nrepeat\nrepeat\nRight\n'),
    );
    expect(ambiguous.mapRange(5, 11), isNull);
  });

  test('段落重排仅恢复唯一完整段，不推断交叉锚点间重复文字', () {
    final diff = ChapterContentDifference(
      chapter('Alpha\nrepeat\nBeta\nrepeat\n'),
      chapter('Beta\nrepeat\nAlpha\nrepeat\n'),
    );
    expect(diff.mapRange(0, 5), (start: 12, end: 17));
    expect(diff.mapRange(6, 12), isNull);
  });

  test('原始空白语义变化不能按规范字符串相同自动恢复', () {
    final diff = ChapterContentDifference(
      chapter('some word'),
      chapter('someword'),
    );
    expect(diff.mapRange(0, 9), isNull);
    expect(diff.mapRange(5, 9), (start: 4, end: 8));
  });

  test('UTF-16 代理对端点不可截断', () {
    final diff = ChapterContentDifference(chapter('😀甲乙'), chapter('序😀甲乙'));
    expect(diff.mapRange(0, 2), (start: 1, end: 3));
    expect(diff.mapRange(1, 2), isNull);
    expect(diff.mapRange(0, 1), isNull);
  });

  test('计算预算耗尽保留已证明的段落，其余待确认', () {
    final diff = ChapterContentDifference(
      chapter('Keep this paragraph\nabcdef'),
      chapter('Keep this paragraph\nuvwxyz'),
      maxCells: 4,
    );
    expect(diff.budgetExceeded, isTrue);
    expect(diff.mapRange(0, 4), (start: 0, end: 4));
    expect(diff.mapRange(20, 23), isNull);
  });

  test('取消不返回部分计算结果', () {
    var checks = 0;
    expect(
      () => ChapterContentDifference(
        chapter('abcdefgh'),
        chapter('abXdefgh'),
        isCancelled: () => ++checks > 4,
      ),
      throwsA(isA<ContentDifferenceCancelled>()),
    );
  });

  test('章节改名重排以唯一内容对应，旧文件名不能反向覆盖', () {
    final book = correspondence(
      originals: [
        chapter('First', key: 'a'),
        chapter('Second', index: 1, key: 'b'),
      ],
      targets: [
        chapter('Second', key: 'a'),
        chapter('First', index: 1, key: 'b'),
      ],
    );
    expect(book.targetFor(0)?.index, 1);
    expect(book.targetFor(1)?.index, 0);
  });

  test('改名且内容变化可用唯一完整段落对应；多个章节候选则待确认', () {
    final book = correspondence(
      originals: [chapter('Stable paragraph\nOld sentence', key: 'old.xhtml')],
      targets: [
        chapter(
          'Preface\nStable paragraph\nNew sentence',
          index: 2,
          key: 'new.xhtml',
        ),
      ],
    );
    expect(book.targetFor(0)?.index, 2);
    final ambiguous = correspondence(
      originals: [chapter('One\nTwo\n')],
      targets: [chapter('One\nOther\n'), chapter('Two\nAnother\n', index: 1)],
    );
    expect(ambiguous.targetFor(0), isNull);
  });

  test('相同标题和旧序号不构成对应证明，重复内容不选首章', () {
    final book = correspondence(
      originals: [chapter('repeat'), chapter('repeat', index: 1)],
      targets: [chapter('repeat'), chapter('repeat', index: 1)],
    );
    expect(book.targetFor(0), isNull);
    expect(book.targetFor(1), isNull);
  });

  test('小字符集穷举全部最优对齐，自动范围必须在每条路径完全一致', () {
    final words = <String>[''];
    for (var size = 1; size <= 4; size++) {
      for (var bits = 0; bits < 1 << size; bits++) {
        words.add(
          List.generate(size, (i) => bits & (1 << i) == 0 ? 'a' : 'b').join(),
        );
      }
    }
    for (final old in words) {
      for (final updated in words) {
        if (old == updated) continue;
        final alignments = _alignments(old, updated);
        final diff = ChapterContentDifference(chapter(old), chapter(updated));
        for (var start = 0; start < old.length; start++) {
          final possible = alignments.map((a) => a[start]).toSet();
          final expected = possible.length == 1 && possible.single != null
              ? (start: possible.single!, end: possible.single! + 1)
              : null;
          expect(
            diff.mapRange(start, start + 1),
            expected,
            reason: '$old -> $updated at $start',
          );
        }
      }
    }
  });
}

/// 仅用于小样本的独立穷举参照，不复用生产动态规划。
List<Map<int, int>> _alignments(String old, String updated) {
  final all = <Map<int, int>>[];
  void walk(int i, int j, Map<int, int> pairs) {
    if (i == old.length || j == updated.length) {
      all.add({...pairs});
      return;
    }
    if (old[i] == updated[j]) walk(i + 1, j + 1, {...pairs, i: j});
    walk(i + 1, j, pairs);
    walk(i, j + 1, pairs);
  }

  walk(0, 0, {});
  final length = all.fold<int>(0, (n, a) => n > a.length ? n : a.length);
  return all.where((a) => a.length == length).toList();
}

ContentChapterCorrespondence correspondence({
  required List<ContentChapter> originals,
  required List<ContentChapter> targets,
}) {
  ContentChapterIdentity identity(ContentChapter c) => ContentChapterIdentity(
    index: c.index,
    contentIdentity: c.text,
    sourceKey: c.sourceKey,
    paragraphIdentities: [
      for (final p in c.text.split('\n'))
        if (p.trim().isNotEmpty) p,
    ],
  );
  return ContentChapterCorrespondence(
    originals: originals.map(identity),
    targets: targets.map(identity),
  );
}
