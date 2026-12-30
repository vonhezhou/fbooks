// 由宿主传入已校验的数字偏移。按 DOM 顺序查找首个可见字符，像素不作为进度。
(function locate(seek, verifyOnly = false) {
  const body = document.body;
  if (!body || body.querySelector('input,textarea,select,[contenteditable]')) return null;
  const pages = document.head?.querySelector('style[data-fbooks-pages]');
  // 只对普通横排启用多栏。用正文自身作为滚动容器，不改动文本节点和选区。
  if (Number.isInteger(seek?.page)) {
    const action = seek.page;
    if (action === 0) {
      if (pages) {
        const anchor = pages.anchor;
        window.removeEventListener('resize', pages.layout);
        pages.remove();
        body.scrollLeft = 0;
        if (anchor != null) locate(anchor);
      }
      return [0];
    }
    if (pages) {
      if (action === 1) return [1];
      if (!window.getSelection()?.isCollapsed) return null;
      const end = body.scrollWidth - pages.width;
      const x = body.scrollLeft;
      if ((action === -1 && x < 1) || (action === 2 && x >= end - 1)) return [0];
      const index = Math.round(x / pages.width);
      body.scrollLeft = action === -2 ? end
        : (index + (action === 2 ? 1 : -1)) * pages.width;
      pages.anchor = null;
      locate(-1);
      return [1];
    }
    if (action !== 1 || !document.head || !window.visualViewport ||
        [document.documentElement, body].some(el => {
          const css = getComputedStyle(el);
          return css.writingMode !== 'horizontal-tb' || css.direction !== 'ltr';
        })) return null;
    const before = locate(-1);
    if (!before) return null;
    const style = document.createElement('style');
    style.setAttribute('data-fbooks-pages', '');
    style.anchor = before[3] === 0 ? 0 : before[1];
    style.layout = () => {
      const scale = parseFloat(getComputedStyle(body).zoom) || 1;
      // Android 上 innerWidth 会随缩放后的内容扩张，反过来撑宽下一次排版。
      // 用布局视口计算整数栏距，兼容未声明 doctype 的原书。
      const root = document.compatMode === 'BackCompat' ? body : document.documentElement;
      const width = Math.floor(root.clientWidth / scale);
      const height = Math.floor(root.clientHeight / scale);
      if (!width || !height) return;
      style.width = width;
      style.height = height;
      style.textContent =
        'html { margin:0!important; padding:0!important; overflow:hidden!important; }' +
        'body { box-sizing:border-box!important; margin:0 auto!important; padding:12px!important;' +
        'border:0!important; max-width:none!important; max-height:none!important;' +
        'width:' + width + 'px!important; height:' + height + 'px!important;' +
        // WebKit 在栏宽为 auto 时可能仍按单个长页布局。栏宽扣除左右各 12px 内边距。
        'overflow:hidden!important; columns:' + (width - 24) + 'px 1!important; column-fill:auto!important;' +
        'column-gap:24px!important; scroll-behavior:auto!important; }' +
        // 短表尽量整表换页，长表优先在行间分页，保留浏览器对超高内容的分割能力。
        'table,tr { break-inside:avoid!important; }' +
        'img,svg { max-width:100%!important; max-height:100%!important; object-fit:contain; }';
      if (style.anchor != null) locate(style.anchor);
    };
    document.head.appendChild(style);
    style.layout();
    if (body.scrollHeight > Math.max(style.height, body.clientHeight) + 1 || !style.width) {
      locate({page:0});
      return null;
    }
    window.addEventListener('resize', style.layout);
    return [1];
  }
  // 让正文重新排版，保留书中不同元素的字号比例和已有高亮。复位时还原作者样式。
  if (Number.isInteger(seek?.fontScale)) {
    const percent = seek.fontScale;
    if (percent < 80 || percent > 200 || !document.head) return null;
    document.head.querySelector('style[data-fbooks-scale]')?.remove();
    if (percent !== 100) {
      const style = document.createElement('style');
      style.setAttribute('data-fbooks-scale', '');
      style.textContent = 'body { zoom:' + percent + '%!important; }';
      document.head.appendChild(style);
    }
    pages?.layout();
    return [percent];
  }
  // 只在 head 覆盖颜色。不要重载、重写正文或清空已有的 Highlight 范围。
  if (Array.isArray(seek) && seek.length === 1) {
    const id = seek[0];
    const palette = [null, ['#fff', '#000'], ['#e8e7e2', '#000'],
      ['#f5f1e8', '#333'], ['#242424', '#e0e0e0']];
    if (!Number.isInteger(id) || id < 0 || id >= palette.length || !document.head) return null;
    document.head.querySelector('style[data-fbooks-theme]')?.remove();
    if (id) {
      const [paper, ink] = palette[id];
      const style = document.createElement('style');
      style.setAttribute('data-fbooks-theme', '');
      style.textContent =
        'html,body { background-color:' + paper + '!important; color:' + ink + '!important; }' +
        'body :not(svg,svg *,img,math,math *) { background-color:transparent!important; color:' + ink + '!important; }' +
        'body a[href],body a[href] * { color:' + (id === 4 ? '#93c5fd' : '#134da2') + '!important; text-decoration:underline; }';
      document.head.appendChild(style);
    }
    return [id];
  }
  let point;
  if (Array.isArray(seek) && seek.length === 2) {
    const viewport = window.visualViewport;
    if (!viewport || viewport.offsetLeft || viewport.offsetTop ||
        !window.getSelection()?.isCollapsed) return null;
    const x = seek[0] * viewport.width / 100000;
    const y = seek[1] * viewport.height / 100000;
    const element = document.elementFromPoint(x, y);
    if (!element || element.closest('a,button')) return null;
    const image = element.getAttribute('data-fbooks-image');
    if (image !== null) return [Number(image)];
    point = {x, y, element};
  }
  // 与 EPUB 转换器一致，首个标题单独展示，含公式时仍属于正文。
  const heading = body.querySelector('h1,h2,h3');
  const title = heading && !heading.querySelector('math') ? heading : null;
  const walker = document.createTreeWalker(body, NodeFilter.SHOW_TEXT);
  const nodes = [];
  let text = '', count = 0, length = 0, section = 0;
  for (let n = walker.nextNode(); n; n = walker.nextNode()) {
    length += n.length;
    if (++count > 4096 || length > 262144) return null;
    // 样式和 SVG 插图内部文字不占标准正文的偏移，仍计入原有扫描预算。
    if ((title && title.contains(n)) ||
        n.parentElement?.closest('style,script,template,svg,title')) {
      if (n.length) section++;
      continue;
    }
    nodes.push([n, text.length, section]);
    text += n.data;
  }
  // 选区和高亮复用定位的文本节点表，不能改写正文或插入标记节点。
  if (seek === -2) {
    const selection = window.getSelection();
    if (!selection || selection.rangeCount !== 1 || selection.isCollapsed) return null;
    const r = selection.getRangeAt(0);
    const a = nodes.find(([n]) => n === r.startContainer);
    const b = nodes.find(([n]) => n === r.endContainer);
    if (!a || !b || a[2] !== b[2] || (title && r.intersectsNode(title))) return null;
    const start = a[1] + r.startOffset, end = b[1] + r.endOffset;
    if (r.toString() !== text.slice(start, end)) return null;
    return [text, start, end];
  }
  if (Array.isArray(seek)) {
    if (!window.CSS || !CSS.highlights || !window.Highlight) return null;
    const colors = ['#ffc83d', '#70c989', '#70b5ef', '#f28bb4'];
    const names = colors.map((_, i) => 'fbooks-' + i);
    // 按视口比例命中实际绘制的行框。跨行空白、链接和已有选区不触发编辑。
    if (seek.length === 2) {
      const {x, y, element} = point;
      const hits = [];
      for (const name of names) {
        const group = CSS.highlights.get(name);
        if (!group) continue;
        for (const r of group) {
          if (!r.intersectsNode(element)) continue;
          const contains = rect => x >= rect.left && x < rect.right &&
                                   y >= rect.top && y < rect.bottom;
          if (!contains(r.getBoundingClientRect()) ||
              !Array.from(r.getClientRects()).some(contains)) continue;
          const a = nodes.find(([n]) => n === r.startContainer);
          const b = nodes.find(([n]) => n === r.endContainer);
          if (!a || !b) return null;
          hits.push([a[1] + r.startOffset, b[1] + r.endOffset]);
          if (hits.length === 2) break;
        }
        if (hits.length === 2) break;
      }
      return hits;
    }
    const groups = colors.map(() => new Highlight());
    let painted = 0;
    function at(offset) {
      let lo = 0, hi = nodes.length;
      while (lo < hi) {
        const mid = (lo + hi) >> 1;
        const [n, base] = nodes[mid];
        if (base + n.length <= offset) lo = mid + 1;
        else hi = mid;
      }
      return nodes[lo];
    }
    for (let i = 0; i < seek.length; i += 3) {
      const start = seek[i], end = seek[i+1], group = groups[seek[i+2]];
      if (!group || start >= end || end > text.length) continue;
      // 规范正文相邻的两字可能隔着整幅 SVG，不能把图内文字一起涂亮。
      const [a, x, firstSection] = at(start), [b, y, lastSection] = at(end - 1);
      if (firstSection !== lastSection) continue;
      const r = document.createRange();
      r.setStart(a, start - x);
      r.setEnd(b, end - y);
      if (title && r.intersectsNode(title)) continue;
      group.add(r);
      painted++;
    }
    if (painted && !document.head.querySelector('style[data-fbooks-highlights]')) {
      const style = document.createElement('style');
      style.setAttribute('data-fbooks-highlights', '');
      style.textContent = names.map((name, i) =>
        '::highlight(' + name + ') { background-color:' + colors[i] + '80; }').join('');
      document.head.appendChild(style);
    }
    names.forEach((name, i) => {
      if (groups[i].size) CSS.highlights.set(name, groups[i]);
      else CSS.highlights.delete(name);
    });
    return [painted];
  }
  const range = document.createRange();
  const viewport = window.visualViewport;
  if (!viewport || viewport.offsetLeft !== 0 || viewport.offsetTop !== 0) return null;
  const w = viewport.width, h = viewport.height;
  function box(n, start, end) {
    range.setStart(n,start);
    range.setEnd(n,end);
    return range.getBoundingClientRect();
  }
  function visible(r) {
    return r.width > 0 && r.height > 0 && r.right > 0 && r.left < w &&
           r.bottom > 0 && r.top < h;
  }
  if (seek >= 0) {
    const entry = nodes.find(([n, base]) => seek >= base && seek < base + n.length);
    if (!entry) return null;
    const [n, base] = entry;
    const start = seek - base;
    const code = n.data.codePointAt(start);
    if (code >= 0xd800 && code <= 0xdfff) return null;
    const end = start + (code > 0xffff ? 2 : 1);
    const r = box(n, start, end);
    if (!r.width || !r.height) return null;
    if (verifyOnly) {
      if (!visible(r)) return null;
    } else if (pages) {
      const rect = body.getBoundingClientRect();
      const column = (r.left - rect.left) / rect.width + body.scrollLeft / pages.width;
      body.scrollLeft = Math.floor(column) * pages.width;
    } else {
      const mode = getComputedStyle(n.parentElement).writingMode;
      const dx = mode === 'vertical-rl' ? r.right - w : mode === 'vertical-lr' ? r.left : 0;
      // WebKit 会在下一帧才纠正章末越界滚动，提前限制位移以保持首字回执一致。
      let dy = 0;
      if (mode === 'horizontal-tb') {
        const root = document.scrollingElement;
        dy = root ? Math.min(r.top, root.scrollHeight - root.clientHeight - window.scrollY) : r.top;
      }
      window.scrollTo({left:window.scrollX+dx,top:window.scrollY+dy,behavior:'instant'});
    }
    if (!visible(box(n, start, end))) return null;
  }
  let budget = 8192;
  function first(n, lo, hi) {
    if (--budget < 0 || lo >= hi || !visible(box(n,lo,hi))) return -1;
    // UTF-16 偏移仍按码元计数，测量和二分都保持代理对完整。
    const width = n.data.codePointAt(lo) > 0xffff ? 2 : 1;
    if (hi-lo === width) {
      if (/[\s\uFFFC\uDC00-\uDFFF]/.test(n.data[lo])) return -1;
      return getComputedStyle(n.parentElement).visibility === 'visible' ? lo : -1;
    }
    let mid = (lo+hi) >> 1;
    if (n.data.codePointAt(mid - 1) > 0xffff) mid++;
    const left = first(n,lo,mid);
    return left >= 0 ? left : first(n,mid,hi);
  }
  for (const [n,base] of nodes) {
    const i = first(n,0,n.length);
    if (i >= 0) {
      if (pages) {
        // 读取视口不覆盖显式定位，避免连续缩放或旋转时逐页向前漂移。
        if (!verifyOnly && (seek >= 0 || pages.anchor == null)) pages.anchor = seek >= 0 ? seek : base+i;
        return [text,base+i,body.scrollLeft,0,w,h];
      }
      return [text,base+i,window.scrollX,window.scrollY,w,h];
    }
  }
  return null;
})
