// 仅在固定页的宿主环境执行。空参数读取作者视口，设置时只接受适配比例及字号策略。
(function fixedZoom(args) {
  const root = document.documentElement;
  if (!document.body || !root) return null;
  const key = Symbol.for('fbooks.fixedZoom');
  if (window[key]) return window[key](args);
  const metas = document.querySelectorAll('meta[name="viewport" i]');
  if (metas.length !== 1) return null;
  const meta = metas[0];
  const dimension = name => {
    const pattern = new RegExp('(?:^|[,;])\\s*' + name + '\\s*=\\s*([0-9.]+)\\s*(?=[,;]|$)', 'ig');
    const matches = [...meta.content.matchAll(pattern)];
    return matches.length === 1 ? Number(matches[0][1]) : NaN;
  };
  const width = dimension('width'), height = dimension('height');
  if (![width, height].every(v => v >= 1 && v <= 100000)) return null;
  if (!args.length) return [width, height];

  // 保留文字、链接和选区节点。以原视口为定位容器，整页同步缩放图片和文字。
  meta.content = 'width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no';
  const style = (name, value) => root.style.setProperty(name, value, 'important');
  style('width', width + 'px');
  style('height', height + 'px');
  // CSS zoom 会触发 WebKit 最小字号限制。按原尺寸排版后整体变换，保留字图相对位置。
  // 未变换的框放在滚动原点之前，避免缩小时把原始宽高也计入可滚动区域。
  style('position', 'absolute');
  style('left', -width + 'px');
  style('top', -height + 'px');
  style('transform-origin', '0 0');
  style('margin', '0');
  style('touch-action', 'pan-x pan-y');
  style('overflow', 'auto');
  style('scroll-behavior', 'auto');
  style('-webkit-text-size-adjust', '100%');

  let fit, target, minimum, maximum, viewportWidth, viewportHeight, factor = 1;
  let first, pinch, restoreY = 0;
  const layout = (next, focus, anchor) => {
    // 适宽长页的局部阅读结束后回到放大前的段落。菜单复位或转屏仍从页顶开始。
    if (factor === 1 && next > 1) restoreY = scrollY;
    factor = Math.max(1, Math.min(maximum, next));
    const scale = fit * factor;
    const left = Math.max(0, (viewportWidth - width * scale) / 2);
    const top = Math.max(0, (viewportHeight - height * scale) / 2);
    style('transform', `translate(${width + left}px, ${height + top}px) scale(${scale})`);
    if (ios) updatePan();
    if (focus) scrollTo(left + anchor.x * scale - focus.x, top + anchor.y * scale - focus.y);
    else scrollTo(0, restoreY);
  };
  const local = p => {
    const box = root.getBoundingClientRect();
    return {x: (p.x - box.left) / (fit * factor), y: (p.y - box.top) / (fit * factor)};
  };
  // 按可见文字的行框找最近的字号，避免将整块空白或插图当成正文。
  const nearbySize = p => {
    const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
    const range = document.createRange();
    let best = Infinity, size;
    for (let i = 0; i < 2048 && walker.nextNode(); i++) {
      const node = walker.currentNode;
      if (!node.textContent.trim() || node.parentElement.closest('style,script,rt,rp')) continue;
      range.selectNodeContents(node);
      for (const r of range.getClientRects()) {
        if (!r.width || !r.height || r.right < 0 || r.bottom < 0 ||
            r.left > viewportWidth || r.top > viewportHeight) continue;
        const d = Math.hypot(
          Math.max(r.left - p.x, p.x - r.right, 0),
          Math.max(r.top - p.y, p.y - r.bottom, 0),
        );
        if (d >= best) continue;
        const css = getComputedStyle(node.parentElement);
        if (css.visibility !== 'visible' || css.opacity === '0') continue;
        const font = parseFloat(css.fontSize);
        // InDesign 输出常在祖先上缩小整组文字，按屏幕行框修正缩放后的估值。
        size = Math.min(font * fit, r.height);
        best = d;
      }
    }
    return size;
  };
  const blocked = e => e.target.closest?.('a,button,input,select,textarea,[contenteditable]') ||
    !getSelection()?.isCollapsed;
  const toggle = p => {
    if (factor > 1) return layout(1);
    const size = nearbySize(p);
    layout(size ? Math.max(minimum, target / size) : minimum, p, local(p));
  };
  const point = t => ({x: t.clientX, y: t.clientY});
  const pair = touches => {
    const [a, b] = touches;
    return {
      x: (a.clientX + b.clientX) / 2,
      y: (a.clientY + b.clientY) / 2,
      distance: Math.hypot(a.clientX - b.clientX, a.clientY - b.clientY),
    };
  };
  let down, lastTouchZoom = -Infinity;
  // iOS 在选区手柄附近也可能把横拖交给滚动视图。只在页面确有横向溢出时保护选区。
  const ios = window.CSS?.supports('-webkit-touch-callout', 'none') && navigator.maxTouchPoints;
  const wide = () => width * fit * factor > viewportWidth + 1;
  const updatePan = () => style('touch-action',
    wide() && getSelection()?.isCollapsed === false ? 'pan-y' : 'pan-x pan-y');
  if (ios) document.addEventListener('selectionchange', updatePan);
  document.addEventListener('touchstart', e => {
    down = e.touches.length === 1 ? {...point(e.touches[0]), time: e.timeStamp} : null;
    if (!down) first = null;
    pinch = null;
    if (e.touches.length === 2 && getSelection()?.isCollapsed) {
      const p = pair(e.touches);
      if (p.distance > 0) pinch = {anchor: local(p), unit: factor / p.distance};
    }
  }, {passive: true});
  document.addEventListener('touchmove', e => {
    // touch-action 只在按下时生效。长按途中刚建立选区的这一指也需要保护。
    // 在原生选区出现前不拦截移动，否则系统取消长按后也无法继续平移。
    if (ios && e.touches.length === 1 && wide() && getSelection()?.isCollapsed === false) {
      if (e.cancelable) e.preventDefault();
      return;
    }
    if (!pinch || e.touches.length !== 2) return;
    e.preventDefault();
    const p = pair(e.touches);
    layout(p.distance * pinch.unit, p, pinch.anchor);
  }, {passive: false});
  // 桌面 WebKit 的触控板捏合通过 GestureEvent 派发，不拦截普通滚轮。
  if (!navigator.maxTouchPoints) {
    document.addEventListener('gesturestart', e => {
      if (blocked(e)) return;
      e.preventDefault();
      pinch = {anchor: local(point(e)), unit: factor};
    }, {passive: false});
    document.addEventListener('gesturechange', e => {
      if (!pinch || !Number.isFinite(e.scale)) return;
      e.preventDefault();
      layout(e.scale * pinch.unit, point(e), pinch.anchor);
    }, {passive: false});
    document.addEventListener('gestureend', () => { pinch = null; });
  }
  document.addEventListener('touchcancel', () => { first = down = pinch = null; });
  document.addEventListener('touchend', e => {
    pinch = null;
    const p = point(e.changedTouches[0]);
    if (!down || blocked(e) || e.timeStamp - down.time > 300 || Math.hypot(p.x - down.x, p.y - down.y) > 10) {
      first = down = null;
      return;
    }
    down = null;
    if (first && e.timeStamp - first.time < 300 && Math.hypot(p.x - first.x, p.y - first.y) < 40) {
      first = null;
      lastTouchZoom = e.timeStamp;
      toggle(p);
    } else first = {...p, time: e.timeStamp};
  }, {passive: true});
  document.addEventListener('dblclick', e => {
    // WebKit 可能只派发一组 touch 事件，随后派发 dblclick。只去重实际已触发的放大。
    if (e.button === 0 && e.timeStamp - lastTouchZoom > 400 && !blocked(e)) {
      first = null;
      toggle(point(e));
    }
  });
  window[key] = values => {
    if (!values.length) return [width, height];
    // 转屏时 WebView 的 innerWidth 可能晚一帧，使用计算适配倍率时的同一视口。
    [fit, target, minimum, maximum, viewportWidth, viewportHeight] = values;
    fit /= 1000000;
    restoreY = 0;
    first = down = pinch = null;
    layout(1);
    return [1];
  };
  return window[key](args);
})
