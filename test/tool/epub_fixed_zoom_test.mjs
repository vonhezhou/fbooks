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
      querySelectorAll: () => [{content}],
      addEventListener: (name, handler) => { handlers[name] = handler; },
      createTreeWalker: () => ({nextNode: () => false}),
      createRange: () => ({}),
    },
    window: ios ? {CSS: {supports: name => name === '-webkit-touch-callout'}} : {}, navigator: {maxTouchPoints: 2}, NodeFilter: {SHOW_TEXT: 4},
    getSelection: () => selection,
    scrollY: 0, scrollTo: (_, y) => { env.scrollY = y; },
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

test('iOS 固定页仅在横向溢出且有选区时保护拖选，取消后恢复平移', () => {
  const p = page(undefined, true);
  p.fit();
  const move = () => {
    let prevented = false;
    p.handlers.touchmove({touches: [{}], cancelable: true, preventDefault: () => { prevented = true; }});
    return prevented;
  };
  p.selection.isCollapsed = false;
  p.handlers.selectionchange();
  assert.equal(move(), false);
  p.selection.isCollapsed = true;
  p.emit('dblclick', 100);
  p.emit('touchstart', 500);
  assert.equal(move(), false);
  p.selection.isCollapsed = false;
  assert.equal(move(), true);
  p.handlers.selectionchange();
  assert.equal(p.css['touch-action'], 'pan-y');
  p.selection.isCollapsed = true;
  p.handlers.selectionchange();
  assert.equal(p.css['touch-action'], 'pan-x pan-y');
  assert.equal(move(), false);
  p.selection.isCollapsed = false;
  p.handlers.selectionchange();
  p.fit();
  assert.equal(p.css['touch-action'], 'pan-x pan-y');
});
