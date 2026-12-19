// 由宿主传入已校验的数字偏移。按 DOM 顺序查找首个可见字符，像素不作为进度。
((seek) => {
  const body = document.body;
  if (!body || body.querySelector('input,textarea,select,[contenteditable]')) return null;
  // 与 EPUB 转换器一致，首个标题单独展示，含公式时仍属于正文。
  const heading = body.querySelector('h1,h2,h3');
  const title = heading && !heading.querySelector('math') ? heading : null;
  const walker = document.createTreeWalker(body, NodeFilter.SHOW_TEXT);
  const nodes = [];
  let text = '', count = 0, length = 0;
  for (let n = walker.nextNode(); n; n = walker.nextNode()) {
    length += n.length;
    if (++count > 4096 || length > 262144) return null;
    if (title && title.contains(n)) continue;
    nodes.push([n, text.length]);
    text += n.data;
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
    const r = box(n, seek-base, seek-base+1);
    if (!r.width || !r.height) return null;
    const mode = getComputedStyle(n.parentElement).writingMode;
    const dx = mode === 'vertical-rl' ? r.right - w : mode === 'vertical-lr' ? r.left : 0;
    window.scrollBy({left:dx,top:mode === 'horizontal-tb' ? r.top : 0,behavior:'instant'});
    if (!visible(box(n, seek-base, seek-base+1))) return null;
  }
  let budget = 8192;
  function first(n, lo, hi) {
    if (--budget < 0 || lo >= hi || !visible(box(n,lo,hi))) return -1;
    if (hi-lo === 1) {
      if (/[\s\uFFFC\uDC00-\uDFFF]/.test(n.data[lo])) return -1;
      return getComputedStyle(n.parentElement).visibility === 'visible' ? lo : -1;
    }
    const mid = (lo+hi) >> 1;
    const left = first(n,lo,mid);
    return left >= 0 ? left : first(n,mid,hi);
  }
  for (const [n,base] of nodes) {
    const i = first(n,0,n.length);
    if (i >= 0) return [text,base+i,window.scrollX,window.scrollY,w,h];
  }
  return null;
})