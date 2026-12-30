/* The sign above the card when you pull it down: solid and glossy like the Ask sparkle (../ask-sparkle-solid, Drift + Gloss). One ray per point; a body is a flat outline blown up like a pillow. The pull is ../card-drop-land/sim.js. */
const KINDS = {
  today: ['Today', 'A flat bookmark. (On this page it stands about 50 points too low; bookmark-moment.html has the real place.)'],
  ask: ['Ask AI', 'Your sparkle for the pull up, to compare.'],
  bookmark: ['Bookmark', 'The one you know, but solid. At the haptic a plus sinks in and opens, then it turns like the sparkle.'],
  ribbon: ['Ribbon', 'The ribbon of a book. Your pull rolls it out, the haptic sends a wave through it.'],
  stack: ['Stack', 'Your new Collections icon, but solid. The front card hangs over it and lands at the haptic.'],
  cards: ['Cards', 'You pull up one small card. At the haptic it opens into a fan of three.'],
  coin: ['Mark', 'The round mark of a collection, the same as in the list that opens next. It spins like a coin.'],
  plus: ['Plus', 'The sparkle’s twin: four round arms in place of four points, and the same turn.'],
};
const SHAPES = { ask: 0, bookmark: 1, ribbon: 2, cards: 3, stack: 4, coin: 5, plus: 6 }, SMALL = 50, FULL_ = 70, PLACE = 168;
const turnBy = (x, y, z, deg) => { const l = Math.hypot(x, y, z), a = deg * Math.PI / 180, c = Math.cos(a), s = Math.sin(a), k = 1 - c; x /= l; y /= l; z /= l; return [c + x * x * k, x * y * k - z * s, x * z * k + y * s, y * x * k + z * s, c + y * y * k, y * z * k - x * s, z * x * k - y * s, z * y * k + x * s, c + z * z * k]; };
const times = (a, b) => a.map((_, i) => { const r = i - i % 3, c = i % 3; return a[r] * b[c] + a[r + 1] * b[c + 3] + a[r + 2] * b[c + 6]; });

/* the pull without the part where the card comes free: here only the sign counts */
class Pull extends Sim {
  constructor() { super({ end: 1 }, { rows: SHORT }); this.icons = Object.keys(KINDS).map(k => new Icon(k)); }
  free() {}
  step(dt) { super.step(dt); for (const i of this.icons) i.step(dt, this); }
}
class Icon {
  constructor(kind) { this.kind = kind; this.grow = new Spring(0, .5, .2); this.rot = new Spring(0, 1.5, 0); this.body = new Spring(0, .5, .35); this.wave = new Spring(0, .9, .2); this.slow = this.since = this.ph = this.q = 0; this.off = -1; this.was = false; }
  step(dt, sim) {
    const p = sim.pose(), k = this.kind, on = sim.armed && (sim.phase === 'drag' || !!sim.isOpen); if (sim.isOpen && this.off < 0) this.off = sim.now;
    this.q = this.off < 0 ? p.q : 1; this.out = this.off < 0 ? 0 : smooth((sim.now - this.off - .14) / .24);
    if (on !== this.was) {
      this.was = on; this.since = 0; this.grow.set(on ? .5 : .3, on ? .2 : 0).t = on ? 1 : 0; this.rot.x += this.slow; this.slow = 0; const near = 360 * Math.round(this.rot.x / 360);
      this.rot.set(on ? k === 'coin' ? 1.7 : 1.5 : .35, 0).t = near + (on ? k === 'coin' ? 720 : 360 : 0); this.body.set(on ? { cards: .46, stack: .42 }[k] ?? .5 : .28, on ? { cards: .35, stack: .3 }[k] ?? .2 : 0).t = on ? 1 : 0; this.wave.t = on ? 1 : 0; if (on) this.wave.v += 26;
    }
    this.since += dt; if (on) { this.slow += 46 * smooth((this.since - .5) / .7) * dt; this.ph += dt * (3.2 + 9 * Math.exp(-this.since / .35)); }
    for (const s of [this.grow, this.rot, this.body, this.wave]) s.step(dt);
  }
  view() {
    const q = this.q, k = this.kind, g = this.grow.x, a = this.rot.x + this.slow, b = this.body.x, sway = Math.sin(this.slow * Math.PI / 180);
    const R = k === 'ribbon' ? turnBy(0, 1, 0, 40 - 12 * g - 16 * sway) : k === 'cards' ? times(turnBy(1, 0, 0, 6), turnBy(0, 1, 0, -36 + 16 * g + 34 * sway)) : k === 'stack' ? times(turnBy(1, 0, 0, 16), turnBy(0, 1, 0, -40 + 16 * g + 38 * sway)) : turnBy(.13, 1, 0, a);
    return { x: 187.5, y: PLACE + 18 * (1 - q), size: (SMALL + (FULL_ - SMALL) * g) * (.5 + .5 * q), alpha: q * (1 - (this.out ?? 0)), soft: 4 * (1 - q) + 4 * (this.out ?? 0), R, shape: SHAPES[k], body: b, q, dull: 1 - q, wave: this.wave.x, ph: this.ph };
  }
}

const BODY = `precision highp float; varying vec2 v; /* one unit is a 48th of the sign */
uniform float m0,m1,m2,m3,m4,m5,m6,m7,m8, shape, body, q, dull, wave, ph, unit, px; const float D = 130.; mat3 M; float part; vec3 at_;
float ss(float x){ x = clamp(x,0.,1.); return x*x*(3.-2.*x); }
float least(float a, float b, float k){ float h = clamp(.5+.5*(b-a)/k,0.,1.); return mix(b,a,h)-k*h*(1.-h); } float most(float a, float b, float k){ return -least(-a,-b,k); }
/* in: how far inside the outline. The edge goes round over w units, and the body is T thick on each side */
float pillow(float in_, float z, float w, float T){ return (length(vec2(max(w-in_,0.)/w, z/T))-1.)*min(w,T); }
float plate(vec2 p, vec2 h, float r){ vec2 d = abs(p)-h+r; return r-length(max(d,0.))-min(max(d.x,d.y),0.); }
vec2 mul(vec2 a, vec2 b){ return vec2(a.x*b.x-a.y*b.y, a.x*b.y+a.y*b.x); }
float star(vec3 p){
  const float S = 25.; vec2 e = abs(p.xy/1.19); float s = least(least(length(e-24.9)-25.2, min(length(e-vec2(24.9,-24.9)),length(e-vec2(-24.9,24.9)))-25.2, .25), (21.6-e.x-e.y)*.707, 1.6)*1.19; if (s < -1.4) return max(-s-.6, abs(p.z)-14.);
  vec2 z = p.xy/S, w = mul(z,z), c = mul(w,z); w = mul(w,w);
  vec2 f = mul(w, vec2(.265276,0.) + mul(w, vec2(-.128538,0.) + mul(w, vec2(.0788226,0.) - .0748119*w))), g = mul(c, vec2(1.061104,0.) + mul(w, vec2(-1.028304,0.) + mul(w, vec2(.9458712,0.) - 1.1969904*w)));
  float h = .0708268 + f.x - dot(z,z)*.25, T = S*.92, u = p.z/T; vec3 G = vec3(-2.*(g.x-.5*z.x)/S, -2.*(-g.y-.5*z.y)/S, 2.*u/T); return (u*u-2.*h)/(length(G)+.0015);
}
float tail(vec2 p, float half_, float low){ float e = sqrt(p.x*p.x+2.)-1.4; return (p.y-low+(half_-e)*-.62)*.85; } /* the swallowtail at the lower end; low is where the tips end */
float cross_(vec2 p, float reach, float r, float k){ vec2 a = abs(p); return most(r-length(vec2(max(a.x-reach,0.),p.y)), r-length(vec2(p.x,max(a.y-reach,0.))), k); }
float bookmark(vec3 p){
  p.xy /= 1.06; float n = least(least(13.4-abs(p.x), 19.-p.y, 6.), tail(p.xy, 13.4, -20.5), 4.5), hole = cross_(p.xy-vec2(0.,3.4), 6.3, 2.15, .7);
  n = least(n, 9.*(1.-body)-hole, 1.3); at_ = p; return pillow(n, p.z, 5.6, 5.8)*1.02;
}
float ribbon(vec3 p){
  float end = 21.-41.*clamp(q,0.,1.), y = 21.-p.y, A = (.9+2.3*wave)*clamp(y/24.,0.,1.15), Z = A*sin(.27*y-ph*1.5)+1.1*sin(.13*y+.6)*wave; vec3 u = p; u.z -= Z; at_ = u; float open = ss((q-.86)/.14);
  float n = least(10.-abs(p.x), 21.-p.y, 1.2), low = mix(p.y-end, tail(p.xy, 10., end), open); n = least(n, low, 1.4); float d = pillow(n, u.z, 1.3, 1.25)*.55;
  float r = 1.2+5.6*(1.-clamp(q,0.,1.)); vec2 c = vec2(p.y-end, p.z-r*.9-A*sin(.27*(21.-end)-ph*1.5)*(1.-open)); if (open < .999) { float roll = max(length(c)-r*(1.-open), abs(p.x)-10.); if (roll*.7 < d) { d = roll*.7; at_ = vec3(p.x, c); part = 1.; } } return d;
}
float cards(vec3 p){
  float d = 99.; vec3 u = p; for (int i = 0; i < 3; i++) { float k = float(i)-1., a = (k*.27+.02)*body, c = cos(a), w = sin(a); vec3 e = p-vec3(0.,-17.,-k*3.9); e.xy = vec2(c*e.x-w*e.y, w*e.x+c*e.y); e.y -= 16.; float f = pillow(plate(e.xy, vec2(10.8,15.2), 3.8), e.z, 2.3, 1.75); if (f < d) { d = f; part = float(i); u = e; } } at_ = u; return d;
}
float stack(vec3 p){
  float l = body, up = clamp(q,0.,1.)*(.55+.45*l); vec3 a = p-vec3(0.,mix(1.,7.6,up),-6.2), b = p-vec3(0.,mix(-1.,1.,up),-.6), c = p-mix(vec3(0.,-.5,13.), vec3(0.,-6.2,5.), l);
  float x = pillow(plate(a.xy, vec2(11.,9.4), 3.6), a.z, 2.6, 2.1), y = pillow(plate(b.xy, vec2(15.2,9.9), 4.4), b.z, 2.6, 2.1), z = pillow(plate(c.xy, vec2(19.2,11.2), 6.4), c.z, 3.2, 2.7), d = min(x,min(y,z)); part = d == x ? 2. : d == y ? 1. : 0.; at_ = d == x ? a : d == y ? b : c; return d;
}
float coin(vec3 p){ float r = length(p.xy), a = pillow(19.8-r, p.z, 4., 3.9), b = pillow(14.4-r, p.z, 13., 9.); part = b < a ? 1. : 0.; at_ = p; return least(a,b,.35); }
float solid(vec3 p){ part = 0.; at_ = p; return shape < .5 ? star(p) : shape < 1.5 ? bookmark(p) : shape < 2.5 ? ribbon(p) : shape < 3.5 ? cards(p) : shape < 4.5 ? stack(p) : shape < 5.5 ? coin(p) : pillow(cross_(p.xy, 13.2, 6.1, 7.5), p.z, 7.2, 6.6); }
vec3 normal(vec3 p){ vec2 e = vec2(1.,-1.)*.06; return normalize(e.xyy*solid(p+e.xyy)+e.yyx*solid(p+e.yyx)+e.yxy*solid(p+e.yxy)+e.xxx*solid(p+e.xxx)); }
float lamp(float el, float az, float half_, float fat_, float e){ return 1.-smoothstep(-e, e, length(vec2(max(abs(az)-half_,0.)*cos(el), el+(shape > 1.5 && shape < 2.5 ? -.18 : .42)))-fat_); }
float lines(vec3 r){ float e = (shape > 1.5 && shape < 2.5 ? .13 : .02)+.08*px, el = asin(clamp(r.z,-1.,1.)); vec2 w = vec2(r.x+r.y, r.y-r.x)*.7071; return max(lamp(el, atan(w.y,w.x+1e-6), .80, .17, e), .92*lamp(el, atan(-w.y,-w.x+1e-6), .74, .12, e)); }
vec4 at(vec2 p){
  if (dot(p,p) > 1100.) return vec4(0.); vec3 o = vec3(0.,0.,D), d = normalize(vec3(p,-D)), O = o*M, E = d*M; float t = D-27., g = 0.; bool hit = false;
  for (int i = 0; i < 90; i++) { g = solid(O+E*t); if (g < .012) { hit = true; break; } t += g*.74; if (t > D+27.) break; } if (!hit) return vec4(0.);
  vec3 s = O+E*t; solid(s); vec3 u = at_; float id = part; vec3 N = normal(s); bool flat_ = shape > 2.5 && shape < 4.5; if (flat_) N = normalize(N+vec3(u.xy,0.)*.012*step(.5,abs(N.z)));
  bool lilac = shape < .5; vec3 HI = lilac ? vec3(.878,.859,.941) : vec3(.97,.97,.98), MID = lilac ? vec3(.659,.604,.8) : vec3(.76,.76,.78), LOW = lilac ? vec3(.525,.467,.706) : vec3(.55,.55,.575), DEEP = lilac ? vec3(.369,.325,.565) : vec3(.26,.26,.28);
  vec3 n = M*N, r = reflect(d,n), c; float rim = pow(1.-clamp(-dot(n,d),0.,1.),3.), L = lines(r), glide = flat_ ? (1.-smoothstep(.0,.15,abs((u.x+.6*u.y)*.026-M[2].x*2.6-.95)))*.3*smoothstep(.93,1.,N.z) : 0., wide = shape < 2.5 || shape > 4.5 ? 58. : 46., slant = clamp((u.x-u.y)/wide+.5,0.,1.); vec3 tip = slant < .5 ? mix(HI*1.04,MID,slant*2.) : mix(MID,LOW*1.05,slant*2.-1.), core = mix(LOW,DEEP,.6)*1.12;
  float deep = shape < .5 ? ss((length(u.xy+vec2(-2.,2.))-3.)/13.) : shape < 1.5 ? .45+.55*ss((length(u.xy)-6.)/14.) : shape < 2.5 ? ss(.62+.16*u.z+.55*N.y) : shape < 4.5 ? 1.-.3*id : shape < 5.5 ? (id > .5 ? .18+.5*ss((length(u.xy+vec2(-3.,3.))-2.)/13.) : 1.) : ss((length(u.xy+vec2(-2.,2.))-2.)/12.);
  c = mix(core, tip, clamp(deep,0.,1.)); c *= .97+.12*n.y; if (!lilac) { float a = clamp(solid(s+N*2.6)/2.4,0.,1.), b = clamp(solid(s+N*6.)/5.6,0.,1.); c *= mix(.42,1.,a)*mix(.72,1.,b); L *= a; } c = mix(c, HI, rim*.3)+L+glide*(1.-.6*id);
  float m = dot(c, vec3(.3,.5,.2)); c = lilac ? mix(c, vec3(m), dull) : c*mix(1.,.52,dull); return vec4(clamp(c,0.,1.), 1.);
}
void main(){ M = mat3(m0,m3,m6,m1,m4,m7,m2,m5,m8); vec4 c = vec4(0.); for (int i = 0; i < 4; i++) { vec2 j = i == 0 ? vec2(-.125,-.375) : i == 1 ? vec2(.375,-.125) : i == 2 ? vec2(-.375,.125) : vec2(.125,.375); c += at(v*unit+j*px); } gl_FragColor = c*.25; }`;
const BOX = 104, bodies = {}; /* the canvas is 104 points wide and the sign stands in its middle */
const paintBody = (n, t) => { let l = bodies[n]; if (!l) { const c = document.createElement('canvas'); c.width = c.height = n; l = bodies[n] = { c, p: program(c, BODY) }; } const o = {}; t.R.forEach((x, i) => o['m' + i] = x); const unit = BOX / 2 * 48 / t.size; l.p.set({ ...o, shape: t.shape, body: t.body, q: t.q, dull: t.dull, wave: t.wave, ph: t.ph, unit, px: 2 * unit / n }); l.p.clear(); l.p.paint(); return l.c; };
