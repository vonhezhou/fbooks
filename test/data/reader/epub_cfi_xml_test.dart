import 'package:fbooks/data/reader/epub_cfi_xml.dart';
import 'package:fbooks/domain/reading/epub_cfi.dart';
import 'package:fbooks/domain/reading/epub_cfi_mapping.dart';
import 'package:flutter_test/flutter_test.dart';

EpubCfiSegment path(String local) =>
    EpubCfi.parse('epubcfi($local)').parent.segments.single;

void main() {
  test('自定义实体不展开，注释与 CDATA 中的实体文字保持原样', () {
    for (final markup in [
      '<!DOCTYPE html [<!ENTITY x "expanded">]><html>&x;</html>',
      '<html>&unknown;</html>',
    ]) {
      expect(
        () => EpubCfiXmlDocument(markup),
        throwsA(
          isA<EpubCfiMappingException>().having(
            (e) => e.reason,
            'reason',
            EpubCfiMappingReason.unsupportedFeature,
          ),
        ),
      );
    }
    final xml = EpubCfiXmlDocument(
      '<html><!--&unknown;--><![CDATA[&unknown;]]></html>',
    );
    expect(xml.point(path('/1:0')).chunk.text, '&unknown;');
  });

  test('超深 XML 不进入无界节点索引', () {
    final markup =
        '${List.filled(260, '<a>').join()}text${List.filled(260, '</a>').join()}';
    expect(
      () => EpubCfiXmlDocument(markup),
      throwsA(
        isA<EpubCfiMappingException>().having(
          (e) => e.reason,
          'reason',
          EpubCfiMappingReason.budgetExceeded,
        ),
      ),
    );
  });

  test('元素按偶数计数，文本和 CDATA 跨注释合成奇数文本块', () {
    final document = EpubCfiXmlDocument(
      '<html xmlns="http://www.w3.org/1999/xhtml"><head/><body><p id="a">ab<!--comment--><![CDATA[cd]]><em>EF</em>gh</p></body></html>',
    );
    final first = document.point(path('/4/2[a]/1:4'));
    final last = document.point(path('/4/2[a]/3:2'));
    expect(first.chunk.text, 'abcd');
    expect(last.chunk.text, 'gh');
    expect(document.projectBody().text, 'abcdEFgh');
    expect(document.projectBody().quote(first, last), 'EFgh');
    expect(document.segment(first).steps.last.index, 1);
  });

  test('保留原始空白，规范范围可双向投影并严格取引文', () {
    final document = EpubCfiXmlDocument(
      '<html xmlns="http://www.w3.org/1999/xhtml"><head/><body><p id="p"> a  b\n c </p></body></html>',
    );
    final projection = document.projectBody();
    expect(projection.text, 'abc');
    final from = projection.point(0);
    final to = projection.point(3, end: true);
    expect(from.offset, 1);
    expect(to.offset, 8);
    expect(projection.quote(from, to), 'a  b\n c');
    expect(projection.offset(from), 0);
    expect(projection.offset(to, end: true), 3);
    expect(
      () => projection.offset(document.point(path('/4/2/1:3'))),
      throwsA(
        isA<EpubCfiMappingException>().having(
          (e) => e.reason,
          'reason',
          EpubCfiMappingReason.nonLossless,
        ),
      ),
    );
  });

  test('原始节点路径保留被阅读器移除的章首标题与脚本', () {
    final document = EpubCfiXmlDocument(
      '<html xmlns="http://www.w3.org/1999/xhtml"><head/><body><h1 id="title">Title</h1><script>secret</script><p id="body">Visible</p></body></html>',
    );
    final projection = document.projectBody();
    expect(projection.text, 'Visible');
    final point = projection.point(0);
    expect(document.segment(point).steps.map((s) => s.index), [4, 6, 1]);
    expect(
      () => projection.offset(document.point(path('/4/2[title]/1:0'))),
      throwsA(isA<EpubCfiMappingException>()),
    );
  });

  test('被清洗子树与非文本对象之间的选文不可伪造无损范围', () {
    for (final middle in [
      '<script>secret</script>',
      '<img src="a.png" alt="image"/>',
      '<svg xmlns="http://www.w3.org/2000/svg"><text>label</text></svg>',
    ]) {
      final document = EpubCfiXmlDocument(
        '<html xmlns="http://www.w3.org/1999/xhtml"><head/><body><p>a${middle}b</p></body></html>',
      );
      final projection = document.projectBody();
      expect(projection.text, 'ab');
      expect(
        () => projection.quote(
          projection.point(0),
          projection.point(2, end: true),
        ),
        throwsA(
          isA<EpubCfiMappingException>().having(
            (e) => e.reason,
            'reason',
            EpubCfiMappingReason.nonLossless,
          ),
        ),
      );
    }
  });

  test('实体展开、CRLF 归一与 UTF-16 代理对边界', () {
    final document = EpubCfiXmlDocument(
      '<html xmlns="http://www.w3.org/1999/xhtml"><head/><body><p>A&amp;😀\r\nB&#13;C</p></body></html>',
    );
    final point = document.point(path('/4/2/1:4'));
    expect(point.chunk.text, 'A&😀\nB\rC');
    expect(document.projectBody().text, 'A&😀BC');
    expect(
      () => document.point(path('/4/2/1:3')),
      throwsA(
        isA<EpubCfiMappingException>().having(
          (e) => e.reason,
          'reason',
          EpubCfiMappingReason.nonLossless,
        ),
      ),
    );
  });

  test('ID 断言必须实际匹配且唯一，不能按 ID 猜修复路径', () {
    final document = EpubCfiXmlDocument(
      '<html xmlns="http://www.w3.org/1999/xhtml"><head/><body><p id="duplicate">One</p><p id="duplicate">Two</p></body></html>',
    );
    expect(
      () => document.point(path('/4/2[duplicate]/1:0')),
      throwsA(
        isA<EpubCfiMappingException>().having(
          (e) => e.reason,
          'reason',
          EpubCfiMappingReason.ambiguous,
        ),
      ),
    );
    expect(
      () => document.point(path('/4/2[wrong]/1:0')),
      throwsA(
        isA<EpubCfiMappingException>().having(
          (e) => e.reason,
          'reason',
          EpubCfiMappingReason.assertionMismatch,
        ),
      ),
    );
    expect(
      () => document.segment(document.point(path('/4/2/1:0'))),
      throwsA(isA<EpubCfiMappingException>()),
    );
  });

  test('文本断言跨元素核对并折叠 XML 空白，未知扩展明确不支持', () {
    final document = EpubCfiXmlDocument(
      '<html xmlns="http://www.w3.org/1999/xhtml"><head/><body><p>abc <em>de</em>  fg</p></body></html>',
    );
    expect(document.point(path('/4/2/2/1:1[abc d,e fg]')).offset, 1);
    expect(
      () => document.point(path('/4/2/2/1:1[wrong,e fg]')),
      throwsA(
        isA<EpubCfiMappingException>().having(
          (e) => e.reason,
          'reason',
          EpubCfiMappingReason.assertionMismatch,
        ),
      ),
    );
    expect(
      () => document.point(path('/4/2/2/1:1[;s=b]')),
      throwsA(
        isA<EpubCfiMappingException>().having(
          (e) => e.reason,
          'reason',
          EpubCfiMappingReason.unsupportedFeature,
        ),
      ),
    );
  });

  test('生成的 EOF 与转义断言可由协议树重新读取', () {
    final document = EpubCfiXmlDocument(
      '<html xmlns="http://www.w3.org/1999/xhtml"><head/><body><p id="x,y">a[b],c</p></body></html>',
    );
    final projection = document.projectBody();
    for (var i = 0; i <= projection.text.length; i++) {
      final original = projection.point(i);
      final serialized = document.segment(original).toString();
      expect(serialized, contains(r'/2[x^,y]'));
      final resolved = document.point(path(serialized));
      expect(resolved.globalOffset, original.globalOffset);
    }
  });

  test('无前缀 id 不继承元素默认命名空间，xml:id 也可作为断言', () {
    final document = EpubCfiXmlDocument(
      '<x:html xmlns:x="http://www.w3.org/1999/xhtml" xmlns:z="urn:other"><x:head/><x:body><x:p xml:id="xml-id" z:id="not-an-id">Text</x:p></x:body></x:html>',
    );
    final point = document.point(path('/4/2[xml-id]/1:0'));
    expect(document.segment(point).toString(), contains('/2[xml-id]'));
    expect(
      () => document.point(path('/4/2[not-an-id]/1:0')),
      throwsA(isA<EpubCfiMappingException>()),
    );
  });

  test('损坏 XML、越界文本步骤及不支持的边界不会跳到最近字符', () {
    expect(
      () => EpubCfiXmlDocument('<html>'),
      throwsA(isA<EpubCfiMappingException>()),
    );
    final document = EpubCfiXmlDocument(
      '<html xmlns="http://www.w3.org/1999/xhtml"><head/><body><p>abc</p></body></html>',
    );
    for (final raw in ['/4/4/1:0', '/4/2/3:0', '/4/2/1:4']) {
      expect(
        () => document.point(path(raw)),
        throwsA(isA<EpubCfiMappingException>()),
      );
    }
    expect(
      () => document.point(path('/4/0')),
      throwsA(
        isA<EpubCfiMappingException>().having(
          (e) => e.reason,
          'reason',
          EpubCfiMappingReason.nonLossless,
        ),
      ),
    );
  });
}
