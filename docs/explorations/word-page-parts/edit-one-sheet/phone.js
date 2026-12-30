/* ---- the phone. It only draws ---- */
class Phone {
  constructor(host) {
    const S = this.S = el('scr'), add = (to, cls, style = '', html = '') => { const e = el(cls, style, html); to.append(e); return e; }; host.innerHTML = ''; host.append(S); this.pressed = null;
    const W = this.world = add(S, 'layer'); [['s-x', 20], ['s-ask', 207], ['s-save', 259], ['s-edit', 311]].forEach(([g, x]) => add(W, 'top', `left:${x}px`, sym(g, 36))); add(W, 'a word', 'transform:translate(34px,120px)', 'Sanguine' + sym('s-speaker', 40)); add(W, 'a said', 'transform:translate(34.5px,171px)', '<b>SANGG</b>-win');
    this.left = add(W, 'plate side', 'left:-302px'); add(W, 'plate side', 'left:363px'); const C = add(W, 'plate', 'left:24px;top:240px;width:327px;height:471px'); this.head = add(C, 'a head', 'transform:translate(22px,28px)', `<img src="${IMG.motif}" width="28" height="28" alt=""><b>Definition<span></span></b>`); this.n = this.head.querySelector('span');
    this.ex = add(C, 't a e'); this.dots = add(C, 'a dots', '', '<i></i>'.repeat(4));
    this.d = add(S, 't a d'); this.e = add(S, 't a e'); this.e.style.width = '285px'; this.car = add(S, 'a car');
    const B = this.sheet = add(S, 'sheet'); this.grab = add(B, 'a grab'); this.rows = {}; for (const k in BASE) this.rows[k] = add(B, 'nm a' + (k === 'del' ? ' red' : ''), '', `<b>${BASE[k]}</b>` + (k === 'deck' ? `<b class="a">${DECKED}</b><i class="a tk">${sym('tick', 32)}</i>` : ''));
    this.names = NAMES.map(([a, b]) => add(B, 'nm a', '', `<i class="a ar">${sym('turn', 28)}</i><i class="a sp">${star(18)}</i><b>${a}</b><b class="a">${b}</b>`));
    this.kb = add(S, 'a kb', `background-image:url(${IMG.keyboard})`, `<div class="ret">${sym('tick', 34)}</div>`); this.ok = add(S, 'a ok', '', sym('tick', 36)); this.toast = add(S, 'a toast', '', `${sym('trash', 72)}<p>Deleted</p><u>Undo</u>`); add(S, 'status', `background-image:url(${IMG.status})`); this.dot = add(S, 'a finger');
  }
  push(id) { if (this.pressed === id) return 1; let v = 0; for (const [u, k] of this.m.taps) if (k === id) v = Math.max(v, this.t < u ? sm(win(this.t, u - .12, u)) : 1 - OUT(win(this.t, u, u + .22))); return v; }
  landed(x, wrote, t, calm) { return t < wrote || t - wrote > 1.4 ? esc(x) : x.split(' ').map((w, n) => { const p = 1 - (1 - win(t - wrote, n * .02, n * .02 + .5)) ** 3; return `<span class="w" style="opacity:${p.toFixed(3)};${calm ? '' : `transform:translateY(${(6 * (1 - p)).toFixed(2)}px);filter:blur(${(5 * (1 - p)).toFixed(2)}px)`}">${esc(w)}</span>`; }).join(' '); }
  draw(m, t, calm) {
    this.m = m; this.t = t; const at = calm ? k => k.goal(t) : k => k.at(t), s = m.s(t), d = m.def(s), f = cl(m.fog.at(t)), hi = cl(m.hi.at(t)), kb = cl(at(m.kb), 0, 1.02), gone = cl(m.gone.at(t));
    /* the page and its card: one layer, one blur */
    show(this.world, 1 - FOG * f); soft(this.world, BLUR * f); show(this.left, s.at ? 1 : 0); text(this.n, `${s.at + 1} of ${s.defs.length}`); const x = d.ex.at(-1), many = d.ex.length; text(this.ex, lit(x)); move(this.ex, 24, 440 - tall('e', x)); show(this.ex, 1 - gone); [...this.dots.children].forEach((i, n) => { i.style.display = many > 1 && n < many ? '' : 'none'; i.style.background = rgb(n === many - 1 ? 224 : 77); }); move(this.dots, 297, 440 - tall('e', x) / 2 - (many * 16 - 10) / 2);
    /* the sentence: it changes, it never moves */
    const th = cl(m.think.at(t)), D = this.d; text(D, this.landed(d.text, s.wrote, t, calm)); D.style.color = rgb(mix(143, 230, hi)); show(D, (1 - .6 * th) * (1 - gone) * (s.field === 'e' && s.kb ? 1 - .45 * cl(m.car.at(t)) : 1)); soft(D, 1.5 * th + (calm ? 0 : 6 * gone)); move(D, TX, DEF);
    const ey = DEF + tall('d', d.text) + 16, ev = cl(m.exs.at(t)); show(this.e, ev); text(this.e, s.draft ? lit(s.draft) : `<span class="hint">${HINT}</span>`); move(this.e, TX, ey + (calm ? 0 : 6 * (1 - ev))); soft(this.e, calm ? 0 : 4 * (1 - ev)); this.ey = ey;
    { const on = cl(m.car.at(t)), e = s.field === 'e', q = caretAt(e ? 'e' : 'd', e ? s.draft ?? '' : d.text, s.cur), blink = t - s.keyAt < .5 || (t - s.keyAt) % 1.06 < .53; show(this.car, blink ? on : 0); move(this.car, TX - 1 + q.x, (e ? ey : DEF) + q.y); this.car.style.height = q.h + 'px'; }
    /* the sheet. What is in it hangs from its top edge and moves with it */
    const sh = at(m.sh), H = Math.max(60, at(m.H)), pull = m.pull.at(t), y = (calm ? 0 : (H + 28) * (1 - sh)) + (pull > 0 ? pull : -14 * (1 - Math.exp(pull / 60))), B = this.sheet, on = calm ? cl(m.sh.at(t)) : sh > .002 ? 1 : 0; show(B, on); this.top = SB - H + y; if (this.h !== H) { this.h = H; B.style.height = H.toFixed(2) + 'px'; } B.style.transform = `translate(8px,${this.top.toFixed(2)}px)`;
    if (on) {
      const L = cl(calm ? m.lvl.at(t) : at(m.lvl)), W = cl(calm ? m.work.at(t) : at(m.work)), X = cl(m.out.at(t)); show(this.grab, 1 - W);
      for (const k in this.rows) { const e = this.rows[k], i = s.rows.indexOf(k), rw = k === 'rw', o = i < 0 ? 0 : rw ? 1 - X : 1 - win(L, 0, .36), p = this.push(k); show(e, o); soft(e, calm ? 0 : 6 * (1 - o)); move(e, 40, TOP + ROW * Math.max(0, i), 1 - .03 * p); if (k !== 'del') e.style.color = rgb(mix(mix(196, 230, p), 112, rw ? L : 0)); }
      { const [a, b, c] = this.rows.deck.children; show(a, s.decked ? 0 : 1); show(b, s.decked ? 1 : 0); show(c, s.decked ? 1 : 0); }
      this.names.forEach((e, i) => { const me = i === s.pick, inn = win(L, .38, .97), o = inn * (me ? 1 : 1 - X), p = this.push('n' + i), [ar, sp, a, b] = e.children, w = me ? W : 0; show(e, o); soft(e, calm ? 0 : 6 * (1 - o)); move(e, 40, mix(TOP + ROW * (i + 1), (ONE - ROW) / 2, w), 1 - .03 * p); show(ar, 1 - win(w, 0, .5)); show(a, 1 - win(w, .1, .55)); show(b, win(w, .4, .9)); if (!calm) { soft(a, 5 * win(w, .1, .55)); soft(b, 5 * (1 - win(w, .4, .9))); } show(sp, win(w, .4, .9) * (calm ? 1 : .72 + .28 * Math.cos(Math.PI * t / .7))); e.style.color = rgb(mix(196, 230, Math.max(p, w))); });
    }
    move(this.kb, 0, calm ? KT : mix(812, KT, kb)); show(this.kb, calm ? cl(m.kb.at(t)) : kb > .003 ? 1 : 0); const ok = cl(m.ok.at(t)); show(this.ok, ok); move(this.ok, 311, 52, (.94 + .06 * ok) * (1 - .06 * this.push('ok')));
    const tv = m.toast.at(t); show(this.toast, tv); soft(this.toast, calm ? 0 : 8 * (1 - cl(tv))); move(this.toast, 103.5, 322, calm ? 1 : .92 + .08 * tv); const fo = cl(m.fo.at(t)); show(this.dot, fo); move(this.dot, m.fx.at(t), m.fy.at(t), mix(1.25, 1, fo));
  }
  /* what is at this place */
  hit(x, y) {
    const { m, t } = this, s = m.s(t), d = m.def(s); if (m.toast.goal(t) && Math.abs(x - 187.5) < 84 && Math.abs(y - 406) < 84) return 'toast'; const low = DEF + tall('d', d.text) + 12, word = y > DEF - 12 && y < low && x < TX + 285;
    if (!s.on) return x > 24 && x < 351 && y > 240 && y < 711 ? word ? 'word' : 'card' : null; if (Math.hypot(x - 333, y - 74) < 32) return 'ok'; if (s.busy) return null;
    if (s.kb && y > KT) return x > 280 && y > KT + 206 && y < KT + 262 ? 'ret' : 'kb'; if (!s.kb && y > this.top - 6) { const i = Math.floor((y - this.top - TOP) / ROW); return s.lvl ? i === 0 ? 'rw' : NAMES[i - 1] ? 'n' + (i - 1) : 'sheet' : s.rows[i] ?? 'sheet'; }
    if (word) return 'word'; return s.draft !== null && y > this.ey - 10 && y < this.ey + 60 ? 'line' : 'fog';
  }
}
