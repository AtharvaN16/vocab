/* one whole phone, drawn from Sim.pose() */
const img = (n, w, h, css = '') => `<img src="${IMG[n]}" alt="" draggable="false" style="width:${w}px;height:${h}px;${css}">`;
class Phone {
  constructor(host, k) {
    host.style.setProperty('--k', k); host.innerHTML = `<div class="scr">
      <div class="deck"><div class="chrome">${img('deck-bare', 375, 812)}</div><div class="pile">${img('deck-pile', 375, 812)}</div><div class="bm">${[0, 1, 2].map(i => img('bm-' + i, 60, 60)).join('')}</div>
        <div class="card"><div class="face"></div><div class="dot"></div></div></div>
      <div class="fog"></div>
      <div class="sheet"><div class="tt"><b>Drag here to save</b><b>Drop on a collection</b><b>Save to</b></div><div class="rows"></div><div class="foot"></div></div>
      <div class="held"><div class="face"></div><i></i></div>
      <div class="toast"></div><div class="hap"></div><div class="tip"></div></div>`;
    const q = s => host.querySelector(s); this.el = { scr: q('.scr'), deck: q('.deck'), pile: q('.pile'), bm: q('.bm'), card: q('.card'), dot: q('.dot'), chrome: q('.chrome'), fog: q('.fog'), sheet: q('.sheet'), tt: [...host.querySelectorAll('.tt b')], rows: q('.rows'), foot: q('.foot'), held: q('.held'), ring: q('.held i'), toast: q('.toast'), hap: q('.hap'), tip: q('.tip') };
  }
  fill(rows) { if (this.names === rows) return; this.names = rows; this.el.rows.innerHTML = rows.map((r, i) => `<div class="row" style="top:${i * STEP_H}px">${img(`row-${r}-off`, W, ROW_H)}${img(`row-${r}-on`, W, ROW_H)}</div>`).join(''); this.rows = [...this.el.rows.children]; }
  draw(s) {
    this.fill(s.rows); const p = s.pose(), e = this.el, set = (el, o) => { for (const k in o) el.style[k] = o[k]; }, blur = b => b > .05 ? `blur(${b.toFixed(2)}px)` : 'none';
    set(e.chrome, { opacity: 1 - s.chrome.x, filter: blur(8 * clamp(s.chrome.x / .4)) });
    set(e.pile, { opacity: p.pile, transform: `translateY(${p.pull}px)` });
    set(e.card, { opacity: p.deck.a, transform: `translate(${HX}px, ${HY + p.deck.y}px) scale(${p.deck.s})`, filter: blur(p.deck.b) });
    set(e.dot, { opacity: clamp(s.mark.x * 1.6), transform: `scale(${.5 + .5 * s.mark.x})` });
    const q = p.q; set(e.bm, { opacity: q * (1 - p.fog) * s.bm.x, transform: `translateY(${18 * (1 - q) - 12 * p.fog}px) scale(${(.5 + .5 * q) * (s.armed || s.lifted ? 1.1 : 1)})`, filter: blur(4 * Math.max(1 - q, p.fog) + 2 * (1 - s.bm.x)) });
    const [a, b, c] = e.bm.children, on = s.armed || s.lifted; a.style.opacity = 1 - q; b.style.opacity = on ? 0 : q; c.style.opacity = on ? q : 0;
    set(e.deck, { filter: blur(8 * p.fog) }); e.fog.style.opacity = .7 * p.fog;
    const top = 812 - p.v, clip = TOP * (1 - s.open.x); set(e.sheet, { transform: `translateY(${top}px)`, visibility: p.v > .5 ? 'visible' : 'hidden', clipPath: `inset(${clip}px 0 ${Math.max(0, top + FULL - EDGE)}px 0 round 32px)` });
    const tt = s.title.x, o = s.open.x; [[(1 - tt) * (1 - o), 8 * tt], [tt * (1 - o), -8 * (1 - tt)], [o, 0]].forEach(([k, y], i) => set(e.tt[i], { opacity: k, transform: `translateY(${y}px)`, filter: blur(4 * (1 - k)) }));
    e.foot.style.top = `${EDGE - top - 36}px`; e.foot.style.opacity = s.shown && !s.open.x ? 1 : 0;
    e.rows.style.transform = `translateY(${ROWS - s.scroll}px)`; e.rows.parentElement.style.setProperty('--hide', s.scroll > 1 ? 1 : 0);
    this.rows.forEach((r, i) => { const k = s.show[i].x, lit = s.lit === i; set(r, { opacity: k, transform: `translateY(${-12 * (1 - k)}px) scale(${lit || s.on === i ? s.press.x : 1})`, filter: blur(4 * (1 - k)) }); r.classList.toggle('lit', lit); r.classList.toggle('on', s.on === i); });
    const h = p.held; set(e.held, h ? { visibility: 'visible', opacity: h.a, transform: `translate(${h.x - W / 2}px, ${h.y - H / 2}px) scale(${h.s})`, filter: blur(h.b / Math.max(.2, h.s)) } : { visibility: 'hidden' });
    if (h) e.ring.style.boxShadow = `inset 0 0 0 ${1.5 / Math.max(.1, h.s)}px rgba(69,69,69,${clamp(h.ring)})`;
    set(e.toast, { opacity: s.toastA.x, transform: `scale(${.92 + .08 * s.toast.x})`, filter: blur(8 * (1 - clamp(s.toast.x))) });
    if (s.on !== null && this.said !== s.rows[s.on]) { this.said = s.rows[s.on]; e.toast.innerHTML = img('toast-' + this.said, 232, 232); e.dot.style.backgroundImage = `url(${IMG[`row-${this.said}-off`]})`; }
    const f = s.finger; set(e.tip, f ? { opacity: s.down, transform: `translate(${f.x}px, ${f.y}px) scale(${1.25 - .25 * s.down})` } : { opacity: 0 });
    const t = s.taps.filter(t => t.t <= s.now).at(-1), u = t ? (s.now - t.t) / .45 : 2; set(e.hap, f && u < 1 ? { opacity: (1 - u) * [0, .45, .8, 1][t.power], borderWidth: [0, 1.5, 2.5, 5][t.power] + 'px', transform: `translate(${f.x}px, ${f.y}px) scale(${1 + OUT(u) * [0, .4, .7, .7][t.power]})` } : { opacity: 0 });
  }
}
