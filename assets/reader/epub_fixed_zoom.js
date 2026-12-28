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
    if (ios) style('touch-action', wide() ? 'none' : 'pan-x pan-y');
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
  let down, grip, lastTouchZoom = -Infinity;
  // WebKit 原生滚动会锁定起步方向。仅在纸面横向溢出时按同一触点的二维位移平移。
  const ios = window.CSS?.supports('-webkit-touch-callout', 'none') &&
    navigator.maxTouchPoints && document.caretRangeFromPoint;
  // iOS 在正文按下时阻止原生长按，也会阻止 dblclick。双击统一从阅读页接收。
  if (ios) {
    window[Symbol.for('fbooks.fixedDoubleTap')] = (x, y) => {
      const target = document.elementFromPoint(x, y);
      if (target && !blocked({target})) toggle({x, y});
    };
  }
  const loupe = ios && window.webkit?.messageHandlers?.fixedLoupe;
  const menu = ios && window.webkit?.messageHandlers?.fixedMenu;
  const showMenu = () => {
    if (!menu || grip) return;
    const box = selected()?.getBoundingClientRect();
    if (!box || box.bottom <= 0 || box.top >= viewportHeight ||
        box.right <= 0 || box.left >= viewportWidth) return;
    // 菜单避开两个手柄。页顶空间不足时移到选区下方。
    const x = (Math.max(0, box.left) + Math.min(viewportWidth, box.right)) / 2;
    const below = box.top < 80 && box.bottom + 80 <= viewportHeight;
    menu.postMessage([x, below ? box.bottom + 18 : Math.max(0, box.top - 18), below ? 1 : 0]);
  };
  const hideLoupe = () => {
    if (down?.drag?.origin) loupe?.postMessage([]);
  };
  const wide = () => width * fit * factor > viewportWidth + 1;
  const handle = (range, start) => {
    const caret = range.cloneRange();
    caret.collapse(start);
    const r = caret.getBoundingClientRect();
    return {start, x: r.left, y: (r.top + r.bottom) / 2, tip: start ? r.top : r.bottom, height: r.height};
  };
  const handleAt = (p, range) => {
    let nearest, distance = 28;
    for (const start of [true, false]) {
      const h = handle(range, start);
      const d = Math.hypot(p.x - h.x, p.y - h.tip);
      if (h.height && d < distance) {
        distance = d;
        nearest = h;
      }
    }
    return nearest;
  };
  const selected = () => {
    const s = getSelection();
    return s?.rangeCount && !s.isCollapsed ? s.getRangeAt(0).cloneRange() : null;
  };
  // Android 系统手柄经过绝对定位行间的空白时，会命中文档开头。
  // 选词时补齐行间及短行两侧的空白，等量抵消外边距，保留文字坐标。
  if (!ios && /Android/.test(navigator.userAgent)) {
    const expanded = new Map();
    const extend = row => {
      const above = row?.previousElementSibling;
      if (!above || expanded.has(row) || above.childElementCount ||
          !row.textContent.trim() || !above.textContent.trim() || row.offsetParent !== above.offsetParent) return;
      // 只扩展纯文字链接外的段落，链接自身的可点击范围保持不变。
      if (row.childElementCount && !(row.childElementCount === 1 &&
          row.firstElementChild.matches('a[href]') && !row.firstElementChild.childElementCount &&
          row.firstElementChild.textContent.trim() === row.textContent.trim())) return;
      const css = getComputedStyle(row);
      if (css.position !== 'absolute' || getComputedStyle(above).position !== 'absolute' ||
          css.writingMode !== 'horizontal-tb' || css.transform !== 'none' ||
          css.backgroundColor !== 'rgba(0, 0, 0, 0)' || css.backgroundImage !== 'none' ||
          css.boxShadow !== 'none' || parseFloat(css.borderTopWidth) || parseFloat(css.borderLeftWidth) ||
          parseFloat(css.borderRightWidth) || parseFloat(css.paddingTop) ||
          row.matches('a,button,[contenteditable]')) return;
      const gap = row.offsetTop - above.offsetTop - above.offsetHeight;
      if (gap <= 0 || gap > 3 * parseFloat(css.fontSize) ||
          row.offsetLeft >= above.offsetLeft + above.offsetWidth ||
          above.offsetLeft >= row.offsetLeft + row.offsetWidth) return;
      const range = document.createRange();
      range.selectNodeContents(row);
      const before = range.getBoundingClientRect();
      const original = row.style.cssText;
      // 连续短行沿用上一行已经补齐的范围，避免斜拖跳出文字列。
      const left = row.offsetLeft - above.offsetLeft;
      const right = above.offsetWidth - left - row.offsetWidth;
      const spaces = [['top', gap, css.marginTop]];
      if (!row.nextElementSibling && row.parentElement === document.body &&
          !parseFloat(css.paddingBottom) && !parseFloat(css.borderBottomWidth)) {
        const rest = height - row.offsetTop - row.offsetHeight;
        if (rest > 0) spaces.push(['bottom', rest, css.marginBottom]);
      }
      if (left >= 0 && right >= 0 &&
          !parseFloat(css.paddingLeft) && !parseFloat(css.paddingRight)) {
        spaces.push(['left', left, css.marginLeft], ['right', right, css.marginRight]);
      }
      for (const [side, space, margin] of spaces) {
        if (!space) continue;
        row.style.setProperty('padding-' + side, space + 'px', 'important');
        row.style.setProperty('margin-' + side, ((parseFloat(margin) || 0) - space) + 'px', 'important');
      }
      const after = range.getBoundingClientRect();
      // 缩放后的 WebView 可能仅因浮点舍入使文字框高度相差约 0.00006 CSS px。
      if (['x', 'y', 'width', 'height'].some(k => Math.abs(before[k] - after[k]) > 0.001))
        row.style.cssText = original;
      else expanded.set(row, original);
    };
    document.addEventListener('selectionchange', () => {
      const s = getSelection();
      if (!s || s.isCollapsed) {
        for (const [row, original] of expanded) row.style.cssText = original;
        expanded.clear();
        return;
      }
      const row = s.focusNode?.parentElement;
      extend(row);
      extend(row?.nextElementSibling);
    });
  }
  const restoreDrag = () => {
    const drag = grip?.drag ?? down?.drag;
    if (!drag) return;
    if (!drag.range && !drag.moved) drag.origin ??= selected();
    if (!drag.edge || !drag.moved) return;
    // 原生长按越过绝对定位行尾会改选文档起点，并尝试将错误端点滚入屏幕。
    const {range, x, y} = drag;
    const s = getSelection();
    const current = s.rangeCount && s.getRangeAt(0);
    if (!current || range.compareBoundaryPoints(Range.START_TO_START, current) ||
        range.compareBoundaryPoints(Range.END_TO_END, current)) {
      s.setBaseAndExtent(range.startContainer, range.startOffset, range.endContainer, range.endOffset);
    }
    if (scrollX !== x || scrollY !== y) scrollTo(x, y);
  };
  if (ios) {
    document.addEventListener('selectionchange', restoreDrag);
    document.addEventListener('scroll', restoreDrag);
  }
  const updateRange = (drag, dx, dy) => {
    const {edge, range, origin} = drag;
    // 手柄横拖偏到行间时，WebKit 可能直接返回句末。沿原行命中，跨行后再按实际落点取字。
    const y = edge.y + (Math.abs(dy) < edge.height ? 0 : dy);
    const caret = document.caretRangeFromPoint(edge.x + dx, y);
    if (caret?.startContainer.nodeType !== 3) return;
    const r = caret.getBoundingClientRect();
    if (!r.height || y < r.top || y > r.bottom || Math.abs(edge.x + dx - r.left) > r.height) return;
    const node = caret.startContainer, offset = caret.startOffset;
    if (origin) {
      // 长按连续拖选以原词为锚。向左下方跨行时，落点在原文中仍然靠后。
      const side = origin.comparePoint(node, offset);
      drag.range = origin.cloneRange();
      if (side < 0) drag.range.setStart(node, offset);
      if (side > 0) drag.range.setEnd(node, offset);
      return;
    }
    const anchor = range.cloneRange();
    anchor.collapse(!edge.start);
    if (anchor.comparePoint(node, offset) !== (edge.start ? -1 : 1)) return;
    if (edge.start) range.setStart(node, offset);
    else range.setEnd(node, offset);
  };
  const dragPage = (press, p, e) => {
    const {drag} = press;
    const dx = p.x - press.x, dy = p.y - press.y;
    if (!drag.moved && Math.hypot(dx, dy) < 8) return;
    if (!drag.moved && !drag.range) {
      drag.origin ??= selected();
      if (drag.origin) {
        drag.range = drag.origin.cloneRange();
        drag.edge = {x: press.x, y: press.y, height: handle(drag.range, true).height};
      }
    }
    drag.moved = true;
    if (e?.cancelable) e.preventDefault();
    if (!drag.edge) return scrollTo(drag.x - dx, drag.y - dy);
    if (drag.origin) loupe?.postMessage([p.x, p.y]);
    updateRange(drag, dx, dy);
    restoreDrag();
  };
  // 系统手柄可能只向网页派发按下，直到下一笔才补发旧抬手。
  // 重抓命中时只跟踪宿主这一笔，网页事件仍负责首次长按、平移和菜单。
  if (ios) {
    window[Symbol.for('fbooks.fixedGrip')] = (phase, x, y) => {
      if (phase === 'start') {
        grip = null;
        const range = wide() && selected();
        const edge = range && handleAt({x, y}, range);
        if (!edge) return false;
        menu?.postMessage([]);
        grip = {x, y, drag: {range, edge, x: scrollX, y: scrollY}};
        return true;
      }
      if (!grip) return false;
      if (phase !== 'cancel') dragPage(grip, {x, y});
      if (phase === 'move' && grip.drag.moved) {
        loupe?.postMessage([x, grip.drag.edge.y + y - grip.y]);
      }
      if (phase !== 'move') {
        if (grip.drag.moved) loupe?.postMessage([]);
        const ending = grip;
        grip = null;
        if (down?.drag?.edge) down = null;
        if (phase === 'end' && ending.drag.moved) finishDrag(ending);
      }
      return true;
    };
  }
  // WebKit 在绝对定位的行间会将原生拖选临时移到文档开头。选词和后续拖动
  // 由同一触点控制，仍用 WebKit 分词、显示系统选区，并保留轻点高亮的复制菜单。
  const beginDrag = (e, press) => {
    const range = selected();
    const edge = range && handleAt(press, range);
    const drag = {x: scrollX, y: scrollY, range, edge};
    press.drag = drag;
    if (!e.cancelable) return;
    if (range) {
      if (edge && Math.abs(press.y - edge.y) > edge.height / 2) e.preventDefault();
      return;
    }
    if (blocked(e)) return;
    const hit = document.caretRangeFromPoint(press.x, press.y);
    if (hit?.startContainer.nodeType !== 3 || typeof hit.expand !== 'function') return;
    const r = hit.getBoundingClientRect();
    if (!r.height || press.y < r.top || press.y > r.bottom || Math.abs(press.x - r.left) > r.height) return;
    const offset = Math.max(0, hit.startOffset - (press.x < r.left ? 1 : 0));
    hit.setStart(hit.startContainer, offset);
    hit.collapse(true);
    hit.expand('word');
    if (hit.collapsed || !hit.toString().trim()) return;
    e.preventDefault();
    setTimeout(() => {
      if (down !== press || drag.moved) return;
      drag.origin = hit;
      const selection = getSelection();
      selection.setBaseAndExtent(hit.startContainer, hit.startOffset, hit.endContainer, hit.endOffset);
      // 第三个值只标记首次选中，放大镜跟随期间不重复触发触感。
      if (!selection.isCollapsed) loupe?.postMessage([press.x, press.y, 1]);
    }, 500);
  };
  document.addEventListener('touchstart', e => {
    hideLoupe();
    if (menu && !grip && selected()) menu.postMessage([]);
    down = e.touches.length === 1 ? {...point(e.touches[0]), time: e.timeStamp} : null;
    if (ios && down && wide()) beginDrag(e, down);
    if (!down) first = null;
    pinch = null;
    if (e.touches.length === 2 && getSelection()?.isCollapsed) {
      const p = pair(e.touches);
      if (p.distance > 0) pinch = {anchor: local(p), unit: factor / p.distance};
    }
  }, {passive: !ios});
  document.addEventListener('touchmove', e => {
    if (grip && e.touches.length === 1) {
      if (e.cancelable) e.preventDefault();
      return;
    }
    if (down?.drag && e.touches.length === 1) return dragPage(down, point(e.touches[0]), e);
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
  document.addEventListener('touchcancel', () => {
    hideLoupe();
    first = down = pinch = null;
  });
  const finishDrag = ending => {
    // WebKit 在松手后仍可能提交原生选区，保留到本帧绘制结束。
    down = ending;
    first = null;
    requestAnimationFrame(() => {
      if (down !== ending) return;
      restoreDrag();
      requestAnimationFrame(() => {
        if (down !== ending) return;
        restoreDrag();
        showMenu();
        down = null;
      });
    });
  };
  document.addEventListener('touchend', e => {
    hideLoupe();
    pinch = null;
    // 带选区平移时没有活动端点，仍需在滚动提交后按新位置恢复菜单。
    if (down?.drag?.range && down.drag.moved) return finishDrag(down);
    if (down?.drag?.origin) showMenu();
    const p = point(e.changedTouches[0]);
    if (ios || !down || blocked(e) || e.timeStamp - down.time > 300 ||
        Math.hypot(p.x - down.x, p.y - down.y) > 10) {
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
    if (!ios && e.button === 0 && e.timeStamp - lastTouchZoom > 400 && !blocked(e)) {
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
    if (grip?.drag.moved) loupe?.postMessage([]);
    if (menu && selected()) menu.postMessage([]);
    hideLoupe();
    first = down = grip = pinch = null;
    layout(1);
    return [1];
  };
  return window[key](args);
})
