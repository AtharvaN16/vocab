/* The sparkle's moment, eight ways. Everything else (pull, card, light, flight) is ../ask-backlight/sim.js. "k" is the lead move, 0 before the haptic and 1 after it. */
const KINDS = {
  today: ['Today', 'It gets a little bigger. The light stays at the edge of the screen.'],
  turn: ['Turn', 'It gets solid and turns once in place. This is the one on the branch.'],
  question: ['Question', 'You pull up a question mark. At the haptic its dot opens into the sparkle.'],
  lock: ['Lock', 'Four parts come together under your finger. At the haptic they close.'],
  stretch: ['Stretch', 'It is held between the two cards and gets long. At the haptic the cards let go of it.'],
  eclipse: ['Eclipse', 'The light is behind the sparkle too. It goes dark, and only its edge is lit.'],
  lamp: ['Lamp', 'The sparkle lights up first. The light then runs out from it, around the card.'],
  three: ['Three', 'Two small ones come out from behind it. They follow it up to the top.'],
};
const LEAD = { question: [.42, .28], lock: [.2, 0], stretch: [.36, .55], eclipse: [.4, 0], lamp: [.4, .35], three: [.38, .3] }, POP = { question: 1.3, lock: 1.32, stretch: 1.2, eclipse: 1.34, lamp: 1.3, three: 1.16 };
const HI = [224, 219, 240], MID = [168, 154, 204], LOW = [134, 119, 180], GREY = [143, 143, 143], rgb = (c, a = 1) => `rgba(${c.map(Math.round).join(',')},${a})`, blend = (a, b, p) => a.map((v, i) => mix(v, b[i], p));

class Moment extends Sim {
  constructor(kind) { super({ back: kind !== 'today', star: kind !== 'today' }); this.kind = kind; this.k = new Spring(); this.k2 = new Spring(); this.hook = new Tween(1); this.quick = 0; this.flash = 0; this.was = false; this.queue = 9; }
  cross() { super.cross(); if (this.pop.goal === 1.4 && POP[this.kind]) this.pop.goal = POP[this.kind]; }
  step(dt) {
    super.step(dt); const on = this.crossed || this.open; if (!LEAD[this.kind]) return;
    if (on !== this.was) { this.was = on; const [d, b] = LEAD[this.kind]; on ? this.k.to(1, d, b) : this.k.to(0, .28); this.hook.to(on ? 0 : 1, on ? .15 : .28, out, on ? 0 : .06); this.queue = 0; if (on) this.flash = 1; else this.k2.to(0, .28); }
    this.queue += dt; if (on && this.queue >= .06 && this.k2.goal !== 1) this.k2.to(1, ...LEAD[this.kind]);
    this.quick += ((on ? 1 : 0) - this.quick) * (1 - Math.exp(-dt / .045)); this.flash *= Math.exp(-dt / .13); this.k.step(dt); this.k2.step(dt); this.hook.step(dt);
  }
  view() {
    const v = super.view(), s = v.star, f = this.flight >= 0 ? clamp((this.t - this.flight) / FLIGHT) : -1; Object.assign(s, { kind: this.kind, k: this.k.x, k2: this.k2.x, hook: this.hook.v, quick: this.quick, flash: this.flash, q: clamp(this.y / COMMIT), lift: this.y, f });
    if (this.kind === 'question') { s.tilt = 0; }
    if (this.kind === 'stretch') { s.tilt = 0; s.soft *= .5; if (f < 0) s.y = mix(BOTTOM - Math.min(this.y, COMMIT) / 2, s.y, clamp(this.k.x)); }
    if (this.kind === 'three' && f >= 0) s.tail = [.09, .17].map(d => mix(this.from.y, 15, fly(clamp(f - d / FLIGHT))) - s.y);
    if (this.kind === 'lamp') { const c = this.crossAt < 0 ? 1 : 1 - Math.pow(1 - clamp((this.t - this.crossAt) / .8), 2.4); v.light.ring = 40 + 1000 * c; v.light.haloRing = 60 + 1200 * c; v.light.cy = 598; } else v.light.cy = 15;
    return v;
  }
}

/* the app's sparkle, 42 units from tip to tip: how far its edge is from the middle, in every direction */
const reach = a => { const c = Math.abs(Math.cos(a)), s = Math.abs(Math.sin(a)), b = 24.9 * (c + s); return b - Math.sqrt(Math.max(0, b * b - 604.98)); };
const RING = Array.from({ length: 192 }, (_, i) => { const u = i / 48 % 1, a = (Math.floor(i / 48) + (u < .5 ? 2 * u * u : 1 - 2 * (1 - u) ** 2)) * Math.PI / 2; return [Math.cos(a), Math.sin(a), reach(a)]; });
const star = (c, x, y, sx, sy = sx, round = 0, r = 21) => { c.beginPath(); for (const [a, b, d] of RING) { const l = mix(d, r, round); c.lineTo(x + a * l * sx, y + b * l * sy); } c.closePath(); };
const HOOK = (() => { const l = []; for (let i = 0; i <= 40; i++) { const a = Math.PI + i / 40 * Math.PI * 1.27; l.push([9 * Math.cos(a), -9.5 + 9 * Math.sin(a)]); } const [x, y] = l.at(-1); for (let i = 1; i <= 16; i++) { const t = i / 16, u = 1 - t; l.push([u ** 3 * x + 3 * u * u * t * (x - 3.4) + 0, u ** 3 * y + 3 * u * u * t * (y + 2.9) + 3 * u * t * t * 1.6 + t ** 3 * 5.4]); } return l; })();
const PART = [[0, 0], ...RING.filter(([a, b]) => a > -1e-9 && Math.abs(b) <= a + 1e-9).map(([a, b, d]) => [a * d, b * d]).sort((p, q) => Math.atan2(p[1], p[0]) - Math.atan2(q[1], q[0]))];

function paintSpark(c, s, px) {
  c.setTransform(1, 0, 0, 1, 0, 0); c.clearRect(0, 0, c.canvas.width, c.canvas.height); if (s.alpha < .004) return;
  c.setTransform(px, 0, 0, px, c.canvas.width / 2, c.canvas.height / 2); c.globalAlpha = s.alpha; const u = s.size / 48, fill = (r = 24 * u, x = 0, y = 0, to = 0, col = HI) => { const g = c.createLinearGradient(x - r, y - r, x + r, y + r); g.addColorStop(0, rgb(blend(blend(HI, GREY, s.grey), col, to))); g.addColorStop(1, rgb(blend(blend(LOW, GREY, s.grey), col, to))); return g; };
  c.save(); c.rotate(s.tilt * Math.PI / 180); c.fillStyle = fill();
  const draw = {
    today() { star(c, 0, 0, u); c.fill(); },
    question() {
      const k = s.k, m = clamp(k * 1.5), r = mix(3.5, 21, k); if (s.hook > .01) { const n = HOOK.length - 1, a = n * (1 - s.hook), i = Math.ceil(a); c.beginPath(); if (i > 0) { const p = HOOK[i - 1], q = HOOK[i], w = 1 - (i - a); c.moveTo(mix(p[0], q[0], w) * u, mix(p[1], q[1], w) * u); } for (const p of HOOK.slice(i)) c.lineTo(p[0] * u, p[1] * u); c.lineWidth = 5.6 * u; c.lineCap = c.lineJoin = 'round'; c.strokeStyle = fill(); c.stroke(); }
      const z = r / 21 * u; star(c, 0, 15 * u * (1 - k), z, z, 1 - smooth(m)); c.fill();
    },
    lock() {
      const gap = (4.5 + 15 * (1 - s.q)) * clamp(1 - s.k); if (gap < .05) { star(c, 0, 0, u); c.fill(); }
      else for (let i = 0; i < 4; i++) { const a = i * Math.PI / 2, x = Math.cos(a), y = Math.sin(a); c.beginPath(); for (const [p, q] of PART) c.lineTo((p * x - q * y) * u + x * gap, (p * y + q * x) * u + y * gap); c.closePath(); c.fill(); }
      if (s.flash > .02 && s.k > .3) { c.save(); star(c, 0, 0, u); c.clip(); c.strokeStyle = `rgba(255,255,255,${s.flash * clamp(s.k)})`; c.lineWidth = 1.4; c.beginPath(); for (const d of [1, -1]) { c.moveTo(-9 * u, -9 * u * d); c.lineTo(9 * u, 9 * u * d); } c.stroke(); c.restore(); }
    },
    stretch() { const r = 21 * u, l = Math.min(s.lift, COMMIT) / 2 + 2, v = s.f >= 0 ? 4 * s.f * (1 - s.f) : 0; const w = mix(mix(4, 9.5, s.q), r, s.k), h = mix(l, r, s.k); star(c, 0, 0, w / 21 * (1 - .3 * v), h / 21 * (1 + .9 * v)); c.fill(); },
    eclipse() {
      const g = clamp(s.k) * (s.f >= 0 ? 1 - smooth(s.f / .35) : 1), R = 62; if (g > .01) { const l = c.createRadialGradient(0, 0, 0, 0, 0, R); for (const [p, col, a] of [[0, HI, .95], [.2, HI, .8], [.36, MID, .46], [.6, LOW, .17], [.82, LOW, .04], [1, LOW, 0]]) l.addColorStop(p, rgb(col, a * g)); c.fillStyle = l; c.fillRect(-R, -R, 2 * R, 2 * R); }
      star(c, 0, 0, u); c.save(); c.shadowColor = rgb(HI, .9 * s.quick); c.shadowBlur = 9 * px; c.fillStyle = fill(24 * u, 0, 0, s.quick, [10, 9, 13]); c.fill(); c.shadowBlur = 3 * px; c.fill(); c.restore(); c.save(); c.clip(); for (const [w, a] of [[5, .1], [3, .16], [1.4, .4]]) { c.lineWidth = w; c.strokeStyle = rgb(HI, a * s.quick); c.stroke(); } c.restore();
    },
    lamp() {
      const g = Math.max(0, s.k) * (s.f >= 0 ? 1 - smooth(s.f / .5) : 1), R = 78; if (g > .01) { const l = c.createRadialGradient(0, 0, 0, 0, 0, R); for (const [p, col, a] of [[0, HI, .6], [.25, HI, .42], [.5, MID, .17], [.78, LOW, .045], [1, LOW, 0]]) l.addColorStop(p, rgb(col, clamp(a * g))); c.fillStyle = l; c.fillRect(-R, -R, 2 * R, 2 * R); }
      star(c, 0, 0, u); c.fillStyle = fill(24 * u, 0, 0, .92 * s.quick, [255, 253, 255]); c.fill();
    },
    three() {
      const x = -4 * clamp(s.k) * (s.f >= 0 ? 1 - smooth(s.f * 2) : 1), y = -x * .5; for (const [i, [a, b, z]] of [[27, -16, .46], [-25, 19, .34]].entries()) { const k = i ? s.k2 : s.k, h = s.f >= 0 ? 1 - smooth(s.f * 1.6) : 1, w = u * z * clamp(.4 + .6 * k, 0, 1.2); if (k < .02) continue; const X = a * k * h, Y = b * k * h + (s.tail?.[i] ?? 0); star(c, X, Y, w); c.fillStyle = fill(24 * w, X, Y); c.fill(); }
      star(c, x, y, u); c.fillStyle = fill(24 * u, x, y); c.fill();
    },
  };
  draw[s.kind](); c.restore();
}
