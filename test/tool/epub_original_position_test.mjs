// node --test test/tool/epub_original_position_test.mjs
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import test from 'node:test';
import {runInNewContext} from 'node:vm';

const script = readFileSync(new URL('../../assets/reader/epub_position.js', import.meta.url), 'utf8');

// 使用实际定位脚本，仅在 DOM 边界模拟文本节点、选区和可见行框。
function page(parts, visibleFrom = 0, scroll = {}) {
  const nodes = parts.map(([tag, data, y = 0]) => ({
    data, length: data.length, tag, y,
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
      let start, end, y;
      function check(node, offset) {
        assert.ok(offset >= 0 && offset <= node.length);
        assert.ok(!/[\uDC00-\uDFFF]/.test(node.data[offset] ?? ''), '测量截断了代理对');
      }
      return {
        setStart(node, offset) { check(node, offset); start = offset; y = node.y; },
        setEnd(node, offset) { check(node, offset); end = offset; },
        getBoundingClientRect() {
          const top = y - window.scrollY;
          return {left: start - visibleFrom, right: end - visibleFrom,
                  top, bottom: top + 10, width: end - start, height: 10};
        },
      };
    },
  };
  const window = {
    CSS, Highlight: Set,
    visualViewport: {width: 400, height: 800, offsetLeft: 0, offsetTop: 0},
    scrollX: 0, scrollY: 0, ...scroll,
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
    getComputedStyle: () => ({visibility: 'visible', writingMode: 'horizontal-tb'}),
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

test('恢复定位后，WebKitGTK 分数缩放下首次向下滚动仍前进一行', () => {
  // 回放 WebKitGTK 2.52.6 以 150% 缩放定位到 252 后，向下滚动一格的实测坐标。
  let wheel;
  const locate = page([['p', '甲', 210], ['p', '乙', 252], ['p', '丙', 294]], 0, {
    scrollX: 5,
    scrollBy({top}) {
      this.scrollY += top;
      wheel = () => { this.scrollY = 210; };
    },
    scrollTo({left, top, behavior}) {
      assert.equal(behavior, 'instant');
      this.scrollX = left;
      this.scrollY = top;
      wheel = () => { this.scrollY = 294; };
    },
  });
  assert.deepEqual([...locate(1)].slice(1, 4), [1, 5, 252]);
  wheel();
  assert.equal(locate(-1)[1], 2);
  // 在已有滚动位置上回跳，避免把相对于视口的行框坐标当成绝对坐标。
  assert.deepEqual([...locate(1)].slice(1, 4), [1, 5, 252]);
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
