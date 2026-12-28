// node --test test/tool/epub_fixed_zoom_test.mjs
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import test from 'node:test';
import {runInNewContext} from 'node:vm';

const script = readFileSync(new URL('../../assets/reader/epub_fixed_zoom.js', import.meta.url), 'utf8');

// 只替换浏览器边界，触摸事件顺序来自两端原版宿主。
function page(content = 'width=800,height=1000', ios = false) {
  const handlers = {};
  const css = {};
  const selection = {isCollapsed: true};
  const root = {
    style: {setProperty: (name, value) => { css[name] = value; }},
    getBoundingClientRect: () => ({left: 0, top: -env.scrollY}),
  };
  const env = {
    document: {
      body: {}, documentElement: root,
      elementFromPoint: () => ({closest: () => false}),
      querySelectorAll: () => [{content}],
      addEventListener: (name, handler) => { handlers[name] = handler; },
      createTreeWalker: () => ({nextNode: () => false}),
      createRange: () => ({}),
    },
    window: ios ? {CSS: {supports: name => name === '-webkit-touch-callout'}} : {}, navigator: {maxTouchPoints: 2}, NodeFilter: {SHOW_TEXT: 4},
    getSelection: () => selection,
    scrollX: 0, scrollY: 0,
    scrollTo: (x, y) => { env.scrollX = x; env.scrollY = y; },
    requestAnimationFrame: callback => { env.frame = callback; },
    setTimeout: callback => { env.hold = callback; },
    Range: {START_TO_START: 0, END_TO_END: 2},
  };
  const run = runInNewContext(script, env);
  const fit = () => run([500000, 16, 2, 4, 400, 300]);
  const scale = () => Number(css.transform.match(/scale\(([^)]+)\)/)[1]);
  const point = {clientX: 200, clientY: 150};
  function emit(name, timeStamp, linked = false) {
    handlers[name]({...point, timeStamp, button: 0, target: {closest: () => linked},
      touches: [point], changedTouches: [point]});
  }
  function touch(time) {
    emit('touchstart', time);
    emit('touchend', time + 40);
  }
  return {run, fit, scale, env, handlers, selection, touch, emit, css};
}

test('无确定尺寸的固定页不接管原生显示', () => {
  for (const meta of ['width=device-width', 'width=5,height=0', 'width=800,width=400,height=600']) {
    const p = page(meta);
    assert.equal(p.run([]), null);
    assert.equal(p.fit(), null);
    assert.deepEqual(Object.keys(p.handlers), []);
  }
});

test('WebKit 单组触摸后派发双击，Android 两组触摸后的双击不重复放大', () => {
  const p = page();
  p.fit();
  p.env.scrollY = 160;
  p.touch(100);
  p.emit('dblclick', 230);
  assert.equal(p.scale(), 1);
  p.touch(800);
  p.touch(950);
  p.emit('dblclick', 1050);
  assert.equal(p.scale(), 0.5);
  assert.equal(p.env.scrollY, 160);
  p.fit();
  assert.equal(p.env.scrollY, 0);
});

test('打开链接或存在原生选区时不触发放大', () => {
  const p = page();
  p.fit();
  p.emit('dblclick', 100, true);
  assert.equal(p.scale(), 0.5);
  p.selection.isCollapsed = false;
  p.touch(800);
  p.touch(950);
  p.emit('dblclick', 1100);
  assert.equal(p.scale(), 0.5);
});

// 模拟 WebKit 原生选区与网页坐标，目标行从 100px 开始，每字 20px。
function zoomed(ios = true, loupe, menu) {
  const p = page(undefined, ios);
  if (loupe || menu) p.env.window.webkit = {messageHandlers: {fixedLoupe: loupe, fixedMenu: menu}};
  const node = {nodeType: 3};
  function range(start, end = start) {
    return {
      startContainer: node, endContainer: node, startOffset: start, endOffset: end,
      cloneRange() { return range(this.startOffset, this.endOffset); },
      collapse(left) {
        if (left) this.endOffset = this.startOffset;
        else this.startOffset = this.endOffset;
      },
      getBoundingClientRect() {
        const row = Math.floor(this.startOffset / 11);
        const top = 140 + 60 * row;
        const left = 100 + 20 * (this.startOffset % 11);
        const right = left + 20 * (this.endOffset - this.startOffset);
        return {left, right, top, bottom: top + 20, height: 20};
      },
      comparePoint(_, offset) {
        return offset < this.startOffset ? -1 : offset > this.endOffset ? 1 : 0;
      },
      compareBoundaryPoints(which, other) {
        return which === 0 ? this.startOffset - other.startOffset : this.endOffset - other.endOffset;
      },
      setStart(_, offset) { this.startOffset = offset; },
      setEnd(_, offset) { this.endOffset = offset; },
    };
  }
  p.env.document.caretRangeFromPoint = (x, y) =>
    x > 300 ? null : range(Math.round((x - 100) / 20) + (y >= 190 ? 11 : 0));
  // 模拟 WebKit 对「河边」的分词边界。保留无 expand 的用例验证系统原生回退。
  const wordAt = (start, end) => {
    const hitTest = p.env.document.caretRangeFromPoint;
    p.env.document.caretRangeFromPoint = (x, y) => {
      const hit = hitTest(x, y);
      if (!hit) return null;
      hit.expand = unit => {
        assert.equal(unit, 'word');
        hit.startOffset = start;
        hit.endOffset = end;
      };
      hit.toString = () => '河边';
      return hit;
    };
  };
  const select = (start, end) => {
    p.selection.isCollapsed = false;
    p.selection.rangeCount = 1;
    p.selection.getRangeAt = () => range(start, end);
    p.bounds = [start, end];
  };
  p.selection.setBaseAndExtent = (_, start, __, end) => select(start, end);
  p.fit();
  if (ios) p.env.window[Symbol.for('fbooks.fixedDoubleTap')](200, 150);
  else p.emit('dblclick', 100);
  p.env.scrollTo(120, 100);
  const drag = (name, x, y) => {
    const point = {clientX: x, clientY: y};
    let prevented = false;
    p.handlers[name]({touches: [point], changedTouches: [point], cancelable: true,
      target: {}, timeStamp: 500, preventDefault: () => { prevented = true; }});
    return prevented;
  };
  return {...p, select, wordAt, bounds: () => p.bounds, drag, offset: () => [p.env.scrollX, p.env.scrollY]};
}

test('iOS 宿主双击只缩放一次，网页重复事件、链接和选区不会触发复位', () => {
  const p = zoomed();
  const tap = p.env.window[Symbol.for('fbooks.fixedDoubleTap')];
  p.emit('dblclick', 100);
  assert.equal(p.scale(), 1);
  p.env.document.elementFromPoint = () => ({closest: () => true});
  tap(200, 150);
  assert.equal(p.scale(), 1);
  p.env.document.elementFromPoint = () => ({closest: () => false});
  p.selection.isCollapsed = false;
  tap(200, 150);
  assert.equal(p.scale(), 1);
  p.selection.isCollapsed = true;
  tap(200, 150);
  assert.equal(p.scale(), 0.5);
});

test('iOS 宽页斜拖保留两个方向，选中后从手柄外平移不改变选区', () => {
  const p = zoomed();
  p.drag('touchstart', 290, 240);
  p.drag('touchmove', 210, 223);
  assert.deepEqual(p.offset(), [200, 117]);
  p.drag('touchend', 210, 223);
  p.select(4, 5);
  p.drag('touchstart', 290, 240);
  p.drag('touchmove', 365, 300);
  assert.deepEqual(p.offset(), [125, 57]);
  assert.deepEqual(p.bounds(), [4, 5]);
  p.fit();
  assert.equal(p.css['touch-action'], 'pan-x pan-y');
});

test('iOS 长按连续拖过行末，松手后的原生回写不能选中前文或滚走页面', () => {
  const p = zoomed();
  p.drag('touchstart', 190, 150);
  p.select(4, 5);
  p.drag('touchmove', 298, 151);
  p.drag('touchmove', 340, 151);
  assert.deepEqual(p.bounds(), [4, 10]);
  p.drag('touchend', 340, 151);
  p.select(0, 4);
  p.env.scrollTo(380, 100);
  p.handlers.selectionchange();
  p.env.frame();
  assert.deepEqual(p.bounds(), [4, 10]);
  assert.deepEqual(p.offset(), [120, 100]);
});

test('iOS 单字两端可分别回拖，越过固定端不清空选区，取消触摸后解除保护', () => {
  const p = zoomed();
  p.select(4, 5);
  p.drag('touchstart', 202, 168);
  p.drag('touchmove', 282, 172);
  assert.deepEqual(p.bounds(), [4, 9]);
  p.drag('touchmove', 182, 172);
  assert.deepEqual(p.bounds(), [4, 9]);
  p.drag('touchmove', 242, 172);
  p.drag('touchend', 242, 172);
  p.drag('touchstart', 180, 134);
  p.env.frame();
  p.drag('touchmove', 120, 130);
  assert.deepEqual(p.bounds(), [1, 7]);
  p.handlers.touchcancel();
  p.select(2, 3);
  p.handlers.selectionchange();
  assert.deepEqual(p.bounds(), [2, 3]);
});

test('iOS 长按向左下跨行扩展到下一行，向右上回拖可回到原词', () => {
  const p = zoomed();
  p.drag('touchstart', 250, 150);
  p.select(6, 8);
  p.handlers.selectionchange();
  // 系统在第一段位移前改变了原生选区，连续拖选仍须保留最初的词。
  p.select(7, 8);
  p.drag('touchmove', 190, 153);
  p.drag('touchmove', 140, 210);
  assert.deepEqual(p.bounds(), [6, 13]);
  p.drag('touchmove', 240, 150);
  assert.deepEqual(p.bounds(), [6, 8]);
  assert.deepEqual(p.offset(), [120, 100]);
});

test('iOS 长按由同一触点选词，穿过行间空白时保留选区，点高亮仍可打开菜单', () => {
  const p = zoomed();
  p.wordAt(6, 8);
  assert.equal(p.drag('touchstart', 250, 150), true);
  p.env.hold();
  assert.deepEqual(p.bounds(), [6, 8]);
  p.drag('touchmove', 205, 177);
  assert.deepEqual(p.bounds(), [6, 8]);
  p.drag('touchmove', 140, 210);
  assert.deepEqual(p.bounds(), [6, 13]);
  p.drag('touchend', 140, 210);
  assert.equal(p.drag('touchstart', 245, 150), false);
});

test('iOS 松手、移开或触摸取消后不能延迟选词，抓手柄时阻止系统再次选词', () => {
  for (const name of ['touchend', 'touchmove', 'touchcancel']) {
    const p = zoomed();
    p.wordAt(6, 8);
    p.drag('touchstart', 250, 150);
    p.drag(name, 275, 150);
    p.env.hold();
    assert.equal(p.bounds(), undefined);
  }
  const p = zoomed();
  p.select(6, 8);
  assert.equal(p.drag('touchstart', 260, 167), true);
  p.drag('touchmove', 300, 170);
  assert.deepEqual(p.bounds(), [6, 10]);
});

test('iOS 右手柄横拖偏到行间仍能跟手，到下一行后按原文顺序扩展', () => {
  const p = zoomed();
  p.select(6, 8);
  p.drag('touchstart', 260, 165);
  p.drag('touchmove', 300, 184);
  assert.deepEqual(p.bounds(), [6, 10]);
  p.drag('touchmove', 140, 225);
  assert.deepEqual(p.bounds(), [6, 13]);
});

test('Android 固定页保留系统滚动和手柄处理', () => {
  const p = zoomed(false);
  p.select(4, 5);
  p.drag('touchstart', 202, 168);
  assert.equal(p.drag('touchmove', 282, 172), false);
  assert.equal(p.css['touch-action'], 'pan-x pan-y');
});

test('iOS 右手柄按下后网页漏发移动，宿主可跨行，补发的旧抬手不打断再次调整', () => {
  const p = zoomed();
  const grip = p.env.window[Symbol.for('fbooks.fixedGrip')];
  p.select(6, 8);
  assert.equal(p.drag('touchstart', 267, 164), true);
  assert.equal(grip('start', 267, 164), true);
  grip('move', 307, 170);
  assert.deepEqual(p.bounds(), [6, 10]);
  grip('end', 147, 224);
  assert.deepEqual(p.bounds(), [6, 13]);
  assert.equal(grip('start', 140, 220), true);
  p.drag('touchend', 267, 164);
  p.drag('touchstart', 140, 220);
  p.env.frame();
  grip('move', 260, 160);
  assert.deepEqual(p.bounds(), [6, 8]);
  grip('end', 280, 160);
  assert.deepEqual(p.bounds(), [6, 9]);
  assert.deepEqual(p.offset(), [120, 100]);
});

test('iOS 手柄外仍可平移，取消或重新适配后忽略迟到的宿主移动', () => {
  const p = zoomed();
  const grip = p.env.window[Symbol.for('fbooks.fixedGrip')];
  p.select(4, 6);
  assert.equal(grip('start', 290, 240), false);
  p.drag('touchstart', 290, 240);
  p.drag('touchmove', 210, 223);
  p.drag('touchend', 210, 223);
  assert.deepEqual(p.offset(), [200, 117]);
  assert.equal(grip('start', 180, 140), true);
  grip('move', 120, 140);
  grip('cancel', 160, 140);
  assert.equal(grip('move', 160, 140), false);
  assert.deepEqual(p.bounds(), [1, 6]);
  assert.equal(grip('start', 220, 160), true);
  p.fit();
  assert.equal(grip('end', 280, 160), false);
  assert.deepEqual(p.bounds(), [1, 6]);
});

test('iPhone 右手柄距端点 7、4 pt，只有宿主收到右移 43、下移 68 pt 的抬手', () => {
  const p = zoomed();
  const grip = p.env.window[Symbol.for('fbooks.fixedGrip')];
  p.select(3, 5);
  assert.equal(grip('start', 207, 164), true);
  p.drag('touchstart', 207, 164);
  grip('end', 250, 232);
  assert.deepEqual(p.bounds(), [3, 18]);
  p.drag('touchend', 207, 164);
  p.env.frame();
  assert.deepEqual(p.bounds(), [3, 18]);
});

test('iOS 连续拖选启动系统放大镜并跟随手指，松手、取消和切换缩放均关闭', () => {
  for (const end of ['touchend', 'touchcancel', 'fit']) {
    const messages = [];
    const p = zoomed(true, {postMessage: point => messages.push(Array.from(point))});
    p.wordAt(6, 8);
    p.drag('touchstart', 250, 150);
    p.env.hold();
    p.drag('touchmove', 140, 210);
    if (end === 'fit') p.fit();
    else p.drag(end, 140, 210);
    assert.deepEqual(messages, [[250, 150, 1], [140, 210], []]);
  }
});

test('Android 选区跨到短行时补齐行间和两侧空白，取消选区或排版变化时撤销', () => {
  const p = page();
  p.env.navigator.userAgent = 'Android';
  const css = {
    position: 'absolute', writingMode: 'horizontal-tb', transform: 'none',
    backgroundColor: 'rgba(0, 0, 0, 0)', backgroundImage: 'none', boxShadow: 'none',
    marginTop: '3px', marginLeft: '5px', marginRight: '-2px', paddingTop: '0px', fontSize: '26px',
  };
  p.env.getComputedStyle = () => css;
  const above = {textContent: '河边', offsetTop: 322, offsetHeight: 34, offsetLeft: 190, offsetWidth: 364};
  const row = {
    previousElementSibling: above, offsetTop: 404, offsetLeft: 345, offsetWidth: 80, textContent: '一只小',
    matches: () => false,
    style: {cssText: 'original', setProperty(name, value) { this.cssText += ' ' + name + ':' + value; }},
  };
  let shifts = false;
  p.env.document.createRange = () => ({
    selectNodeContents() {},
    getBoundingClientRect: () => ({y: shifts && row.style.cssText !== 'original' ? 410 : 404}),
  });
  p.fit();
  p.selection.focusNode = {parentElement: row};
  p.selection.isCollapsed = false;
  p.handlers.selectionchange();
  assert.equal(row.style.cssText, 'original padding-top:48px margin-top:-45px' +
    ' padding-left:155px margin-left:-150px padding-right:129px margin-right:-131px');
  p.selection.isCollapsed = true;
  p.handlers.selectionchange();
  assert.equal(row.style.cssText, 'original');
  row.offsetLeft = 500;
  p.selection.isCollapsed = false;
  p.handlers.selectionchange();
  assert.equal(row.style.cssText, 'original padding-top:48px margin-top:-45px');
  p.selection.isCollapsed = true;
  p.handlers.selectionchange();
  shifts = true;
  p.selection.isCollapsed = false;
  p.handlers.selectionchange();
  assert.equal(row.style.cssText, 'original');
});

test('Android 拖过 in 到末行链接下方时，仅扩展链接外层，忽略缩放舍入误差', () => {
  const p = page();
  p.env.navigator.userAgent = 'Android';
  p.env.getComputedStyle = () => ({
    position: 'absolute', writingMode: 'horizontal-tb', transform: 'none',
    backgroundColor: 'rgba(0, 0, 0, 0)', backgroundImage: 'none', boxShadow: 'none', fontSize: '26px',
  });
  const link = {textContent: '去看石桥', matches: selector => selector === 'a[href]'};
  const row = {
    previousElementSibling: {textContent: 'in　in　in', offsetTop: 438, offsetHeight: 82,
      offsetLeft: 190, offsetWidth: 364},
    offsetTop: 568, offsetHeight: 34, offsetLeft: 190, offsetWidth: 104,
    parentElement: p.env.document.body, childElementCount: 1, firstElementChild: link,
    textContent: link.textContent, matches: () => false,
    style: {cssText: '', setProperty(name, value) { this.cssText += name + ':' + value + ';'; }},
  };
  p.env.document.createRange = () => ({
    selectNodeContents() {},
    getBoundingClientRect: () => ({x: -16, y: 524, width: 107, height: row.style.cssText ? 35.26532 : 35.26538}),
  });
  p.fit();
  p.selection.focusNode = {parentElement: row};
  p.selection.isCollapsed = false;
  p.handlers.selectionchange();
  assert.match(row.style.cssText, /padding-top:48px;/);
  assert.match(row.style.cssText, /padding-right:260px;/);
  assert.match(row.style.cssText, /padding-bottom:398px;/);
  p.selection.isCollapsed = true;
  p.handlers.selectionchange();
  assert.equal(row.style.cssText, '');
  link.childElementCount = 1;
  p.selection.isCollapsed = false;
  p.handlers.selectionchange();
  assert.equal(row.style.cssText, '');
});

test('iOS 松手才显示编辑菜单，调手柄期间隐藏，新的触摸取消尚未显示的菜单', () => {
  const menus = [], lens = [];
  const record = list => ({postMessage: values => list.push(Array.from(values))});
  const p = zoomed(true, record(lens), record(menus));
  const grip = p.env.window[Symbol.for('fbooks.fixedGrip')];
  p.wordAt(6, 8);
  p.drag('touchstart', 250, 150);
  p.env.hold();
  assert.deepEqual(menus, []);
  p.drag('touchend', 250, 150);
  assert.deepEqual(menus, [[240, 122, 0]]);
  grip('start', 260, 164);
  grip('move', 300, 164);
  assert.deepEqual(menus.at(-1), []);
  assert.deepEqual(lens.at(-1), [300, 150]);
  grip('end', 300, 164);
  assert.deepEqual(lens.at(-1), []);
  p.env.frame();
  p.env.frame();
  assert.deepEqual(menus.at(-1), [260, 122, 0]);
  grip('start', 300, 165);
  grip('end', 260, 165);
  p.drag('touchstart', 90, 235);
  p.env.frame();
  assert.deepEqual(menus.at(-1), []);
});

test('iOS 保留选区平移松手后自动恢复菜单，平移中与取消后不弹出', () => {
  const menus = [];
  const p = zoomed(true, null, {postMessage: values => menus.push(Array.from(values))});
  p.select(6, 8);
  p.drag('touchstart', 300, 240);
  p.drag('touchmove', 220, 210);
  assert.deepEqual(menus, [[]]);
  p.drag('touchend', 220, 210);
  p.env.frame();
  p.env.frame();
  assert.deepEqual(menus.at(-1), [240, 122, 0]);
  assert.deepEqual(p.offset(), [200, 130]);
  assert.deepEqual(p.bounds(), [6, 8]);
  p.drag('touchstart', 300, 240);
  p.drag('touchmove', 240, 210);
  p.handlers.touchcancel();
  assert.deepEqual(menus.at(-1), []);
});
