// The display is broken: below about 71% of its height it shows noise, and coloured lines stand between 73% and 85% of its width.
// Clear are a large area on the left (0 to LEFT) and a narrow strip on the right (from RIGHT to the edge), both down to DOWN. These are shares of the screen.
//
// <script src="top-two-thirds.js" data-strip></script>, straight after <title>: the page uses both areas.
//   The phones go in the large area, .panel (options and controls) goes in the strip. Inside such a page:
//   clearArea.width, .height     the size of the large area; use these, not innerWidth and innerHeight
//   clearArea.show(view, {...})   one big phone, all the versions small beside it, and the words about the chosen one
//   clearArea.place, .fit       the same for a page that has its own big phone and grid of small ones
//   html.strip in CSS           only when both areas are there; without it (narrow window) the page keeps its own layout
// <script src="top-two-thirds.js"></script>, without data-strip: the whole page sits in the large area, up to 30% smaller if it does not fit.
// When the display is fixed, empty this file. Pages must therefore test window.clearArea before they use it.
(() => {
  const DOWN = 0.7, LEFT = 0.732, RIGHT = 0.857, NEED = 180;
  const wants = document.currentScript.hasAttribute('data-strip'), Q = new URLSearchParams(location.search);
  if (self !== top) {
    if (!Q.has('framed')) return;
    if (Q.has('strip')) return strip();
    const tell = () => { const d = document.scrollingElement; if (d) parent.postMessage({ need: d.scrollHeight, has: innerHeight }, '*'); };
    addEventListener('load', () => { tell(); setTimeout(tell, 400); new ResizeObserver(tell).observe(document.body); });
    addEventListener('resize', () => requestAnimationFrame(tell));
    return;
  }

  document.write('<body style="margin:0;background:#0a0a0a;overflow:hidden"><plaintext hidden>');
  const frame = document.createElement('iframe');
  let scale = 1, room = '', before = null, done = false, again = false, sides = null;
  const load = n => { frame.src = location.href.split('#')[0] + (location.search ? '&' : '?') + 'framed=' + n + (sides ? `&left=${sides.left}&strip=${sides.strip}` : '') + location.hash; };
  frame.allow = 'autoplay; fullscreen';
  frame.style.cssText = 'display:block;border:0;transform-origin:0 0;opacity:0';
  const show = () => { frame.style.opacity = 1; };
  const fit = () => {
    const near = (v, bar) => v < 0 || v > bar ? v : 0;
    const zoom = devicePixelRatio > 1.2 ? devicePixelRatio / 2 : 1;
    const x0 = near(screen.availLeft || 0, 80), low = near(screen.availTop || 0, 80) + screen.height * DOWN;
    const tall = Math.max(300, Math.floor(innerHeight - Math.max(0, screenY + outerHeight - low) / zoom));
    const at = share => Math.floor(innerWidth - (screenX + outerWidth - x0 - screen.width * share) / zoom);
    const left = Math.min(innerWidth, at(LEFT)), right = at(RIGHT) + 1, two = wants && left >= 640 && innerWidth - right >= NEED;
    const wide = two ? innerWidth : Math.max(Math.min(innerWidth, 640), left);
    if (!!sides !== two || (two && (sides.left !== left || sides.strip !== right))) {
      const was = sides; sides = two ? { left, strip: right } : null;
      if (was && two) frame.contentWindow.postMessage(sides, '*'); else if (frame.src) load(1);
    }
    if (wide + 'x' + tall !== room) { room = wide + 'x' + tall; scale = 1; before = null; done = false; }
    Object.assign(frame.style, { width: Math.floor(wide / scale) + 'px', height: Math.floor(tall / scale) + 'px', transform: `scale(${scale})` });
  };
  addEventListener('message', e => {
    if (e.source !== frame.contentWindow) return;
    if (e.data === 'ready') return show();
    if (sides || !e.data?.need || Math.abs(e.data.has - parseInt(frame.style.height)) > 1) return;
    const extra = e.data.need / e.data.has - 1;
    if (extra >= 0.03 && !done) {
      if (before && extra > before.extra * 0.7) { scale = before.scale; done = true; return fit(); }
      if (scale > 0.7) { before = { scale, extra }; scale = Math.max(0.7, scale / (1 + extra)); return fit(); }
      done = true;
    }
    if (scale < 1 && !again) { again = true; load(2); } else show();
  });
  fit();
  load(1);
  document.body.prepend(frame);
  setTimeout(show, 3000);
  frame.onload = () => frame.contentWindow.focus();
  addEventListener('focus', () => frame.contentWindow.focus());
  addEventListener('resize', fit);
  setInterval(fit, 1000);

  function strip() {
    const root = document.documentElement, make = (tag, cls, text) => { const e = document.createElement(tag); e.className = cls; if (text) e.textContent = text; return e; };
    let area = { left: +Q.get('left'), strip: +Q.get('strip') };
    const place = () => { root.style.setProperty('--left', area.left + 'px'); root.style.setProperty('--strip', area.strip + 'px'); };
    root.classList.add('strip'); place();
    addEventListener('message', e => { if (e.source !== parent || !e.data?.strip) return; area = e.data; place(); dispatchEvent(new Event('resize')); });
    addEventListener('load', () => parent.postMessage('ready', '*'));
    const css = make('style'); css.textContent = `
html.strip, html.strip body { height: 100vh; min-height: 0; margin: 0; padding: 0; overflow: hidden; }
html.strip main { display: block; position: absolute; left: 0; top: 0; width: var(--left); height: 100vh; min-height: 0; max-width: none; margin: 0; padding: 8px 16px; }
html.strip .panel { position: fixed; left: var(--strip); right: 10px; top: 0; bottom: 0; width: auto; height: auto; align-self: stretch; margin: 0; padding: 12px 0; background: none; display: flex; flex-direction: column; justify-content: flex-start; align-items: stretch; gap: 10px; overflow: hidden auto; scrollbar-width: none; }
html.strip .panel > * { flex: none; }
html.strip .panel .list { display: grid; grid-template-columns: minmax(0, 1fr); gap: 0; margin: 0; }
html.strip .panel .list button { font-size: 15px; line-height: 20px; min-height: 0; height: auto; padding: 6px 12px; text-align: left; font-weight: 600; border: 0; border-radius: 12px; background: none; color: #8c8c8c; cursor: pointer; }
html.strip .panel .list button[aria-pressed="true"] { background: #1e1e1e; color: #dadada; } html.strip .panel .lab { margin-bottom: 5px; }
html.strip #marks:has(> span:nth-child(3)) span { width: 2px; height: 6px; margin-top: 4px; border-radius: 1px; background: #8c8c8c; font-size: 0; } /* three or more names do not fit under the timeline: marks only */
html.strip .panel .list:has(> :nth-child(10)) button { font-size: 14px; line-height: 17px; padding: 4px 12px; border-radius: 9px; } /* ten or more names: smaller, so the timeline stays in view */
html.strip .panel .seg { flex-wrap: wrap; } html.strip .panel .seg button { font-size: 13px; height: 32px; min-height: 0; padding: 0 8px; white-space: nowrap; } html.strip .panel .seg.col button { height: auto; padding: 6px 12px; line-height: 18px; white-space: normal; }
.clear { height: 100%; display: grid; grid-template-columns: auto auto minmax(0, var(--words, 190px)); gap: 36px; justify-content: center; align-items: center; }
.clear-small { display: grid; grid-template-columns: repeat(var(--n), auto); gap: 12px 18px; }
.clear-small button { display: grid; gap: 6px; justify-items: center; padding: 0; min-height: 0; border: 0; background: none; font-family: inherit; cursor: pointer; font-size: 13px; font-weight: 600; line-height: 16px; color: #8c8c8c; }
.clear-small button[aria-pressed="true"] { color: #dadada; } .clear-small button[aria-pressed="true"] > :first-child { box-shadow: 0 0 0 2px #dadada; }
.clear > * { grid-area: auto !important; }
.clear .ph { position: relative; width: calc(375px * var(--k)); height: calc(812px * var(--k)); }
.clear-words { align-self: start; padding-top: 20px; } .clear-words h2 { margin: 0 0 8px; font-size: 20px; line-height: 24px; font-weight: 700; color: #dadada; } .clear-words p { margin: 0; font-size: 15px; line-height: 21px; color: #a6a6a6; text-wrap: pretty; }
`;
    document.head.append(css);
    window.clearArea = {
      get width() { return area.left; }, get height() { return innerHeight; },
      /* sizes for one big whole phone and count small ones beside it. tall: height of a small one in points. k: big, s: small, cols: columns of small ones. words: width of the text */
      fit(count, tall = 812, words = 190, most = .46) {
        const H = innerHeight - 16, k = H / 812, room = area.left - 32 - 375 * k - 36 * 2 - words; let s = 0, cols = 1;
        for (let c = 1; c <= count; c++) { const r = Math.ceil(count / c), v = Math.min((room - 18 * (c - 1)) / c / 375, (H - 22 * r - 12 * (r - 1)) / r / tall, most); if (v > s + .001) { s = v; cols = c; } }
        document.documentElement.style.setProperty('--words', words + 'px');
        return { k, s, cols };
      },
      /* for a page that already has a big phone and a grid of small ones (ids): small, big, note side by side, and the names of the small ones as options in the strip */
      place(live, grid, note) {
        const $ = i => document.getElementById(i) ?? document.querySelector('.' + i), box = make('div', 'clear');
        document.querySelector('main').append(box); box.append(...[grid, live, note].filter(Boolean).map($));
        if (!grid) { box.style.gridTemplateColumns = note ? 'auto minmax(0, 260px)' : 'auto'; return; }
        const list = make('div', 'list'), g = $(grid); document.querySelector('.panel').prepend(list);
        const same = () => list.replaceChildren(...[...g.querySelectorAll('.pick, .lab')].map(p => { if (p.matches('.lab')) return make('p', 'lab', p.textContent); const b = make('button', '', p.textContent.trim()); b.setAttribute('aria-pressed', p.getAttribute('aria-pressed') ?? 'false'); b.onclick = () => p.click(); return b; }));
        new MutationObserver(same).observe(g, { childList: true, subtree: true, attributes: true, attributeFilter: ['aria-pressed'] }); same();
      },
      /* ids: all versions. pick: the big one. put(host, id, k, big): makes a phone and returns it. name(id), line(id): words, or words(id): an element. choose(id): a small one was tapped.
         The big one is always the whole page, never a part of it, as large as the height allows. */
      show(view, o) {
        const { k: big, s: k, cols: n } = this.fit(o.ids.length);
        const box = make('div', 'clear'), small = make('div', 'clear-small'), wrap = make('div', 'clear-big'), words = make('div', 'clear-words');
        const phone = (host, k) => { const h = make('div', 'ph'); h.style.setProperty('--k', k); host.append(h); return h; };
        small.style.setProperty('--n', n);
        words.append(make('h2', '', o.name(o.pick)), o.words ? o.words(o.pick) : make('p', '', o.line(o.pick)));
        view.style.height = '100%'; view.style.minHeight = '0'; view.append(box); box.append(small, wrap, words);
        const first = o.put(phone(wrap, big), o.pick, big, true);
        o.ids.forEach(id => { const b = make('button', 'cell'); b.setAttribute('aria-pressed', id === o.pick); small.append(b); const h = phone(b, k); b.append(make('span', '', o.name(id))); b.onclick = () => o.choose(id); o.put(h, id, k, false); });
        return first;
      }
    };
  }
})();
