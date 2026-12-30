/* Round 2. The movement of Today stays in every option: upright, in the same place, 60 pt grows to 66 pt and the plus opens (CollectMotif.swift, DeckView.collectHint, measured with source/DownFilm.swift). Each option adds one thing to it. Puff is as in round 1 (../bookmark-moment). The pull is ../card-drop-land/sim.js. */
const KINDS = {
  today: ['Today', 'The app as it is. At the haptic it grows a little and the plus opens.'],
  puff: ['Puff', 'As on the last page. It is flat like paper, and at the haptic it fills up and gets round.'],
  cushion: ['Cushion', 'It fills up too, but only a little and with no creases, like a small pillow.'],
  breath: ['Breath', 'It fills up like Puff. While you hold, it breathes slowly.'],
  press: ['Press', 'It stays flat. The plus is pressed in from the front, so the paper bends down around it.'],
  light: ['Light', 'A small light comes on behind it. It shines through the plus, and the bookmark gets a little darker, as your card does for Ask AI.'],
  give: ['Give', 'It stays flat but it is soft: the haptic squeezes it a little, and it springs back.'],
  ask: ['Ask AI', 'Your sparkle for the pull up, to compare.'],
};
const PLACE = 152, SIZE = 60, INK3 = 143; /* the middle of the app's 60 pt box, 36 pt of free space above the card at the haptic */
const turnBy = (x, y, z, deg) => { const l = Math.hypot(x, y, z), a = deg * Math.PI / 180, c = Math.cos(a), s = Math.sin(a), k = 1 - c; x /= l; y /= l; z /= l; return [c + x * x * k, x * y * k - z * s, x * z * k + y * s, y * x * k + z * s, c + y * y * k, y * z * k - x * s, z * x * k - y * s, z * y * k + x * s, c + z * z * k]; };
const times = (a, b) => a.map((_, i) => { const r = i - i % 3, c = i % 3; return a[r] * b[c] + a[r + 1] * b[c + 3] + a[r + 2] * b[c + 6]; });

/* the pull without the part where the card comes free: here only the sign counts */
class Pull extends Sim {
  constructor() { super({ end: 1 }, { rows: SHORT }); this.icons = Object.keys(KINDS).map(k => new Icon(k)); }
  free() {}
  step(dt) { super.step(dt); for (const i of this.icons) i.step(dt, this); }
}
const FACE = turnBy(0, 1, 0, 0), FILL = { puff: 1, cushion: 1, breath: .8, press: 1, light: 1 };
class Icon {
  constructor(kind) { this.kind = kind; this.grow = new Spring(0, .3, .3); this.sign = new Spring(0, .32, .35); this.mat = new Spring(0, .34, 0); this.rot = new Spring(0, 1.5, 0); this.body = new Spring(0, .5, .2); this.soft = new Spring(0, .5, .6); this.slow = this.since = this.q = this.held = 0; this.off = -1; this.was = false; }
  step(dt, sim) {
    const p = sim.pose(), k = this.kind, on = sim.armed && (sim.phase === 'drag' || !!sim.isOpen); if (sim.isOpen && this.off < 0) this.off = sim.now;
    this.q = this.off < 0 ? p.q : 1; this.out = this.off < 0 ? 0 : OUT(clamp((sim.now - this.off) / .18));
    if (on !== this.was) {
      this.was = on; this.since = 0; for (const s of [this.grow, this.sign, this.mat]) s.t = on ? 1 : 0; this.rot.x += this.slow; this.slow = 0;
      this.rot.set(on ? 1.5 : .35, 0).t = 360 * Math.round(this.rot.x / 360) + (on && k === 'ask' ? 360 : 0);
      const [d, b] = on ? { puff: [.46, .5], breath: [.46, .5], cushion: [.5, .3], press: [.36, .25], light: [.3, 0] }[k] ?? [.5, .2] : [.28, 0]; this.body.set(d, b).t = on ? FILL[k] ?? 0 : 0;
      this.soft.set(on ? .5 : .3, on ? .6 : 0).t = 0; if (on && k === 'give') this.soft.v += 2.6;
    }
    this.since += dt; if (on) this.slow += 46 * smooth((this.since - .5) / .7) * dt; this.held += ((on ? smooth((this.since - .4) / .8) : 0) - this.held) * Math.min(1, dt * 14); for (const s of [this.grow, this.sign, this.mat, this.rot, this.body, this.soft]) s.step(dt);
  }
  view() {
    const q = this.q, k = this.kind, b = this.body.x, m = clamp(this.mat.x), sway = Math.sin(this.slow * Math.PI / 180), o = this.out ?? 0, plus = clamp(this.sign.x), air = this.held * Math.sin((this.since - .4) * 2 * Math.PI / 2.8); let y = PLACE + 18 * (1 - q), size = SIZE * (1 + .1 * this.grow.x) * (.5 + .5 * q), R = FACE, fat = .16, dome = 0, dip = 0;
    if (k === 'ask') { size = (50 + 20 * this.grow.x) * (.5 + .5 * q); R = turnBy(.13, 1, 0, this.rot.x + this.slow); fat = 1; }
    if (k === 'puff') { R = turnBy(.13, 1, 0, 30 * sway); size *= 1 + .06 * clamp(b) + .6 * Math.max(0, b - 1); fat = .16 + 1.1 * Math.max(0, b); }
    if (k === 'breath') { size *= 1 + .06 * clamp(b) + .6 * Math.max(0, b - 1) + .022 * air; fat = .16 + 1.1 * Math.max(0, b) + .3 * air; }
    if (k === 'cushion') { fat = .16 + 1.05 * Math.max(0, b); dome = 1; }
    if (k === 'press') { fat = .16 + .7 * m; dip = Math.max(0, b); }
    return { x: 187.5, y, size, alpha: q * (1 - o), soft: 4 * (1 - q) + 2 * o, R, shape: k === 'ask' ? 0 : 1, mat: m, plus, raw: this.sign.x, fat, hole: plus, dome, dip, dull: 1 - q, squeeze: k === 'give' ? this.soft.x : 0, light: k === 'light' ? clamp(b) : 0, still: k !== 'ask' && (m < .001 || k === 'light' || k === 'give' || k === 'today') };
  }
}
/* CollectMotif as it is in the app: two fills over each other, and the plus cut out of both */
const BOX = 116; /* the canvas is 116 points wide and the sign stands in its middle */
const TAIL = new Path2D(), CROSS = new Path2D();
(() => { const along = (a, b, d) => { const x = b[0] - a[0], y = b[1] - a[1], l = Math.hypot(x, y); return [a[0] + x / l * d, a[1] + y / l * d]; }, br = [37, 43], bl = [11, 43], top = [24, 34], p = TAIL; p.moveTo(16, 5); p.lineTo(32, 5); p.quadraticCurveTo(37, 5, 37, 10); p.lineTo(37, 40); p.quadraticCurveTo(...br, ...along(br, top, 3)); p.lineTo(...along(top, br, 2.6)); p.quadraticCurveTo(...top, ...along(top, bl, 2.6)); p.lineTo(...along(bl, top, 3)); p.quadraticCurveTo(...bl, 11, 40); p.lineTo(11, 10); p.quadraticCurveTo(11, 5, 16, 5); p.closePath(); CROSS.roundRect(21.75, 12, 4.5, 16, 2.25); CROSS.roundRect(16, 17.75, 16, 4.5, 2.25); })();
function paintToday(g, n, t) {
  g.setTransform(1, 0, 0, 1, 0, 0); g.clearRect(0, 0, n, n); const k = n / BOX * t.size / 48, kx = k * (1 + t.squeeze), ky = k * (1 - t.squeeze); g.setTransform(kx, 0, 0, ky, n / 2 - 24 * kx, n / 2 - 24 * ky); const f = g.createLinearGradient(0, 0, 0, 48), top = [222, 222, 222], low = [106, 106, 108]; f.addColorStop(0, `rgb(${top})`); f.addColorStop(1, `rgb(${low})`);
  g.globalAlpha = t.dull; g.fillStyle = `rgb(${INK3},${INK3},${INK3})`; g.fill(TAIL); g.globalAlpha = 1 - t.dull; g.fillStyle = f; g.fill(TAIL);
  if (t.plus > .002) { const z = .6 + .4 * t.raw; g.globalCompositeOperation = 'destination-out'; g.globalAlpha = clamp(t.plus); if ('filter' in g && t.plus < .98) g.filter = `blur(${(2 * t.size / 48 * (1 - t.plus) * n / BOX).toFixed(2)}px)`; g.translate(24, 20); g.scale(z, z); g.translate(-24, -20); g.fill(CROSS); g.filter = 'none'; } g.globalAlpha = 1; g.globalCompositeOperation = 'source-over'; g.setTransform(1, 0, 0, 1, 0, 0); if (t.light > .002) shine(g, n, t);
}
/* the light stands behind the plus: strong in the hole, weak around the bookmark, and it lets the front get darker */
function shine(g, n, t) {
  const u = n / BOX, x = n / 2, y = n / 2 - 4 * t.size / 48 * u, L = t.light, ball = (r, a) => { const f = g.createRadialGradient(x, y, 0, x, y, r * u); for (let i = 0; i <= 12; i++) f.addColorStop(i / 12, `rgba(255,255,255,${Math.min(1, a * L * (1 - smooth(i / 12))).toFixed(4)})`); g.fillStyle = f; g.fillRect(0, 0, n, n); };
  g.globalCompositeOperation = 'source-atop'; g.fillStyle = `rgba(15,15,15,${.4 * L})`; g.fillRect(0, 0, n, n); ball(17, .2); g.globalCompositeOperation = 'destination-over'; ball(24, 1.6); ball(50, .16); g.globalCompositeOperation = 'source-over';
}

const BODY = `precision highp float; varying vec2 v; /* one unit is a 48th of the sign, as in CollectMotif */
uniform float m0,m1,m2,m3,m4,m5,m6,m7,m8, shape, mat, fat, hole, dome, dip, dull, unit, px; const float D = 130.; mat3 M; vec3 at_;
float ss(float x){ x = clamp(x,0.,1.); return x*x*(3.-2.*x); }
float least(float a, float b, float k){ float h = clamp(.5+.5*(b-a)/k,0.,1.); return mix(b,a,h)-k*h*(1.-h); } float most(float a, float b, float k){ return -least(-a,-b,k); }
/* in_: how far inside the outline. The edge goes round over w units, and the body is T thick on each side */
float pillow(float in_, float z, float w, float T){ return (length(vec2(max(w-in_,0.)/w, z/T))-1.)*min(w,T); }
float plate(vec2 p, vec2 h, float r){ vec2 d = abs(p)-h+r; return r-length(max(d,0.))-min(max(d.x,d.y),0.); }
vec2 mul(vec2 a, vec2 b){ return vec2(a.x*b.x-a.y*b.y, a.x*b.y+a.y*b.x); }
float star(vec3 p){
  const float S = 25.; vec2 e = abs(p.xy/1.19); float s = least(least(length(e-24.9)-25.2, min(length(e-vec2(24.9,-24.9)),length(e-vec2(-24.9,24.9)))-25.2, .25), (21.6-e.x-e.y)*.707, 1.6)*1.19; if (s < -1.4) return max(-s-.6, abs(p.z)-14.);
  vec2 z = p.xy/S, w = mul(z,z), c = mul(w,z); w = mul(w,w);
  vec2 f = mul(w, vec2(.265276,0.) + mul(w, vec2(-.128538,0.) + mul(w, vec2(.0788226,0.) - .0748119*w))), g = mul(c, vec2(1.061104,0.) + mul(w, vec2(-1.028304,0.) + mul(w, vec2(.9458712,0.) - 1.1969904*w)));
  float h = .0708268 + f.x - dot(z,z)*.25, T = S*.92, u = p.z/T; vec3 G = vec3(-2.*(g.x-.5*z.x)/S, -2.*(-g.y-.5*z.y)/S, 2.*u/T); return (u*u-2.*h)/(length(G)+.0015);
}
/* x 11 to 37, y 5 to 43, the notch 9 deep; the plus is 16 long and 4.5 thick and stands 4 above the middle */
float outline(vec2 p){ float e = sqrt(p.x*p.x+1.2)-1.1; return least(plate(p, vec2(13.,19.), 5.), (p.y+10.+e*.6923)*.822, .9); }
float plus(vec2 p){ vec2 a = abs(p-vec2(0.,4.)); return most(2.25-length(vec2(max(a.x-5.75,0.),a.y)), 2.25-length(vec2(a.x,max(a.y-5.75,0.))), .7); }
float bookmark(vec3 p){
  float T = 5.4*fat, w = mix(.7,5.2,ss((fat-.16)*1.3))+1.6*max(0.,fat-1.), n = outline(p.xy), cut = plus(p.xy), gap = 9.*(1.-hole), r = length(p.xy-vec2(0.,4.)); at_ = p;
  if (dome > .5) { /* one smooth hill over the whole sign, a little lower round the plus */
    vec2 e = p.xy/vec2(15.5,23.); float h = max(.04,(1.-e.x*e.x)*(1.-e.y*e.y)); return pillow(least(n, (gap-cut)*3.2, 1.), p.z, mix(.7,4.6,ss((fat-.16)*1.3)), T*mix(1., .34+.66*h-.2*exp(-r*r/60.), ss((fat-.16)*3.)));
  }
  if (dip > .001) { float far = max(0.,-most(2.25-length(vec2(max(abs(p.x)-5.75,0.),p.y-4.)), 2.25-length(vec2(p.x,max(abs(p.y-4.)-5.75,0.))), 3.)); return pillow(least(n, (gap-cut)*1.6, .5), p.z, 1., T*(1.-.5*min(dip,1.15)*exp(-far*far/11.))); }
  return pillow(least(n, gap-cut, 1.3), p.z, w, T);
}
float solid(vec3 p){ at_ = p; return shape < .5 ? star(p) : bookmark(p); }
vec3 normal(vec3 p){ vec2 e = vec2(1.,-1.)*.05; return normalize(e.xyy*solid(p+e.xyy)+e.yyx*solid(p+e.yyx)+e.yxy*solid(p+e.yxy)+e.xxx*solid(p+e.xxx)); }
float lamp(float el, float az, float half_, float fat_, float e){ return 1.-smoothstep(-e, e, length(vec2(max(abs(az)-half_,0.)*cos(el), el+.42))-fat_); }
float lines(vec3 r, float soft){ float e = .02+soft+.08*px, el = asin(clamp(r.z,-1.,1.)); vec2 w = vec2(r.x+r.y, r.y-r.x)*.7071; return max(lamp(el, atan(w.y,w.x+1e-6), .80, .17, e), .92*lamp(el, atan(-w.y,-w.x+1e-6), .74, .12, e)); }
vec4 at(vec2 p){
  if (dot(p,p) > 1100.) return vec4(0.); vec3 o = vec3(0.,0.,D), d = normalize(vec3(p,-D)), O = o*M, E = d*M; float t = D-27., g = 0.; bool hit = false;
  for (int i = 0; i < 90; i++) { g = solid(O+E*t); if (g < .012) { hit = true; break; } t += g*.78; if (t > D+27.) break; } if (!hit) return vec4(0.);
  vec3 s = O+E*t; solid(s); vec3 u = at_, N = normal(s), n = M*N, r = reflect(d,n), c; float rim = pow(1.-clamp(-dot(n,d),0.,1.),3.);
  if (shape < .5) { const vec3 HI = vec3(.878,.859,.941), MID = vec3(.659,.604,.8), LOW = vec3(.525,.467,.706), DEEP = vec3(.369,.325,.565); float slant = clamp((u.x-u.y)/58.+.5,0.,1.); vec3 tip = slant < .5 ? mix(HI*1.04,MID,slant*2.) : mix(MID,LOW*1.05,slant*2.-1.); c = mix(mix(LOW,DEEP,.6)*1.12, tip, ss((length(u.xy+vec2(-2.,2.))-3.)/13.)); c = mix(c*(.97+.12*n.y), HI, rim*.3)+lines(r,0.); return vec4(clamp(mix(c, vec3(dot(c,vec3(.3,.5,.2))), dull),0.,1.),1.); }
  float y = (24.-u.y)/48.; vec3 paper = mix(vec3(.871), vec3(.416,.416,.424), y); paper = mix(paper, vec3(.561), dull);
  float a = clamp(solid(s+N*2.2)/2.,0.,1.), b = clamp(solid(s+N*6.)/5.6,0.,1.), dark = mix(.45,1.,a)*mix(.74,1.,b), up = .5+.5*dot(n, normalize(vec3(-.35,.75,.55))), round_ = ss((fat-.3)*1.6), one = smoothstep(.2,.9,abs(n.z));
  c = paper*mix(1., mix(.55,1.,one), mat); c = mix(c, paper*mix(.6,1.2,ss(up))*dark, round_);
  if (dome > .5 || dip > .001) c = mix(c, paper*(1.+(dome > .5 ? .62 : .5)*dot(n-vec3(0.,0.,1.), normalize(vec3(-.3,.85,.4)))), ss((fat-.16)*3.));
  return vec4(clamp(c,0.,1.), 1.);
}
void main(){ M = mat3(m0,m3,m6,m1,m4,m7,m2,m5,m8); vec4 c = vec4(0.); for (int i = 0; i < 4; i++) { vec2 j = i == 0 ? vec2(-.125,-.375) : i == 1 ? vec2(.375,-.125) : i == 2 ? vec2(-.375,.125) : vec2(.125,.375); c += at(v*unit+j*px); } gl_FragColor = c*.25; }`;
const bodies = {};
const paintBody = (n, t) => { let l = bodies[n]; if (!l) { const c = document.createElement('canvas'); c.width = c.height = n; l = bodies[n] = { c, p: program(c, BODY) }; } const o = {}; t.R.forEach((x, i) => o['m' + i] = x); const unit = BOX / 2 * 48 / t.size, d = t.dull; for (const k of ['shape', 'mat', 'fat', 'hole', 'dome', 'dip', 'dull']) o[k] = t[k]; if (t.shape) o.dull = d * d / (1 - d + d * d); l.p.set({ ...o, unit, px: 2 * unit / n }); l.p.clear(); l.p.paint(); return l.c; };
