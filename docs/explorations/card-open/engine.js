const IMG = __IMG__, PATHS = __PATHS__, RECTS = __RECTS__;
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v)), mix = (a, b, t) => a + (b - a) * t;
const ramp = (v, a, b) => { const t = clamp((v - a) / (b - a)); return t * t * (3 - 2 * t); };
const grey = w => { const c = Math.round(w * 255); return `rgb(${c},${c},${c})`; };

/* rest places, all measured from the app's own drawing */
const CARD = { x: 24, y: 174, w: 327, h: 457.8 }, PAGE = { x: 24, y: 220, w: 327, h: 470 };
const RISE = PAGE.y - CARD.y, GROW = PAGE.h - CARD.h;
const G = { deck: .06, card: .13, page: .098, plate: .149, tile: .2, key: .18 };
const WORD0 = { x: 56, y: 248.75, s: 44 }, WORD1 = { x: 34, y: 158.72, s: 40 };

/* the app's springs: duration and bounce as in SwiftUI, kick = initialVelocity */
class Val {
  constructor(x = 0) { this.x = x; this.v = 0; this.to = x; this.d = .3; this.b = 0; this.q = null; }
  go(to, d = .3, b = 0, delay = 0, kick = 0) { this.q = { to, d, b, kick, at: delay }; if (delay <= 0) this.fire(); return this; }
  fire() { const q = this.q; this.q = null; this.to = q.to; this.d = q.d; this.b = q.b; const push = q.kick * (q.to - this.x); if (Math.abs(push) > Math.abs(this.v) || push * this.v < 0) this.v = push; }
  step(h) {
    if (this.q && (this.q.at -= h) <= 0) this.fire();
    const k = (2 * Math.PI / this.d) ** 2, c = 4 * Math.PI * (1 - this.b) / this.d;
    this.v += (-k * (this.x - this.to) - c * this.v) * h; this.x += this.v * h;
  }
}

const make = (tag, parent, cls, style) => { const e = tag === 'svg' || tag === 'path' || tag === 'g' ? document.createElementNS('http://www.w3.org/2000/svg', tag) : document.createElement(tag); if (cls) e.setAttribute('class', cls); if (style) Object.assign(e.style, style); parent.append(e); return e; };
const put = (e, x = 0, y = 0, s = 1, r = 0) => { e.style.transform = `translate(${x.toFixed(3)}px,${y.toFixed(3)}px)${r ? ` rotate(${r.toFixed(3)}deg)` : ''}${s !== 1 ? ` scale(${s.toFixed(5)})` : ''}`; };
const show = (e, o) => { e.style.opacity = o < .002 ? 0 : o > .998 ? 1 : o.toFixed(4); e.style.visibility = o < .002 ? 'hidden' : 'visible'; };
const soft = (e, b) => { e.style.filter = b > .12 ? `blur(${b.toFixed(2)}px)` : 'none'; };
const pic = (parent, name, x, y, w, h) => { const r = RECTS[name] || [0, 0, w, h]; const e = make('img', parent); e.src = IMG[name]; e.alt = ''; Object.assign(e.style, { left: (x ?? r[0]) + 'px', top: (y ?? r[1]) + 'px', width: (w ?? r[2]) + 'px', height: (h ?? r[3]) + 'px' }); e.at = r; return e; };
const box = (parent, r, fill, radius) => make('div', parent, '', { left: r.x + 'px', top: r.y + 'px', width: r.w + 'px', height: r.h + 'px', background: fill, borderRadius: (radius || 0) + 'px' });

/* every phone starts from the same deck and the same page; a concept only decides how they connect */
class Phone {
  constructor(host, concept) {
    this.host = host; this.c = concept; this.scr = make('div', host, 'scr'); const s = this.scr;
    this.under = make('div', s, 'lay'); this.mid = make('div', s, 'lay'); this.top = make('div', s, 'lay');
    this.far = pic(this.under, 'far', 0, 150); this.near = pic(this.under, 'near', 0, 150);
    for (const e of [this.far, this.near]) e.style.transformOrigin = `50% ${CARD.h + 24}px`;
    this.deck = {}; for (const n of ['lead', 'title', 'plus', 'cards', 'shuffle', 'study']) this.deck[n] = pic(this.under, 'd-' + n);
    this.tint = box(this.under, { x: 0, y: 0, w: 375, h: 812 }, grey(G.page));
    this.discs = { x: box(this.under, { x: 20, y: 52, w: 44, h: 44 }, grey(G.tile), 22), edit: box(this.under, { x: 311, y: 52, w: 44, h: 44 }, grey(G.tile), 22) };
    for (const n of ['lead', 'title', 'plus', 'cards', 'shuffle', 'study']) this.under.append(this.deck[n]);
    this.surface = make('div', this.mid, 'lay');
    this.plate = pic(this.surface, 'p-plate'); this.cast = pic(this.surface, 'cast', 0, 150);
    this.face = box(this.surface, CARD, grey(G.card)); this.grain = pic(this.face, 'grain', 0, 0); this.light = pic(this.face, 'light', 0, 0);
    this.face.style.clipPath = `path("${PATHS.card}")`;
    this.keys = {}; for (const n of ['x', 'ask', 'save', 'edit']) this.keys[n] = pic(this.top, 'p-' + n);
    this.tile = pic(this.top, 'p-tile'); this.tabs = [0, 1, 2].map(i => pic(this.top, 'p-tab' + i)); this.dots = pic(this.top, 'p-dots');
    this.meaning = pic(this.top, 'c-meaning', CARD.x + RECTS['c-meaning'][0], CARD.y + RECTS['c-meaning'][1]);
    this.def = pic(this.top, 'p-top'); this.lines = [[539, 27], [566, 28], [608, 29], [637, 30]].map(([y, h]) => { const r = RECTS['p-foot'], l = make('div', this.top, 'line', { left: r[0] - 6 + 'px', top: y + 'px', width: r[2] + 12 + 'px', height: h + 'px' }); pic(l, 'p-foot', 6, r[1] - y); return l; });
    this.word = make('svg', this.top, 'word'); this.word.setAttribute('viewBox', '0 0 375 812');
    this.glyphs = PATHS.w44.map(g => { const p = make('path', this.word); p.setAttribute('d', g.d); return p; });
    this.speaker = pic(this.top, 'p-speaker');
    this.strip = make('img', s, 'strip'); this.strip.src = IMG.strip; this.strip.alt = ''; this.dot = make('div', s, 'dot');
    concept.build?.(this);
    this.full = pic(s, 'p-full'); this.full.style.zIndex = 5; show(this.full, 0); this.strip.style.zIndex = 6; this.dot.style.zIndex = 7;
    new ResizeObserver(() => { s.style.transform = `scale(${host.clientWidth / 375})`; }).observe(host);
    this.reset();
  }
  reset() { this.t = 0; this.open = false; this.touch = { x: 190, y: 430 }; this.press = new Val(1); this.calm = new Val(0); this.v = {}; this.c.start(this.v); this.flash = 0; }
  down(x, y) { this.at = { x, y }; if (!this.open) { this.press.go(.98, .2); this.c.down?.(this, x, y); } }
  up(x, y) {
    this.press.go(1, .2);
    const hitX = x < 90 && y < 120, onCard = x > 24 && x < 351 && y > 174 && y < 632;
    if (!this.open && onCard) { this.open = true; this.touch = { x, y }; if (opt.calm) this.calm.go(1, .16); else this.c.open(this.v, this.touch, this); }
    else if (this.open && hitX) { this.open = false; if (opt.calm) this.calm.go(0, .16); else this.c.close(this.v, this.touch, this); }
    else this.c.cancel?.(this);
  }
  step(h) { this.t += h; this.press.step(h); this.calm.step(h); for (const k in this.v) { const v = this.v[k]; if (Array.isArray(v)) v.forEach(e => e.step(h)); else v.step(h); } this.c.step?.(this, h); }

  /* one line of text, letters from the app's own font outlines */
  setWord(fn) { this.glyphs.forEach((p, i) => { const g = fn(i); p.setAttribute('transform', `translate(${g.x.toFixed(3)} ${g.y.toFixed(3)}) scale(${(g.s / 44).toFixed(5)})`); p.setAttribute('fill', grey(g.ink ?? .88)); p.style.opacity = g.o ?? 1; }); }
  wordAt(w, dx = 0, dy = 0) {
    const s = mix(44, 40, w), x = mix(WORD0.x, WORD1.x, w) + dx, y = mix(WORD0.y, WORD1.y, w) + dy;
    this.setWord(i => ({ x: x + mix(PATHS.w44[i].x, PATHS.w40[i].x, w), y, s, ink: mix(1, .88, w) }));
    const r = RECTS['p-speaker'], k = s / 40; put(this.speaker, x + (r[0] - WORD1.x) * k - r[0], y + (r[1] - WORD1.y) * k - r[1]); show(this.speaker, ramp(w, .55, 1));
  }
  pile(o, dy = 0, spread = 0) { put(this.far, 0, 22 + dy + spread * 2, 1 - 72 / 327); put(this.near, 0, 11 + dy + spread, 1 - 36 / 327); show(this.far, o); show(this.near, o); }
  chrome(o, until = .42) { for (const n in this.deck) show(this.deck[n], 1 - ramp(o, 0, n === 'title' ? .4 : until)); }
  /* the card itself: always solid; the grain and the light leave as the page's flat grey arrives */
  card(o, y = RISE * o) {
    const press = this.press.x, q = clamp(o), pc = [CARD.x + CARD.w / 2, CARD.y + CARD.h / 2];
    this.surface.style.transformOrigin = `${pc[0]}px ${pc[1]}px`; this.surface.style.transform = press !== 1 ? `scale(${press.toFixed(5)})` : 'none';
    this.face.style.transform = `translate(0,${y.toFixed(3)}px) scale(1,${(1 + GROW * o / CARD.h).toFixed(5)})`; this.face.style.transformOrigin = '0 0'; this.face.style.background = grey(mix(G.card, G.plate, q));
    show(this.face, 1); show(this.grain, 1 - q); show(this.light, 1 - q); put(this.cast, 0, y); show(this.cast, 1 - q);
    this.plate.style.transformOrigin = '50% 34px'; this.plate.style.transform = `translate(0,${(y - RISE).toFixed(3)}px) scale(1,${((CARD.h + GROW * o + 88) / (PAGE.h + 88)).toFixed(5)})`; show(this.plate, q);
  }
  meaningAt(o, y = 0) {
    const out = 1 - ramp(o, 0, .42), s = mix(1, 28 / 30, o); this.meaning.style.transformOrigin = '0 0';
    put(this.meaning, -8 * o, (RISE - 75.5) * o + y, s); show(this.meaning, out); soft(this.meaning, out > 0 && out < .99 ? 3 * (1 - out) : 0);
  }
  bodyAt(o, y = -RISE * (1 - o)) {
    const back = ramp(o, .42, .92), b = back > 0 && back < .99 ? 3 * (1 - back) : 0;
    for (const e of [this.def, ...this.lines]) { put(e, 0, y); show(e, back); soft(e, b); e.style.maskImage = e.style.webkitMaskImage = 'none'; }
  }
  /* writes a line from left to right behind a soft edge */
  write(e, p) { show(e, p > .004 ? 1 : 0); const m = p > .996 ? 'none' : `linear-gradient(90deg,#000 ${(p * 130 - 30).toFixed(2)}%,transparent ${(p * 130).toFixed(2)}%)`; e.style.maskImage = e.style.webkitMaskImage = m; }
  keysAt(o) {
    const kx = (n, deck, dx) => { for (const e of [this.keys[n], this.discs[n]]) { e.style.transformOrigin = '50% 50%'; put(e, dx * (1 - o), 2 * (1 - o), mix(48 / 44, 1, o)); } show(this.discs[n], o > .002 ? 1 : 0); show(this.keys[n], ramp(o, .34, .85)); deck.style.transformOrigin = '50% 50%'; put(deck, -dx * o, -2 * o, mix(1, 44 / 48, o)); };
    kx('x', this.deck.lead, 2); kx('edit', this.deck.plus, -2); show(this.deck.lead, 1 - ramp(o, 0, .5)); show(this.deck.plus, 1 - ramp(o, 0, .6));
    for (const n of ['ask', 'save']) { put(this.keys[n]); show(this.keys[n], ramp(o, .4, .95)); }
  }
  footAt(o, dy = -GROW * (1 - o)) { const f = ramp(o, .4, .95); for (const e of [this.tile, ...this.tabs]) { put(e, 0, dy); show(e, f); } put(this.dots); show(this.dots, f); }
  draw() {
    if (opt.calm) { this.c.start(this.idle = this.idle || {}); const keep = this.v; this.v = this.idle; this.c.draw(this); this.v = keep; show(this.full, clamp(this.calm.x)); }
    else { show(this.full, 0); this.c.draw(this); }
  }
}

/* small WebGL helper: one full-screen quad, premultiplied output */
class Shader {
  constructor(parent, frag, scale = 2) {
    const c = this.canvas = make('canvas', parent, 'gl'); c.width = 375 * scale; c.height = 812 * scale; this.scale = scale;
    const gl = this.gl = c.getContext('webgl2', { premultipliedAlpha: true, alpha: true, preserveDrawingBuffer: true, antialias: false }); if (!gl) return;
    const sh = (type, src) => { const s = gl.createShader(type); gl.shaderSource(s, src); gl.compileShader(s); if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(s)); return s; };
    const p = this.p = gl.createProgram(); gl.attachShader(p, sh(gl.VERTEX_SHADER, '#version 300 es\nin vec2 a; void main(){ gl_Position = vec4(a, 0., 1.); }'));
    gl.attachShader(p, sh(gl.FRAGMENT_SHADER, '#version 300 es\nprecision highp float; out vec4 o; uniform float px; vec2 here(){ return vec2(gl_FragCoord.x, ' + c.height + '. - gl_FragCoord.y) / px; }\n' + frag)); gl.linkProgram(p); gl.useProgram(p);
    gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW); gl.enableVertexAttribArray(0); gl.bindAttribLocation(p, 0, 'a'); gl.vertexAttribPointer(gl.getAttribLocation(p, 'a'), 2, gl.FLOAT, false, 0, 0);
    this.loc = {}; this.units = 0; this.set('px', scale);
  }
  set(name, ...v) { const gl = this.gl, l = this.loc[name] ??= gl.getUniformLocation(this.p, name); gl['uniform' + v.length + 'f'](l, ...v); }
  texture(name, source) { const gl = this.gl, u = this.units++; gl.activeTexture(gl.TEXTURE0 + u); gl.bindTexture(gl.TEXTURE_2D, gl.createTexture()); gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, true); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, source); for (const k of ['MIN_FILTER', 'MAG_FILTER']) gl.texParameteri(gl.TEXTURE_2D, gl['TEXTURE_' + k], gl.LINEAR); for (const k of ['WRAP_S', 'WRAP_T']) gl.texParameteri(gl.TEXTURE_2D, gl['TEXTURE_' + k], gl.CLAMP_TO_EDGE); gl.uniform1i(gl.getUniformLocation(this.p, name), u); }
  draw() { this.gl.drawArrays(this.gl.TRIANGLES, 0, 3); }
}
