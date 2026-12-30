/* ---- the phone. It only draws: every value comes from the film ---- */
const CROSS = '<svg width="13" height="13" viewBox="0 0 13 13" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round"><path d="M6.5 1v11M1 6.5h11"/></svg>';
const HEAD = { D: ['Definition', 'motif'], S: ['Synonyms', 'syn'], A: ['Antonyms', 'ant'] }, landed = (x, wrote, t, f) => wrote === undefined || t - wrote > 1.4 || t < wrote ? f(x) : x.split(' ').map((w, n) => { const p = 1 - (1 - win(t - wrote, n * .02, n * .02 + .5)) ** 3; return `<span class="w" style="opacity:${p.toFixed(3)};transform:translateY(${(6 * (1 - p)).toFixed(2)}px);filter:blur(${(5 * (1 - p)).toFixed(2)}px)">${esc(w)}</span>`; }).join(' ');
const synFlow = list => { const at = {}; let x = 0, y = 0; for (const w of list) { const n = wide('tl', w) + 12 + PLUS; if (x && x + n > 279) { x = 0; y += TILE + GAP; } at[w] = { x, y, w: n }; x += n + GAP; } return at; };
class Phone {
  constructor(host, id) {
    const S = this.S = el('scr'), F = FILM[id]; this.id = id; host.innerHTML = ''; host.append(S);
    const layer = (z, cls = '') => { const e = el('layer ' + cls, `z-index:${z}`); S.append(e); return e; }, head = to => { [['s-x', 20], ['s-ask', 207], ['s-save', 259], ['s-edit', 311]].forEach(([g, x]) => to.append(el('top', `left:${x}px`, sym(g, 36)))); to.append(el('a word', 'transform:translate(34px,120px)', 'Sanguine' + sym('s-speaker', 40)), el('a said', 'transform:translate(34.5px,171px)', '<b>SANGG</b>-win')); };
    /* behind a sheet the page is the app's fog: 70 % page grey over a soft picture. The soft one is made once and only fades */
    this.page = layer(1); head(this.page); this.pile = layer(id === 'pile' ? 45 : 2); this.soft = layer(3, 'soft'); head(this.soft); this.veil = layer(id === 'pile' ? 46 : 4); this.veil.append(el('a over'), el('a under')); this.front = layer(id === 'pile' || id === 'drop' ? 50 : 30);
    this.cards = {}; this.ghost = {}; this.fronts = {}; for (const i of IDS) { this.cards[i] = this.card(i, this.pile); if (id !== 'pile' && i !== 'D2') this.ghost[i] = this.card(i, this.soft); } this.fronts.D2 = this.card('D2', this.front); if (id === 'pile') this.fronts.S = this.card('S', this.front);
    this.sheet = el('sheet', 'z-index:40'); S.append(this.sheet); this.p = {}; SHEET[id].build(this, this.sheet); if (id !== 'pile') this.sheet.append(this.grab = el('a grab')); else this.sheet.append(el('a grab'));
    this.kb = el('a kb', `z-index:60;background-image:url(${IMG.keyboard})`, `<div class="ret">${sym('tick', 34)}</div>`); S.append(this.kb);
    if (id === 'behind') { this.seg = el('a segm', 'z-index:61', '<i></i><b>Write</b><b>Change</b>'); S.append(this.seg); }
    this.ok = el('a ok', 'z-index:70', sym('tick', 36)); S.append(this.ok, el('status', `z-index:120;background-image:url(${IMG.status})`)); this.dot = el('a finger', 'z-index:200'); S.append(this.dot);
  }
  card(i, to) {
    const [name, pic] = HEAD[i[0]], d = i[0] === 'D', c = el('card', '', `<div class="a big"><div class="a head"><img src="${IMG[pic]}" width="28" height="28" alt=""><b class="a">${name}<span></span></b><b class="a">Shows in the deck</b></div><div class="t a ${d ? 'd' : 'o'}" style="left:24px;top:${d ? 72 : 71}px">${esc(TEXT[i] ?? WORDS[i])}</div></div><div class="a mini"><img src="${IMG[pic]}" width="18" height="18" alt=""><p>${esc(d ? TEXT[i] : name)}</p></div>`);
    [c.big, c.mini] = c.children; [c.head, c.text] = c.big.children; [, c.nm, c.tg] = c.head.children; c.n = c.nm.lastChild; c.id_ = i;
    if (i === 'D2') { c.ex = el('t a e', 'left:24px', lit(EXAMPLE)); c.car = el('a car'); c.big.append(c.ex, c.car); }
    if (i === 'S') { c.tiles = {}; SYN.forEach(w => { const e = el('a tile', '', `<div class="a pl">${CROSS}</div><div class="a tl">${w}</div>`); c.big.append(c.tiles[w] = e); }); }
    to.append(c); return c;
  }
  drawCard(c, m, t, o, z, at) {
    show(c, o); if (o < .004) return; const i = c.id_, k = at(m.c[i].k), H = at(m.c[i].H), mini = cl(at(m.c[i].mini)), open = cl(at(m.c[i].open)), press = 1 - .02 * m.c[i].s.at(t), w = 327 * k, h = H * k, hi = cl(m.c[i].hi.at(t)), S = c.style;
    const key = [w, h, mini].map(v => v.toFixed(2)).join(); if (c.key !== key) { c.key = key; S.width = w + 'px'; S.height = h + 'px'; S.borderRadius = mix(28 * k, 16, mini) + 'px'; S.background = rgb(mix(38, 46, mini)); c.big.style.transform = `scale(${k.toFixed(4)})`; c.mini.style.transform = `scale(${(w / 92).toFixed(4)})`; S.boxShadow = mini > .5 ? 'none' : ''; }
    S.zIndex = z; S.transform = `translate(${(at(m.c[i].x) - w / 2).toFixed(2)}px,${(at(m.c[i].y) - h / 2).toFixed(2)}px) rotate(${at(m.c[i].l).toFixed(3)}deg) scale(${press.toFixed(4)})`;
    show(c.big, 1 - win(mini, .12, .45)); show(c.mini, win(mini, .5, .88)); if (mini > .97) { if (i === 'D2') text(c.mini.lastChild, esc(m.text(t)[1])); return; }
    if (i[0] === 'D') { const n = m.now(t).indexOf(i) + 1, g = i === 'D2' ? cl(m.tag.at(t)) : 0; text(c.n, `${n} of 3`); show(c.nm, 1 - g); show(c.tg, g); } else show(c.tg, 0);
    c.text.style.color = rgb(mix(143, 224, hi));
    if (i === 'D2') {
      const [, x, cur, wrote] = m.text(t), th = cl(m.think.at(t)), e = c.text; text(e, landed(x, wrote, t, esc)); e.style.opacity = 1 - .6 * th; soft(e, 1.5 * th); show(c.ex, sm(win(open, .4, .95))); move(c.ex, 0, H - 31 - tall('e', EXAMPLE)); text(c.mini.lastChild, esc(x));
      const on = cl(m.car.at(t)), last = m.txt.findLast(q => q[0] <= t)[0], blink = t - last < .5 || (t - last) % 1.06 < .53, q = caretAt('d', x, cur); show(c.car, blink ? on : 0); if (on) { move(c.car, 23 + q.x, 72 + q.y); c.car.style.height = q.h + 'px'; }
    }
    if (i === 'S') { const v = sm(win(open, .4, .95)), gone = cl(at(m.gone)), a = synFlow(SYN), b = synFlow(SYN.filter(w => w !== 'Rosy')); show(c.text, 1 - win(open, .1, .5)); for (const w of SYN) { const e = c.tiles[w], p = a[w], q = b[w] ?? p; show(e, v * (w === 'Rosy' ? 1 - win(gone, 0, .5) : 1)); e.style.width = p.w + 'px'; move(e, 24 + mix(p.x, q.x, gone), 73 + mix(p.y, q.y, gone), w === 'Rosy' ? 1 - .1 * gone : 1); } }
  }
  /* reduced motion: things do not travel, they fade at the place where they end */
  draw(m, t, calm) {
    const at = calm ? k => k.goal(t) : k => k.at(t), f = cl(m.fog.at(t)), on = cl(m.on.at(t)), kb = cl(at(m.kb), 0, 1.02), sh = at(m.sh), H = Math.max(40, at(m.H)); this.m = m; this.t = t; this.calm = calm; this.at = at;
    show(this.page, 1 - f); if (this.id !== 'pile') show(this.pile, 1 - f * (m.f.D2.at(t) > .5 || f < .01 ? 1 : 1)); show(this.soft, .3 * f); show(this.veil, 1 - f);
    const order = m.now(t); for (const i of IDS) { const fr = m.f[i] ? cl(m.f[i].at(t)) : 0, top = this.id === 'pile' && at(m.c[i].open) > .02 ? 20 : 0, z = 1 + order.indexOf(i) + top; this.drawCard(this.cards[i], m, t, fr > .998 ? 0 : 1, z, at); if (this.ghost[i] && f > .003) this.drawCard(this.ghost[i], m, t, 1, z, at); if (this.fronts[i]) this.drawCard(this.fronts[i], m, t, sm(fr), i === 'D2' ? 1 : 2, at); }
    /* the small cards stay inside the sheet */
    if (this.id === 'pile') { const v = 8 * win(sh, .9, 1); this.pile.style.clipPath = v > .02 ? `inset(0 ${v.toFixed(2)}px 0 ${v.toFixed(2)}px)` : 'none'; }
    const ride = kb * ({ grows: DOWN, tools: -60, answers: -40 }[this.id] ?? 0), s = this.sheet.style, y = calm ? 0 : (H + 24) * (1 - sh); show(this.sheet, sh < .002 ? 0 : calm ? cl(m.sh.at(t)) : 1); if (this.h !== H) { this.h = H; s.height = H + 'px'; } s.transform = `translate(8px,${(SB - H + y - ride).toFixed(2)}px)`; if (sh > .002) SHEET[this.id].draw(this, m, t);
    move(this.kb, 0, calm ? KEYS : mix(812, KEYS, kb)); show(this.kb, calm ? cl(m.kb.at(t)) : kb > .003 ? 1 : 0); if (this.seg) { const g = cl(at(m.mode)), [i, a, b] = this.seg.children; show(this.seg, on); move(this.seg, 83.5, 421 + (calm ? 0 : 12 * (1 - on))); i.style.transform = `translateX(${(102 * g).toFixed(2)}px)`; a.style.color = rgb(mix(224, 143, g)); b.style.color = rgb(mix(143, 224, g)); }
    show(this.ok, on); move(this.ok, 311, 52, (.94 + .06 * on) * (1 - .06 * this.push('ok'))); const fo = cl(m.fo.at(t)); move(this.dot, m.fx.at(t), m.fy.at(t), mix(1.25, 1, fo)); show(this.dot, fo);
  }
  /* how far a key is pressed */
  push(id) { let v = 0; for (const [u, k] of this.m.taps) if (k === id) v = Math.max(v, this.t < u ? sm(win(this.t, u - .12, u)) : 1 - OUT(win(this.t, u, u + .22))); return v; }
  busy() { return this.m.busy.find(([a, b]) => this.t >= a && this.t < b + .9); }
  /* the app's names. The one you tap says what it does, the others go */
  names(list, x, y, pitch, seen) {
    const b = this.busy(), t = this.t; list.forEach((e, n) => { const on = b ? win(t, b[0], b[0] + .24) * (1 - win(t, b[1] + .3, b[1] + .6)) : 0, me = n === 1, out = me ? 0 : b ? sm(win(t, b[0], b[0] + .4)) * (1 - sm(win(t, b[1] + .35, b[1] + .8))) : 0; show(e, seen * (1 - out)); soft(e, this.calm ? 0 : 6 * out); move(e, x, y + n * pitch, 1 - .03 * this.push('n' + n)); if (me) { const [g, a, s, w] = e.children, d = t < (b?.[1] ?? 0) + .3 ? sm(on) : on; show(g, 1 - win(d, 0, .5)); show(a, 1 - win(d, 0, .5)); show(s, win(d, .4, 1) * (b && !this.calm ? .7 + .3 * Math.cos(Math.PI * (t - b[0]) / .7) : 1)); show(w, win(d, .4, 1)); } });
  }
  row(to, n) { const e = el('a name', '', `<i class="a" style="top:-4px;left:-8px;color:var(--ink4)">${sym('turn', 30)}</i><b class="a" style="left:28px">${NAMES[n]}</b>${n === 1 ? `<i class="a" style="left:0;top:3px">${star(16)}</i><b class="a" style="left:28px;color:var(--ink)">${BUSY}</b>` : ''}`); to.append(e); return e; }
  pill(to, x, y, w, name, ic, cls = '') { const e = el('a pill ' + cls, `left:${x}px;top:${y}px;width:${w}px`, (ic ? sym(ic, 30) : '') + `<b>${name}</b>`); to.append(e); return e; }
  field(to, y) { const e = el('a pill field', `left:16px;top:${y}px;width:327px`, star(16) + `<b>${ASK}</b>`); to.append(e); return e; }
}

/* ---- the six sheets. Measures are from the top left corner of the sheet, 359 wide ---- */
const SHEET = {
  tools: {
    build(P, s) {
      const label = (x, y) => s.append(el('a lab', `left:18px;top:${y}px`, x)), p = P.p; label('Order', 24); label('Rewrite', 110); label('Examples', 196);
      ['1', '2', '3'].forEach((n, i) => s.append(el('a disc' + (i === 1 ? ' on' : ''), `left:${16 + i * 52}px;top:50px`, n))); s.append(el('a disc', 'left:172px;top:50px', sym('plus', 34)));
      let x = 16; p.x = []; p.chips = NAMES.map((n, i) => { const w = Math.ceil(wide('kl', n)) + 32, e = el('a chip', `left:0;top:136px;width:${w}px`, `<b>${n}</b>${i === 1 ? `<span class="a bz">${star(16)}<b>${BUSY}</b></span>` : ''}`); p.x.push([x, w]); x += w + 8; s.append(e); return e; });
      s.append(el('a disc', 'left:16px;top:222px', sym('plus', 34))); x = 68; ['A sanguine light filled…', 'The flag was a sanguine…'].forEach(n => { const w = Math.ceil(wide('kl', n)) + 32; s.append(el('a chip', `left:${x}px;top:222px;width:${w}px`, `<b>${n}</b>`)); x += w + 8; });
      p.tiles = [['s-edit', 'Write'], ['look', 'Look up'], ['undo', 'Undo'], ['trash', 'Delete']].map(([g, n], i) => { const e = el('a tool' + (n === 'Delete' ? ' red' : ''), `left:${16 + i * 83.75}px;top:282px`, sym(g, 34) + `<b>${n}</b>`); s.append(e); return e; });
    },
    draw(P, m, t) {
      const p = P.p, b = P.busy(), go = b ? OUT(win(t, b[0] + .09, b[0] + .42)) * (1 - OUT(win(t, b[1] + .3, b[1] + .6))) : 0, out = b ? sm(win(t, b[0], b[0] + .13)) * (1 - sm(win(t, b[1] + .5, b[1] + .85))) : 0, bw = p.bw ??= Math.ceil(wide('kl', BUSY)) + 58;
      p.chips.forEach((e, i) => { const [x, w] = p.x[i], me = i === 1; show(e, me ? 1 : 1 - out); move(e, me ? mix(x, 16, P.calm ? +(go > .5) : go) : x, 0, 1 - .03 * P.push('n' + i)); if (me) { e.style.width = mix(w, bw, go) + 'px'; show(e.firstChild, 1 - win(go, 0, .5)); show(e.lastChild, win(go, .4, 1) * (b && !P.calm ? .75 + .25 * Math.cos(Math.PI * (t - b[0]) / .7) : 1)); } });
      p.tiles[2].style.color = rgb(mix(102, 224, m.txt.length > 1 && t > m.txt[2][0] ? 1 : 0));
    },
  },
  behind: {
    build(P, s) { P.p.n = NAMES.map((_, n) => P.row(s, n)); const w = 103.6; ['Order', 'Example', 'Delete'].forEach((n, i) => P.pill(s, 16 + i * (w + 8), 254, w, n, '', i === 2 ? 'red' : '')); },
    draw(P) { P.names(P.p.n, 24, 33, 56, 1); },
  },
  grows: {
    build(P, s) { const p = P.p; p.w = ['Rewrite', 'Example', 'Order', 'Delete'].map((n, i) => { const e = el('a barw' + (i === 3 ? ' red' : ''), `left:${8 + i * 85.75}px`, n); s.append(e); return e; }); p.n = NAMES.map((_, n) => P.row(s, n)); p.f = P.field(s, 240); },
    draw(P, m) { const p = P.p, g = cl(P.at(m.grow)), seen = sm(win(g, .35, .95)), y = P.calm ? 0 : 10 * (1 - g); p.w.forEach((e, i) => { show(e, 1 - win(g, 0, .4)); move(e, 0, 0, 1 - .03 * P.push('w' + i)); }); P.names(p.n, 24, 39 + y, 52, seen); show(p.f, seen * (P.busy() ? 0 : 1)); move(p.f, 0, y); show(P.grab, seen); },
  },
  pile: {
    build(P, s) { const p = P.p; p.well = el('a well', 'left:116px;top:24px'); p.tag = el('a tag', 'left:16px;top:145px', 'On the deck'); s.append(p.well, p.tag); p.a = [P.pill(s, 16, 172, 159.5, 'Rewrite', ''), P.pill(s, 183.5, 172, 159.5, 'Delete', '', 'red')]; p.b = P.pill(s, 16, 172, 327, 'Generate more', ''); },
    draw(P, m) { const p = P.p, w = cl(P.at(m.swap)); move(p.well, 200 * w, 0); show(p.well, Math.abs(w - .5) * 2); p.a.forEach(e => show(e, 1 - win(w, 0, .5))); show(p.b, win(w, .5, 1)); show(p.tag, sm(win(P.at(m.sh), .6, 1))); },
  },
  drop: {
    build(P, s) { const p = P.p; p.t = el('a ttl', '', 'Drop it on a place'); s.append(p.t); p.w = ['First in<br>the deck', 'Rewrite', 'New<br>example', 'Delete'].map((n, i) => { const e = el('a drop' + (i === 3 ? ' red' : ''), `left:${16 + (i % 2) * 167.5}px;top:${64 + (i >> 1) * 104}px`, `<b>${n}</b>`); s.append(e); return e; }); },
    draw(P, m, t) { const h = cl(m.hover.at(t)); P.p.w[0].style.background = rgb(mix(46, 72, h)); },
  },
  answers: {
    build(P, s) { const p = P.p; s.append(el('a lab2', 'left:18px;top:24px', 'Other texts')); p.r = [['Dark red.', 58, 52], ['Red like blood.', 118, 52], ['Of a deep, dark red, like blood or old wine.', 178, 76]].map(([x, y, h]) => { const e = el('a ans', `top:${y}px;height:${h}px`, '<i class="a sk"></i><b></b>'); e.x = x; s.append(e); return e; }); P.field(s, 266); },
    draw(P, m, t) { P.p.r.forEach((e, i) => { const wait = t < 2.6, sw = i === 1 && t >= 4.2, [sk, b] = e.children; e.style.transform = `scale(${1 - .03 * P.push('r' + i)})`; show(sk, wait ? P.calm ? .6 : .6 + .3 * Math.cos(Math.PI * (t - 1.4) / .7 - i * .5) : 1 - sm(win(t, 2.6, 2.85))); sk.style.width = [84, 128, 220][i] + 'px'; text(b, wait ? '' : sw ? landed('Of a deep blood red.', 4.2, t, esc) : landed(e.x, 2.6 + i * .07, t, esc)); }); },
  },
};
