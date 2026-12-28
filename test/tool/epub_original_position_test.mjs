// node --test test/tool/epub_original_position_test.mjs
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import test from 'node:test';
import {runInNewContext} from 'node:vm';

const script = readFileSync(new URL('../../assets/reader/epub_position.js', import.meta.url), 'utf8');

// 使用实际定位脚本，仅在 DOM 边界模拟文本节点、选区和可见行框。
function page(parts, visibleFrom = 0) {
  const nodes = parts.map(([tag, data]) => ({
    data, length: data.length, tag,
    parentElement: {closest: selectors => selectors.split(',').includes(tag)},
  }));
  const title = {querySelector: () => null, contains: node => node.tag === 'h1'};
  const CSS = {highlights: new Map()};
  const document = {
    head: {querySelector: selector => selector === 'style[data-fbooks-highlights]' ? {} : null},
    body: {querySelector: selector =>
      selector === 'h1,h2,h3' && nodes.some(n => n.tag === 'h1') ? title : null},
    createTreeWalker() {
      let index = 0;
      return {nextNode: () => nodes[index++]};
    },
    createRange() {
      let start, end;
      function check(node, offset) {
        assert.ok(offset >= 0 && offset <= node.length);
        assert.ok(!/[\uDC00-\uDFFF]/.test(node.data[offset] ?? ''), '测量截断了代理对');
      }
      return {
        setStart(node, offset) { check(node, offset); start = offset; },
        setEnd(node, offset) { check(node, offset); end = offset; },
        getBoundingClientRect() {
          return {left: start - visibleFrom, right: end - visibleFrom,
                  top: 0, bottom: 10, width: end - start, height: 10};
        },
      };
    },
  };
  const window = {
    CSS, Highlight: Set,
    visualViewport: {width: 400, height: 800, offsetLeft: 0, offsetTop: 0},
    scrollX: 0, scrollY: 0,
    getSelection: () => ({
      rangeCount: 1, isCollapsed: false,
      getRangeAt: () => ({
        startContainer: nodes.at(-1), endContainer: nodes.at(-1),
        startOffset: 0, endOffset: nodes.at(-1).length,
        intersectsNode: () => false, toString: () => nodes.at(-1).data,
      }),
    }),
  };
  return runInNewContext(script, {
    document, window, CSS, Highlight: Set, NodeFilter: {SHOW_TEXT: 4},
    getComputedStyle: () => ({visibility: 'visible'}),
  });
}

test('首标题、样式和 SVG 不计入原文，选区使用第二次引文的位置', () => {
  const locate = page([['style', '.x{}'], ['h1', '标题'], ['p', '甲𠮷'],
    ['svg', '图中文字'], ['p', '甲𠮷']]);
  assert.deepEqual([...locate(-2)], ['甲𠮷甲𠮷', 3, 6]);
  assert.equal(locate(-1)[0], '甲𠮷甲𠮷');
});

test('定位与可见首字按完整扩展汉字测量，拒绝落在低代理项上', () => {
  for (const [text, offset] of [['𠮷', 0], ['甲𠮷', 1], ['甲𠮷😀乙', 3], ['😀甲𠮷', 3]]) {
    const locate = page([['p', text]], offset);
    assert.equal(locate(-1)[1], offset);
    assert.equal(locate(offset, true)[1], offset);
    assert.equal(locate(offset + 1, true), null);
  }
});

test('排除样式文字不扩大宿主原有节点和长度预算', () => {
  assert.equal(page([['style', 'x'.repeat(262144)], ['p', '甲']])(-1), null);
  assert.equal(page([...Array(4096).fill(['style', 'x']), ['p', '甲']])(-1), null);
});

test('跨 SVG 文字的高亮不误涂，左右独立范围和连续富文本仍可绘制', () => {
  const locate = page([['p', '甲'], ['svg', '图注'], ['p', '乙'], ['em', '𠮷']]);
  assert.deepEqual([...locate([0, 2, 0])], [0]);
  assert.deepEqual([...locate([0, 1, 0, 1, 4, 1])], [2]);
});
