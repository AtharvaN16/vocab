/* A solid sparkle, drawn with one ray per point: six bodies and six movements. The pull, the card and the light are ../ask-backlight/sim.js and light.js. */
const KINDS = {
  gem: ['Gemini', 'Your recording, started at the haptic, to compare.'],
  turn: ['Turn', 'The one in the app build. Small, with soft light on it.'],
  spin: ['Spin', 'Two lines of light run along its edges. Then it goes around once on a leaning axis.', 'gloss'],
  fill: ['Fill', 'It is flat like paper. At the haptic it fills up and gets round.', 'gel'],
  roll: ['Roll', 'The edge of the card rolls it under your finger. At the haptic it rolls free and faces you.', 'crystal'],
  toss: ['Toss', 'The haptic throws it up like a coin. It comes towards you, goes over once and lands.', 'metal'],
  bead: ['Bead', 'You pull up a round pearl. At the haptic four points come out of it.', 'pearl'],
  drift: ['Drift', 'Clear glass. It bends the light and the card behind it, and turns slowly for as long as you hold.', 'glass'],
};
const LOOKS = { gloss: 0, crystal: 1, metal: 2, pearl: 3, glass: 4, gel: 5 }, SIZES = { big: [122, 662], small: [70, 598] };
let LOOK = 'own', SIZE = 'big';

const turnBy = (x, y, z, deg) => { const l = Math.hypot(x, y, z), a = deg * Math.PI / 180, c = Math.cos(a), s = Math.sin(a), k = 1 - c; x /= l; y /= l; z /= l; return [c + x * x * k, x * y * k - z * s, x * z * k + y * s, y * x * k + z * s, c + y * y * k, y * z * k - x * s, z * x * k - y * s, z * y * k + x * s, c + z * z * k]; };
const times = (a, b) => a.map((_, i) => { const r = i - i % 3, c = i % 3; return a[r] * b[c] + a[r + 1] * b[c + 3] + a[r + 2] * b[c + 6]; });

class Solid extends Sim {
  constructor(kind) { super({ back: true, star: true }); this.kind = kind; this.grow = new Spring(); this.rot = new Spring(); this.body = new Spring(); this.lift = new Spring(); this.slow = 0; this.glow = 0; this.wait = 0; this.was = false; }
  cross() { super.cross(); if (this.kind !== 'turn' && this.pop.goal === 1.4) this.pop.goal = 1; }
  around() { return this.kind === 'roll' ? 180 : 360; }
  enter() { super.enter(); this.away = this.pose(); this.wait = 0; if (!this.was) return; const n = this.around(); this.rot.x += this.slow; this.slow = 0; this.rot.to(this.kind === 'roll' ? this.rot.goal + 360 : n * Math.round((this.rot.goal + 360) / n), FLIGHT + .05); }
  step(dt) {
    super.step(dt); const on = this.crossed || this.open, k = this.kind; if (k === 'turn') return;
    if (on !== this.was) {
      this.was = on; this.since = 0; this.grow.to(on ? 1 : 0, on ? .5 : .3, on ? .2 : 0); const n = this.around(); this.rot.x += this.slow; this.slow = 0;
      if (k === 'roll') this.rot.to(on ? 20 + 180 * (Math.floor(this.rot.x / 180 + .01) + 1) : 180 * Math.round(this.rot.x / 180), on ? .62 : .35, on ? .2 : 0);
      else if (k === 'spin' && on && !this.open) this.wait = .13;
      else if (k === 'spin' || k === 'toss' || k === 'drift') this.rot.to(on ? n * Math.round(this.rot.x / n) + 360 : n * Math.round(this.rot.x / n), on ? { spin: .85, toss: .8, drift: 1.5 }[k] : .35);
      if (k === 'fill' || k === 'bead') this.body.to(on ? 1 : 0, on ? .46 : .26, on ? .5 : 0); if (k === 'toss' && on && !this.open) this.lift.to(0, .72, .08, 8.5);
    }
    this.since += dt; if (this.wait > 0) { this.wait -= dt; if (!on) this.wait = 0; else if (this.wait <= 0) this.rot.to(360 * Math.round(this.rot.x / 360) + 360, .8); } if (k === 'drift' && on && !this.open) this.slow += 46 * smooth((this.since - .5) / .7) * dt;
    this.glow += ((on ? 1 : 0) - this.glow) * (1 - Math.exp(-dt / .06)); for (const s of [this.grow, this.rot, this.body, this.lift]) s.step(dt);
  }
  pose() { const h = this.hinted(), g = this.grow.x, [big, low] = SIZES[SIZE]; return { y: mix(h.y, low, g), size: mix(h.size, big, g) * (1 + Math.max(-.1, this.lift.x)), tilt: h.tilt }; }
  view() {
    const v = super.view(); v.light.cy = 15; if (this.kind === 'turn' || this.kind === 'gem') return v;
    const s = v.star, k = this.kind, f = this.flight >= 0 ? clamp((this.t - this.flight) / FLIGHT) : -1, q = clamp(this.y / COMMIT); let { y, size, tilt } = this.pose();
    if (f >= 0) { y = mix(this.away.y, 15, fly(f)); size = mix(this.away.size, 14, smooth(f / .82)); tilt = this.away.tilt * (1 - fly(f)); }
    const a = this.rot.x + this.slow, b = this.body.x, late = f < 0 ? 0 : smooth((f - .1) / .45), clear = k === 'roll' || k === 'bead' || k === 'drift', flat = turnBy(0, 0, 1, tilt);
    const R = { spin: () => times(turnBy(.17, 1, 0, a), flat), fill: () => times(turnBy(1, .3, 0, -22 * Math.max(0, b) * Math.max(0, 1.12 - b) * 2.6), flat), roll: () => times(turnBy(1, 0, 0, -(-200 + 180 * (f >= 0 || this.open ? 1 : q) + a)), turnBy(0, 0, 1, 0)), toss: () => times(turnBy(1, .42, 0, -a), flat), bead: () => times(turnBy(0, 1, 0, 50 * (1 - b)), turnBy(0, 0, 1, 40 * (1 - b))), drift: () => turnBy(.13, 1, 0, a) }[k]();
    if ((k === 'bead' || k === 'fill') && b > 1 && f < 0) size *= 1 + .9 * (b - 1);
    v.star = { ...s, y, size, R, fat: k === 'fill' ? Math.max(.07, mix(.07, 1, b) * (1 - .9 * late)) : 1, puff: k === 'fill' ? .6 * Math.max(0, b) * (1 - late) : 0, bead: k === 'bead' ? clamp(b * (1 - late)) : 1, lit: clear ? 1 : this.glow, look: LOOKS[LOOK === 'own' ? KINDS[k][2] : LOOK], edge: (y - (BOTTOM - this.y)) * 48 / size, shine: v.light.halo * .8 };
    return v;
  }
}

const BODY = `precision highp float; varying vec2 v; /* one unit is one point of a star of 42 points */
uniform float m0,m1,m2,m3,m4,m5,m6,m7,m8, fat, puff, bead, lit, look, grey, edge, shine, unit, px, rays;
const vec3 HI = vec3(224.,219.,240.)/255., MID = vec3(168.,154.,204.)/255., LOW = vec3(134.,119.,180.)/255., DEEP = vec3(94.,83.,144.)/255., NIGHT = vec3(34.,29.,56.)/255.; const float C = 24.9, Q = 25.2, D = 130.;
mat3 M;
float ss(float x){ x = clamp(x,0.,1.); return x*x*(3.-2.*x); }
float least(float a, float b, float k){ float h = clamp(.5+.5*(b-a)/k,0.,1.); return mix(b,a,h)-k*h*(1.-h); }
float inside(vec2 p, float k){ vec2 q = abs(p); float a = length(q-vec2(C))-Q, b = length(q-vec2(C,-C))-Q, c = length(q-vec2(-C,C))-Q; return least(least(a, min(b,c), k), (21.6-q.x-q.y)*.707, 1.6); }
/* a membrane blown up inside the outline: height*height = 2h, h = harmonic - r*r/4. The five numbers are a fit to the app's outline with round tips, worst error .05 */
vec2 mul(vec2 a, vec2 b){ return vec2(a.x*b.x-a.y*b.y, a.x*b.y+a.y*b.x); }
float soft(vec3 p){
  const float S = 25.; float s = inside(p.xy/1.19, .25)*1.19; if (s < -1.4) return max(-s-.6, abs(p.z)-14.);
  vec2 z = p.xy/S, w = mul(z,z); vec2 c = mul(w,z); w = mul(w,w);
  vec2 f = mul(w, vec2(.265276,0.) + mul(w, vec2(-.128538,0.) + mul(w, vec2(.0788226,0.) - .0748119*w))), g = mul(c, vec2(1.061104,0.) + mul(w, vec2(-1.028304,0.) + mul(w, vec2(.9458712,0.) - 1.1969904*w)));
  float h = .0708268 + f.x - dot(z,z)*.25, T = S*.92*fat*(1.+.32*puff), u = p.z/T, F = u*u - 2.*h; vec3 G = vec3(-2.*(g.x-.5*z.x)/S, -2.*(-g.y-.5*z.y)/S, 2.*u/T);
  return F/(length(G)+.0015);
}
float solid(vec3 p){
  float d; if (look > .5 && look < 1.5) { float s = inside(p.xy, .25); d = max((abs(p.z)-.82*fat*(s+puff))/1.293, abs(p.z)-5.4*fat); }
  else d = soft(p);
  return bead > .999 && bead < 1.001 ? d : mix(length(p)-10.5, d, bead);
}
vec3 normal(vec3 p){ vec2 e = vec2(1.,-1.)*.06; return normalize(e.xyy*solid(p+e.xyy)+e.yyx*solid(p+e.yyx)+e.yxy*solid(p+e.yxy)+e.xxx*solid(p+e.xxx)); }
float band(float x, float a, float b, float e){ return smoothstep(a-e,a+e,x)*(1.-smoothstep(b-e,b+e,x)); }
/* two bent lamps, top right and bottom left: on a round edge they are the lines from tip to tip */
float lamp(float el, float az, float mid, float half_, float fat_, float e){ return 1.-smoothstep(-e, e, length(vec2(max(abs(az)-half_,0.)*cos(el), el-mid))-fat_); }
float lines(vec3 r){ float e = .02+.08*px, el = asin(clamp(r.z,-1.,1.)); vec2 q = vec2(r.x+r.y, r.y-r.x)*.7071; return max(lamp(el, atan(q.y,q.x+1e-6), -.42, .80, .17, e), .92*lamp(el, atan(-q.y,-q.x+1e-6), -.42, .74, .12, e)); }
vec3 ramp(float x){ x = clamp(x,0.,1.); return x < .25 ? mix(NIGHT,DEEP,x*4.) : x < .5 ? mix(DEEP,LOW,x*4.-1.) : x < .75 ? mix(LOW,MID,x*4.-2.) : mix(MID,HI,x*4.-3.); }
vec3 room(vec3 r){ float y = r.y + .22*r.x + .34; vec3 up = mix(HI*1.04, mix(LOW,DEEP,.75), ss(y*1.05)), down = mix(NIGHT*.5, MID, ss(-y*1.25)); return mix(down, up, smoothstep(-.05,.05,y)); }
vec3 behind(vec3 p, vec3 d){ if (d.z > -.05) return NIGHT*.5; vec2 q = p.xy + d.xy*((-18.-p.z)/d.z); float under = edge-q.y; vec3 page = vec3(.059), card = vec3(.071), light = page + mix(HI,MID,clamp(under/70.,0.,1.))*shine*2.2*exp(-max(under,0.)/80.); return mix(card, light, smoothstep(-.5,.5,under)); }
vec4 at(vec2 p){
  if (dot(p,p) > 700.) return vec4(0.);
  vec3 o = vec3(0.,0.,D), d = normalize(vec3(p,-D)), O = o*M, E = d*M; float t = D-24.; bool hit = false;
  for (int i = 0; i < 80; i++) { float g = solid(O+E*t); if (g < .012) { hit = true; break; } t += g*.72; if (t > D+24.) break; }
  if (!hit) return vec4(0.);
  vec3 s = O+E*t, N = normal(s), n = M*N, r = reflect(d,n); float face = clamp(-dot(n,d),0.,1.), rim = pow(1.-face,3.), L = lines(r);
  vec2 g = s.xy; float slant = clamp((g.x-g.y)/58.+.5,0.,1.); vec3 flatTint = mix(HI,LOW,clamp((g.x-g.y)/96.+.5,0.,1.)), c;
  if (look < .5) { /* gloss */ vec3 tip = slant < .5 ? mix(HI*1.04,MID,slant*2.) : mix(MID,LOW*1.05,slant*2.-1.); c = mix(mix(LOW,DEEP,.6)*1.12, tip, ss((length(g+vec2(-2.,2.))-3.)/13.)); c *= .97+.12*n.y; c = mix(c, HI, rim*.3); c += L; }
  else {
    vec3 w = refract(E, N, 1./1.32), P = s - N*.12; float u = .3; if (look < 1.5 || look > 3.5) for (int i = 0; i < 26; i++) { float k = -solid(P+w*u); if (k < .02) break; u += max(k,.05); }
    vec3 X = P+w*u, B = normal(X), z = refract(w, -B, 1.32); if (dot(z,z) < .01) z = reflect(w, -B); z = M*normalize(z); vec3 x = M*X;
    if (look < 1.5) { /* crystal */ float one = .5+.5*dot(n, normalize(vec3(-.35,.8,.3))), two = .5+.5*dot(z, normalize(vec3(.6,.5,-.35))); c = ramp(-.12+.72*one*one+.95*pow(two,3.)); c += vec3(1.)*(.85*smoothstep(.88,.93,dot(r,normalize(vec3(.42,.62,.66)))) + .5*smoothstep(.90,.95,dot(r,normalize(vec3(-.7,-.35,.62)))) + .6*rim); }
    else if (look < 2.5) { /* metal */ c = room(r)*mix(.55,1.,clamp(shine*4.5+.35,0.,1.)); c = mix(c, HI, rim*.5) + L*.9; }
    else if (look < 3.5) { /* pearl */ float up = .5+.5*dot(n, normalize(vec3(.25,.85,.45))); c = mix(LOW, mix(HI,vec3(1.),.35), ss(up*1.12)); c = mix(c, MID, .45*band(face,.35,.62,.16)); c = mix(c, LOW*.9, rim*.5); c += .55*pow(clamp(dot(r,normalize(vec3(.45,.68,.58))),0.,1.),26.) + .55*L; }
    else if (look < 4.5) { /* glass */ c = behind(x, z)*vec3(.95,.93,1.05); c += HI*(rim*(.35+1.5*shine) + 2.6*shine*smoothstep(.0,.9,-n.y)*smoothstep(.12,.7,1.-face)) + LOW*(.10+.10*clamp(-n.y,0.,1.))*lit + L*.95; }
    else { /* gel */ float deep = clamp(u/15.,0.,1.); c = mix(HI, mix(LOW,DEEP,.35), ss(deep*1.15)); c = mix(c, MID*1.12, .5*ss(-n.y*.9+.1)); c += HI*.22*rim + L; }
  }
  c = mix(flatTint, c, lit); float m = dot(c, vec3(.3,.5,.2)); c = mix(c, vec3(mix(.56,m,lit)), grey);
  return vec4(clamp(c,0.,1.), 1.);
}
void main(){
  M = mat3(m0,m3,m6,m1,m4,m7,m2,m5,m8); vec4 c = vec4(0.); float n = 0.;
  for (int i = 0; i < 4; i++) { if (float(i) >= rays) break; vec2 j = rays < 1.5 ? vec2(0.) : rays < 2.5 ? (vec2(float(i))-.5)*.5 : i == 0 ? vec2(-.125,-.375) : i == 1 ? vec2(.375,-.125) : i == 2 ? vec2(-.375,.125) : vec2(.125,.375); c += at(v*unit+j*px); n += 1.; }
  gl_FragColor = c/n;
}`;
const BOX = 200; /* the canvas is 200 points wide and the star stands in its middle */
const bodies = {}, paintBody = (n, t, rays) => { let l = bodies[n]; if (!l) { const c = document.createElement('canvas'); c.width = c.height = n; l = bodies[n] = { c, p: program(c, BODY) }; } const o = {}; t.R.forEach((x, i) => o['m' + i] = x); const unit = BOX / 2 * 48 / t.size; l.p.set({ ...o, fat: t.fat, puff: t.puff, bead: t.bead, lit: t.lit, look: t.look, grey: t.grey, edge: t.edge, shine: t.shine, unit, px: 2 * unit / n, rays }); l.p.clear(); l.p.paint(); return l.c; };
