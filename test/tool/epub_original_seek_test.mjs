// node --test test/tool/epub_original_seek_test.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';

// 直接执行宿主传给 WKWebView 的脚本，只替换帧时钟和 DOM 测量。
const swift = readFileSync(new URL('../../ios/Runner/EpubOriginalView.swift', import.meta.url), 'utf8');
const script = swift.split('let seekScript = """')[1].split('"""')[0];
const seek = new Function('measure', 'requestAnimationFrame', 'window', 'offset',
  'return (async () => {' + script.replace('\\(script)', 'measure') + '})()');

const body = '文'.repeat(4200);
const view = [body, 4142, 0, 6321, 402, 778];
async function replay(samples, scrollY = 6321) {
  let count = 0;
  let frame = 0;
  let lastFrame = -1;
  const viewport = { scrollX: 0, scrollY: 0 };
  return seek((target, readOnly = false) => {
    assert.equal(target, 4145);
    assert.equal(readOnly, count !== 0);
    assert.ok(frame > lastFrame);
    lastFrame = frame;
    assert.ok(count < samples.length);
    viewport.scrollY = scrollY;
    return samples[count++];
  }, done => { frame++; done(); }, viewport, 4145);
}

test('道德經中间帧缺失后，连续两帧确认同一首字才接续', async () => {
  assert.deepEqual(await replay([view, null, view, view]), view);
});

test('首次合成短暂返回旧坐标时，只接受随后连续两帧确认的目标', async () => {
  const moved = [body, 4142, 0, 6495, 375, 636];
  const stable = [body, 4142, 0, 6496, 375, 636];
  const old = [body, 6, 0, 0, 375, 636];
  assert.deepEqual(await replay([moved, null, stable, stable], 0), stable);
  assert.equal(await replay([moved, null, old, old], 0), null);
  assert.equal(await replay([moved, null, stable, stable], 1), null);
  assert.equal(await replay([moved, old, stable], 0), null);
});

test('首次定位失败、连续缺帧或末帧缺失都拒绝确认', async () => {
  for (const samples of [[null], [view, null, null], [view, view, null], [view, null, view, null]]) {
    assert.equal(await replay(samples), null);
  }
});

test('缺帧期间滚动、正文变化、尺寸变化或首字漂移均不能被后续读数覆盖', async () => {
  assert.equal(await replay([view, null, view, view], 6441), null);
  for (const [key, value] of [[0, '修订'], [1, 4143], [3, 6441], [4, 403]]) {
    const changed = [...view];
    changed[key] = value;
    assert.equal(await replay([view, null, view, changed]), null);
    assert.equal(await replay([view, changed, view]), null);
    if (key !== 1) assert.equal(await replay([view, null, changed, changed]), null);
  }
});

test('合成取整导致首字变化，连续两帧稳定后仍可接续', async () => {
  const before = [body, 4100, 0, 6320, 402, 778];
  assert.deepEqual(await replay([before, view, view]), view);
});

test('macOS 在宽高都有效后才测量章节，后续缩放不重复通知', async () => {
  const source = swift.split('let readyScript = """')[1].split('"""')[0];
  const measure = new Function('window', 'ready',
    'return (async () => {' + source.replace('\\(script)', 'return ready();') + '})()');
  const viewport = Object.assign(new EventTarget(), { innerWidth: 0, innerHeight: 0 });
  let calls = 0;
  const result = measure(viewport, () => ++calls);
  for (const [width, height] of [[783, 0], [0, 488], [783, 488]]) {
    assert.equal(calls, 0);
    viewport.innerWidth = width;
    viewport.innerHeight = height;
    viewport.dispatchEvent(new Event('resize'));
    await Promise.resolve();
  }
  assert.equal(await result, 1);
  viewport.dispatchEvent(new Event('resize'));
  assert.equal(calls, 1);
  assert.equal(await measure(viewport, () => ++calls), 2);
});
