import 'package:fbooks/domain/reading/epub_cfi.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('标准文本点保留包路径、ID、间接引用及 UTF-16 数值', () {
    const raw = 'epubcfi(/6/4[chapter]!/4/2[p]/1:7)';
    final cfi = EpubCfi.parse(raw);
    expect(cfi.isRange, isFalse);
    expect(cfi.parent.segments, hasLength(2));
    expect(cfi.parent.segments.first.steps.last.assertion!.values, ['chapter']);
    expect(cfi.parent.segments.last.offset, 7);
    expect(cfi.toString(), raw);
  });

  test('转义字符不会被误认为范围分隔符或断言结束', () {
    const raw =
        r'epubcfi(/6/2[a^,b^]c^^d]!/4/2[x^(y^)z^;k^=v]/1:2[before^,x,after^]y;s=b])';
    final cfi = EpubCfi.parse(raw);
    expect(
      cfi.parent.segments.first.steps.last.assertion!.values.single,
      'a,b]c^d',
    );
    expect(cfi.parent.segments.last.assertion!.values, ['before,x', 'after]y']);
    expect(cfi.parent.segments.last.assertion!.parameters['s'], ['b']);
    expect(cfi.toString(), raw);
  });

  test('范围子路径与公共文本节点路径组合，不丢失偏移', () {
    final cfi = EpubCfi.parse('epubcfi(/6/2!/4/2/1,:2,:9)');
    expect(cfi.startPath.toString(), '/6/2!/4/2/1:2');
    expect(cfi.endPath.toString(), '/6/2!/4/2/1:9');
    expect(cfi.startPath.compareTo(cfi.endPath), lessThan(0));
  });

  test('跨节点与跨文档路径范围保持各自间接引用', () {
    final cfi = EpubCfi.parse(
      'epubcfi(/6,/2[first]!/4/2/1:1,/4[second]!/4/6/1:3)',
    );
    expect(cfi.startPath.toString(), '/6/2[first]!/4/2/1:1');
    expect(cfi.endPath.toString(), '/6/4[second]!/4/6/1:3');
  });

  test('空起点和虚拟元素步骤按协议保留，映射层再声明可否无损', () {
    final cfi = EpubCfi.parse('epubcfi(/6/2!/4/2,,/2/1:3)');
    expect(cfi.startPath.toString(), '/6/2!/4/2');
    expect(
      EpubCfi.parse('epubcfi(/6/2!/4/0)').toString(),
      'epubcfi(/6/2!/4/0)',
    );
  });

  test('排序忽略断言，隐式文本偏移等同零', () {
    final a = EpubCfi.parse('epubcfi(/6/2[a]!/4/2/1)');
    final b = EpubCfi.parse('epubcfi(/6/2[b]!/4/2/1:0[;s=b])');
    expect(a.startPath.compareTo(b.startPath), 0);
    final later = EpubCfi.parse('epubcfi(/6/2!/4/2/1:1)');
    expect(a.startPath.compareTo(later.startPath), lessThan(0));
  });

  for (final raw in [
    '',
    'epubcfi()',
    'epubcfi(/06/2)',
    'epubcfi(/6/-2)',
    'epubcfi(/6/2!/4/1:)',
    'epubcfi(/6/2!())',
    'epubcfi(/6/2!)',
    'epubcfi(/6/2[]!/4/1:0)',
    'epubcfi(/6/2[a^q]!/4/1:0)',
    'epubcfi(/6/2!/4/1:0[;s=x])',
    'epubcfi(/6/2!/4/1:0[;s=a;s=b])',
    'epubcfi(/6/2!/4/1,:9,:2)',
    'epubcfi(/6/2!/4/1,:0[;s=a],:2)',
    'epubcfi(/6/2!/4/1:0,:1,:2)',
    'epubcfi(/6/2!/4/1:0)extra',
  ]) {
    test('拒绝损坏或歧义协议输入：$raw', () {
      expect(
        () => EpubCfi.parse(raw),
        throwsA(
          isA<EpubCfiException>().having(
            (e) => e.problem,
            'problem',
            EpubCfiProblem.invalidSyntax,
          ),
        ),
      );
    });
  }

  test('空间与时间 CFI 明确报告未支持，不当作文本偏移', () {
    for (final raw in ['epubcfi(/6/2!/4/2~1.5)', 'epubcfi(/6/2!/4/2@20:30)']) {
      expect(
        () => EpubCfi.parse(raw),
        throwsA(
          isA<EpubCfiException>().having(
            (e) => e.problem,
            'problem',
            EpubCfiProblem.unsupportedFeature,
          ),
        ),
      );
    }
  });

  test('过长路径和大量步骤不进入无界解析', () {
    expect(
      () => EpubCfi.parse('epubcfi(${List.filled(257, '/2').join()})'),
      throwsA(
        isA<EpubCfiException>().having(
          (e) => e.problem,
          'problem',
          EpubCfiProblem.budgetExceeded,
        ),
      ),
    );
    expect(
      () => EpubCfi.parse('epubcfi(/2[${List.filled(17000, 'a').join()}])'),
      throwsA(
        isA<EpubCfiException>().having(
          (e) => e.problem,
          'problem',
          EpubCfiProblem.budgetExceeded,
        ),
      ),
    );
  });
}
