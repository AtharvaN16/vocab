const cl = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), mix = (a, b, t) => a + (b - a) * t, sm = x => (x = cl(x), x * x * (3 - 2 * x)), win = (x, a, b) => cl((x - a) / (b - a)), rad = Math.PI / 180;

/* One value over time. Any moment can be rebuilt, so the timeline runs both ways and a finger can take over anywhere. */
class Track {
  constructor(x) { this.x0 = x; this.ev = []; }
  state(t) { let x = this.x0, v = 0, on = null; for (const e of this.ev) { if (e.t > t) break; [x, v] = Track.step(on, x, v, e.t); on = e; if (e.k === 'x') { x = e.x; v = 0; } else if (e.v) v = e.v; } return Track.step(on, x, v, t); }
  at(t) { return this.ev.length ? this.state(t)[0] : this.x0; }
  add(e) { this.ev = this.ev.filter(o => o.t < e.t); this.ev.push(e); }
  go(t, to, r = .42, d = 1, v = 0) { this.add({ t, k: 's', to, r, d, v }); }
  set(t, x) { this.add({ t, k: 'x', x }); }
  cut(t) { this.ev = this.ev.filter(e => e.t <= t); }
  static step(e, x, v, t) {
    if (!e || e.k === 'x') return [x, 0]; const d = t - e.t; if (d <= 0) return [x, v];
    const w = 2 * Math.PI / e.r, a = x - e.to; if (e.d >= 1) { const b = v + w * a, f = Math.exp(-w * d); return [e.to + (a + b * d) * f, (b - w * (a + b * d)) * f]; }
    const z = e.d, o = w * Math.sqrt(1 - z * z), f = Math.exp(-z * w * d), c = Math.cos(o * d), s = Math.sin(o * d); return [e.to + f * (a * c + (v + z * w * a) / o * s), f * (v * c - (z * w * v + w * w * a) / o * s)];
  }
}

const el = (cls, html = '', style = '', tag = 'div') => { const e = document.createElement(tag); e.className = cls; e.innerHTML = html; e.style.cssText = style; return e; };
const add = (to, ...x) => { to.append(...x); return x[0]; };
const move = (e, x, y, s = 1, r = 0) => { e.style.transform = `translate3d(${x.toFixed(2)}px,${y.toFixed(2)}px,0)${r ? ` rotate(${r.toFixed(3)}deg)` : ''}${s !== 1 ? ` scale(${s.toFixed(4)})` : ''}`; };
const seen = (e, a) => { a = cl(a); e.style.opacity = a.toFixed(3); e.style.visibility = a < .004 ? 'hidden' : 'visible'; };
const soft = (e, px) => { e.style.filter = px > .15 ? `blur(${px.toFixed(2)}px)` : 'none'; };
const hex = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16)), blend = (a, b, t) => { const A = hex(a), B = hex(b); return `rgb(${A.map((x, i) => Math.round(mix(x, B[i], cl(t)))).join(',')})`; };
const sym = (n, s) => `<i class="g" style="width:${s}px;height:${s}px;--m:url(${IMG[n]})"></i>`;

/* ---- the word, as the app stores it ---- */
const LATIN_CHIP = `<span class="root"><svg viewBox="0 0 26 26" aria-hidden="true">${LATIN}</svg><b>Latin</b></span>`;
const line = ws => ws.map(w => w[0] === '*' ? `<b>${w.slice(1)}</b>` : w).join(', ');
const CARDS = [
  { k: 'def', name: 'Definition', of: '1 of 3', body: 'Cheerfully hopeful, even when things look bad.', foot: 'She stayed <b>sanguine</b> all through the trial.' },
  { k: 'def', name: 'Definition', of: '2 of 3', body: 'Of a deep blood red.', foot: 'A <b>sanguine</b> light filled the hall at dusk.' },
  { k: 'def', name: 'Definition', of: '3 of 3', body: 'Flushed with health.', foot: 'His <b>sanguine</b> face shone in the cold.' },
  { k: 'syn', name: 'Synonyms', body: line(['*Hopeful', 'buoyant', 'optimistic', '*confident']), low: 1 },
  { k: 'ant', name: 'Antonyms', body: line(['Despondent', 'gloomy']), low: 1 },
  { k: 'org', name: 'Origin', body: `From ${LATIN_CHIP} sanguis, blood, which was once thought to make people cheerful.`, low: 1 },
];
const TOPS = [225, 378, 483, 586, 705, 809], LEANS = [-3, 2.5, -2.5, 3, -3.5, 2.5], SIDE = [146, 230, 146, 230, 145, 230], CW = 244, CH = 351;
const label = c => `<img src="${IMG['m-' + c.k]}" alt=""><span>${c.name}</span>${c.of ? `<em>${c.of}</em>` : ''}`;

/* ---- parts every page has ---- */
const topKeys = () => { const e = el('a keys', ''); e.innerHTML = `<div class="status" style="background-image:url(${IMG.status})"></div>` + [['s-x', 20], ['s-ask', 207], ['s-save', 259], ['s-edit', 311]].map(([n, x]) => `<div class="key" style="left:${x}px">${sym(n, 32)}</div>`).join(''); return e; };
const heading = () => el('a word', `<span>Sanguine</span>${sym('s-speaker', 38)}`);
function pile() {
  const box = el('a pile'); box.cards = CARDS.map((c, n) => { const e = add(box, el('a pc paper', `<div class="lb">${label(c)}</div><div class="bd${c.low ? ' low ' + c.k : ''}">${c.body}</div>`)); e.style.left = SIDE[n] - CW / 2 + 'px'; e.style.top = TOPS[n] + 'px'; e.style.transform = `rotate(${LEANS[n]}deg)`; return e; }); return box;
}
const veils = root => { const a = add(root, el('a veil up')), b = add(root, el('a veil down')); return { up: a, down: b }; };
const finger = root => add(root, el('a finger'));

class Phone {
  constructor(host, concept, big) {
    host.innerHTML = ''; this.host = host; this.C = concept; this.big = big; this.scr = add(host, el('scr')); this.paint = concept.build(this.scr, big, this); this.dot = finger(this.scr); this.reset();
  }
  reset() { this.v = Object.fromEntries(Object.entries({ fx: 187, fy: 400, fo: 0, ...this.C.vals }).map(([k, x]) => [k, new Track(x)])); this.buzz = []; this.marks = []; }
  at(k, t) { return this.v[k].at(t); }
  cut(t) { Object.values(this.v).forEach(x => x.cut(t)); this.buzz = this.buzz.filter(b => b[0] <= t); this.marks = this.marks.filter(m => m[0] <= t); }
  draw(t) { this.paint(k => this.v[k].at(t), t); const o = this.at('fo', t); move(this.dot, this.at('fx', t) - 23, this.at('fy', t) - 23, mix(1.25, 1, o)); seen(this.dot, o); }
  scene() { this.reset(); this.C.scene(this); this.len = this.C.len; }
  /* ---- a scripted hand ---- */
  say(t, name) { this.marks.push([t, name]); }
  tick(t, force = .5) { this.buzz.push([t, force]); }
  touch(t, x, y) { this.v.fx.set(t, x); this.v.fy.set(t, y); this.v.fo.set(t, 0); this.v.fo.go(t, 1, .16); }
  lift(t) { this.v.fo.go(t, 0, .2); }
  tap(t, x, y) { this.touch(t - .16, x, y); this.lift(t + .06); }
  /* the finger pulls a value part of the way, then a spring takes it on */
  swipe(t, key, from, to, { x = [290, 130], y = [520, 520], d = .24, far = .42, r = .5, z = .86 } = {}) {
    this.touch(t - .1, x[0], y[0]); const n = 16, e = u => u * u * (3 - 2 * u) * .55 + u * .45;
    for (let i = 1; i <= n; i++) { const u = e(i / n), T = t + d * i / n; this.v.fx.set(T, mix(x[0], x[1], u)); this.v.fy.set(T, mix(y[0], y[1], u)); this.v[key].set(T, mix(from, to, u * far)); }
    this.v[key].go(t + d + .001, to, r, z, (to - from) * far * .5 / d); this.lift(t + d);
  }
}
