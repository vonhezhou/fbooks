// node --test test/tool/epub_windows_tap_test.mjs
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import test from 'node:test';
import {runInNewContext} from 'node:vm';

// 执行实际注入 WebView2 的脚本。浏览器策略与原生消息投递另在 Windows 验证。
const host = readFileSync(new URL('../../windows/runner/epub_view.cpp', import.meta.url), 'utf8');
const script = host.split('kTapScript[] = LR"JS(')[1].split(')JS"')[0];

function page() {
  const events = {};
  const messages = [];
  const selection = {isCollapsed: true};
  const context = {
    document: {
      body: {querySelector: () => null},
      addEventListener: (type, fn) => { events[type] = fn; },
    },
    window: {getSelection: () => selection, visualViewport: {width: 884, height: 549}},
    chrome: {webview: {postMessage: value => messages.push(value)}},
    // 回放 96 DPI 下实测的 15 像素滚动条，按旧比例还原会落在窄图左侧。
    innerWidth: 899, innerHeight: 549,
  };
  runInNewContext(script, context);
  const down = {isTrusted: true, button: 0, clientX: 868, clientY: 83, timeStamp: 10};
  const click = {...down, detail: 1, timeStamp: 90, target: {closest: () => null}};
  return {context, events, messages, selection, down, click};
}

test('WebView2 短按只转发一次，有滚动条时仍能命中右侧窄图', () => {
  const {context, events, down, click, messages} = page();
  const image = {
    closest: () => null,
    getAttribute: key => key === 'data-fbooks-image' ? '3' : null,
  };
  context.document.elementFromPoint = (x, y) =>
    x >= 864 && x < 876 && y >= 33 && y < 133 ? image : null;
  events.mousedown(down);
  events.click({...click, clientX: 870, target: image});
  events.click(click);
  assert.deepEqual(messages, ['98416,15118']);
  const locate = runInNewContext(
    readFileSync(new URL('../../assets/reader/epub_position.js', import.meta.url), 'utf8'),
    context,
  );
  assert.deepEqual([...locate(messages[0].split(',').map(Number))], [3]);
});

test('书内链接、选区、拖动、长按、双击的第二次点击和合成事件不转发', () => {
  const {events, down, click, messages, selection} = page();
  for (const change of [
    {target: {closest: selectors => selectors.includes('a')}},
    {clientY: 170}, {timeStamp: 500}, {detail: 2}, {isTrusted: false},
  ]) {
    events.mousedown(down);
    events.click({...click, ...change});
  }
  events.mousedown({...down, isTrusted: false});
  events.click(click);
  selection.isCollapsed = false;
  events.mousedown(down);
  events.click(click);
  assert.deepEqual(messages, []);
});
