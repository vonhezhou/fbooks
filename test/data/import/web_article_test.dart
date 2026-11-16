import 'package:fbooks/data/reader/flow_html_content.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:charset/charset.dart';
import 'package:fbooks/data/import/web_article.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final source = Uri.parse('https://example.org/posts/article');
  final paragraph = List.filled(5, '文章正文内容，包含足够长的句子来识别文章区域。').join();
  WebArticle extract(String content) =>
      extractWebArticle(Uint8List.fromList(utf8.encode(content)), source);

  test('semantic article retains headings, author, tables and notes while removing surrounding UI', () {
    final result = extract(
      '''<title>页面标题</title><meta name="author" content="作者">
      <nav><p>$paragraph 导航文本</p></nav>
      <main><article><header><h1>文章标题</h1></header><p>$paragraph</p>
      <h2 id="next">下一节</h2><table><tr><td>表格内容</td></tr></table>
      <p><a href="#next">内部链接</a><sup><a role="doc-noteref" href="#note">1</a></sup></p>
      <p id="note">脚注原文</p><div class="related"><p>推荐文字 $paragraph</p></div>
      <aside><p>侧栏 $paragraph</p></aside><footer>页脚</footer></article></main>
      <script>危险脚本</script><form><p>登录表单</p></form>''',
    );
    expect(result.document.querySelector('title')!.text, '文章标题');
    expect(
      result.document
          .querySelector('meta[name="author"]')!
          .attributes['content'],
      '作者',
    );
    expect(result.document.querySelector('td')!.text, '表格内容');
    expect(
      result.document
          .querySelector('a[role="doc-noteref"]')!
          .attributes['href'],
      '#note',
    );
    expect(result.document.body!.text, contains('脚注原文'));
    for (final removed in ['导航文本', '推荐文字', '侧栏', '页脚', '危险脚本', '登录表单']) {
      expect(result.document.body!.text, isNot(contains(removed)));
    }
  });

  test('clipping preserves standard and namespace-prefixed MathML while removing behaviors', () {
    final result = extract(
      '<article xmlns:m="http://www.w3.org/1998/Math/MathML"><h1>Math</h1><p>$paragraph</p><math onclick="run()"><semantics><mfrac><mi>a</mi><mi>b</mi></mfrac><annotation>secret</annotation></semantics></math><m:math><m:mi>x</m:mi></m:math></article>',
    );
    expect(result.document.outerHtml, isNot(contains('onclick')));
    expect(result.document.outerHtml, isNot(contains('secret')));
    final parsed = parseFlowHtml(result.document.outerHtml);
    final formulas = parsed.blocks
        .expand((b) => b.inlines)
        .where((r) => r.formula != null)
        .toList();
    expect(formulas, hasLength(2));
    expect(formulas.first.formula!.tex, r'\frac{a}{b}');
    expect(formulas.last.formula!.tex, 'x');
  });

  test('generic containers preserve sibling paragraphs and recover a title', () {
    final result = extract(
      '<title>普通文章</title><div><p>第一段 $paragraph</p><p>第二段 $paragraph</p></div>',
    );
    expect(result.document.body!.text, contains('第一段'));
    expect(result.document.body!.text, contains('第二段'));
    expect(result.document.querySelector('h1')!.text, '普通文章');
  });

  test(
    'link-heavy lists, hidden content and login-only or JS shells are rejected',
    () {
      for (final content in [
        '<div><a href="/other"><p>$paragraph</p></a></div>',
        '<p style="display: none">$paragraph</p>',
        '<p hidden>$paragraph</p>',
        '<form><p>$paragraph</p></form>',
        '<div id="app"></div><script>$paragraph</script>',
      ]) {
        expect(() => extract(content), throwsFormatException);
      }
    },
  );

  test('images resolve base, lazy source and responsive picture without saving CSS or events', () {
    final result = extract(
      '''<base href="/assets/"><link rel="stylesheet" href="theme.css">
      <article style="color:red" onclick="run()"><p>$paragraph</p>
      <img src="placeholder.gif" data-src="../photo.png" onerror="run()" alt="照片">
      <picture><source type="image/avif" srcset="unavailable.avif"><source srcset="small.png 1x, large.png 2x"><img src="fallback.png"></picture>
      <img src="../photo.png"><p><a href="javascript:run()">危险链接</a></p></article>''',
    );
    expect(result.images.keys.map((uri) => uri.toString()), [
      'https://example.org/photo.png',
      'https://example.org/assets/large.png',
    ]);
    expect(result.images.values.first, hasLength(2));
    expect(
      result.document.querySelectorAll(
        '[style], [onclick], [onerror], link, source',
      ),
      isEmpty,
    );
    expect(
      result.document.querySelector('a')!.attributes,
      isNot(contains('href')),
    );
    expect(result.document.querySelector('img')!.attributes['alt'], '照片');
  });

  test('fragment links are retained, external links are absolute and credentials are removed', () {
    final result = extract(
      '''<article><p>$paragraph</p>
      <a href="https://example.org/posts/article#target">内部</a>
      <a href="../next">外链</a><a href="https://user:secret@other.org/path">凭据</a></article>''',
    );
    expect(
      result.document.querySelectorAll('a').map((a) => a.attributes['href']),
      ['#target', 'https://example.org/next', 'https://other.org/path'],
    );
  });

  test(
    'HTTP charset and HTML declarations support Chinese legacy encodings',
    () {
      final sourceText = '<article><p>$paragraph</p></article>';
      final bytes = Uint8List.fromList(gbk.encode(sourceText));
      expect(
        extractWebArticle(bytes, source, charset: 'gbk').document.body!.text,
        contains(paragraph),
      );
      final declared = Uint8List.fromList(
        gbk.encode('<meta charset="gbk">$sourceText'),
      );
      expect(
        extractWebArticle(declared, source).document.body!.text,
        contains(paragraph),
      );
    },
  );

  test('invalid image schemes produce an explicit failure', () {
    for (final image in [
      '<img src="file:///private/image.png">',
      '<img src="javascript:image()">',
    ]) {
      expect(
        () => extract('<article><p>$paragraph</p>$image</article>'),
        throwsFormatException,
      );
    }
  });

  test('legacy table and line-break articles retain the full text without image navigation', () {
    final result = extract(
      '<table><tr><td><img src="menu.png"></td>'
      '<td><table><tr><td><font>Opening $paragraph<br><br>Ending $paragraph</font></td></tr></table></td></tr></table>',
    );
    expect(result.document.body!.text, contains('Opening'));
    expect(result.document.body!.text, contains('Ending'));
    expect(result.images, isEmpty);
  });

  test('custom page footers and decorative SVG are removed while article footnotes remain', () {
    final result = extract(
      '<main><p>$paragraph</p><svg aria-hidden="true"><path/></svg>'
      '<aside role="doc-footnote" id="note"><p>Footnote $paragraph</p></aside>'
      '<site-article-footer><svg><path/></svg>Help improve this page</site-article-footer></main>',
    );
    expect(result.document.body!.text, contains('Footnote'));
    expect(result.document.body!.text, isNot(contains('Help improve')));
    expect(result.document.querySelectorAll('svg'), isEmpty);
  });
}
