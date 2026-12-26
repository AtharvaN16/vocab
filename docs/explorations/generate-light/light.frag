#version 300 es
precision highp float;
uniform vec4 uBox; uniform float uT; uniform float u[80]; uniform vec2 uD[3]; uniform vec2 uE[3]; uniform int uKind;
uniform sampler2D uC, uA, uL;
out vec4 o;
//KEYS
const vec2 CC = vec2(187.5, 455.), CH = vec2(163.5, 235.);
/* Theme.aiGlow */
const vec3 LOW = vec3(.525, .467, .706), MID = vec3(.659, .604, .8), HI = vec3(.878, .859, .941);
float sat(float x) { return clamp(x, 0., 1.); }
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973)); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
/* how far along the edge of the card, from the middle of the bottom (0) up either side to the middle of the top (773) */
float along(vec2 q) { float x = abs(q.x), y = q.y; vec2 k = vec2(135.5, 207.);
  if (x > k.x && y > k.y) return 135.5 + 28. * atan(x - k.x, y - k.y);
  if (x > k.x && y < -k.y) return 593.5 + 28. * atan(-y - k.y, x - k.x);
  if (x - k.x > abs(y) - k.y) return 179.5 + k.y - y;
  return y > 0. ? x : 773. - x; }
float glint(float d, float head, float tail) { d /= d > 0. ? head : tail; return exp(-1.6 * d * d); }
float box(vec2 p, vec2 c, vec2 h, float r) { vec2 q = abs(p - c) - h + r; return length(max(q, 0.)) + min(max(q.x, q.y), 0.) - r; }

/* the app's glow: horizonGlow (colour runs sideways) and askHalo (colour runs outward), same falloff and grain */
vec3 flowTone(float x) { float f = fract(x / 375. * .75) * 4., i = floor(f), k = smoothstep(0., 1., f - i); vec3 a = i < 1. ? LOW : i < 2. ? MID : i < 3. ? HI : MID, b = i < 1. ? MID : i < 2. ? HI : i < 3. ? MID : LOW; return mix(a, b, k); }
vec3 haloTone(float t) { return t < .4 ? mix(HI, MID, t / .4) : mix(MID, LOW, sat((t - .4) / .6)); }
float haloFall(float t) { return t >= 1. ? 0. : exp(-3.2 * t * t) * (1. - smoothstep(0., 1., t)); }

float tri(vec2 p) { p = vec2(abs(p.x), 7.875 - p.y); vec2 q = vec2(9.5, 15.75), a = p - q * sat(dot(p, q) / dot(q, q)), b = p - q * vec2(sat(p.x / q.x), 1.); vec2 d = min(vec2(dot(a, a), p.y * q.x - p.x * q.y), vec2(dot(b, b), q.y - p.y)); return -sqrt(d.x) * sign(d.y); }
float zy(float x, float y, float ph) { return y - 8. * (1. - abs(mod(x - 8. - 16. * ph, 16.) / 8. - 1.)); }
float zig(vec2 p, float y, float ph) { float o0 = 8. + 16. * ph, i = floor((clamp(p.x, 8., 40.) - o0) / 8.), m = 1e4; for (float k = -1.; k < 2.; k++) { float x0 = clamp(o0 + (i + k) * 8., 8., 40.), x1 = clamp(o0 + (i + k + 1.) * 8., 8., 40.); vec2 A = vec2(x0, zy(x0, y, ph)), B = vec2(x1, zy(x1, y, ph)) - A, q = p - A; m = min(m, length(q - B * sat(dot(q, B) / max(dot(B, B), 1e-4)))); } return m - 3.3; }
float halfDisc(vec2 p, float s) { p.x *= s; return max(length(p) - 15., -p.x); }
float mark(vec2 q, vec2 a, vec2 b, vec2 c) {
  if (uKind == 1) return min(zig(q, 20.5, a.x), zig(q, 35.5, a.x));
  if (uKind == 2) return min(halfDisc(q - vec2(22.5, 24. + a.x), -1.), halfDisc(q - vec2(25.5, 24. - a.x), 1.));
  return min(tri(q - a), min(tri(q - b), tri(q - c)));
}

void main() {
  vec2 uv = (gl_FragCoord.xy - uBox.xy) / uBox.zw; uv.y = 1. - uv.y; vec2 S = vec2(375., 812.), p = uv * S; vec2 pc = (p - CC + vec2(0., 5. * lift)) / (1. + .022 * lift) + CC, vc = pc / S; float px = 375. / uBox.z, sharp = log2(max(uBox.z / 375., .5));
  float dS = box(p, S * .5, S * .5, 46.), dC = box(pc, CC, CH, 28.);
  if (dS > px) { o = vec4(0.); return; }
  vec2 c = vec2(cx, cy); float r = length(pc - c); vec2 dir = (pc - c) / max(r, 1e-3);
  float inCard = smoothstep(px * .5, -px * .5, dC), inRing = rgReg > 1.5 ? inCard : 1.;
  float open = revK > .5 && revK < 1.5 ? (1. - smoothstep(rgR - soft, rgR, r)) * inRing : 0.;
  float grain = hash(floor(gl_FragCoord.xy)) - .5;

  /* the band, as a colour and a cover */
  vec4 bnd = vec4(0.);
  if (bdA > .002) {
    float xn = (p.x - 187.5) / 187.5, hg = max(bdH * (1. - .2 * xn * xn) * (1. + bdU * exp(-pow((p.x - fx) / 128., 2.))), 1.), dy = bdB - p.y, v = dy >= 0. ? dy / hg : -dy / (hg * bdL); v = mix(v, length(vec2(dy >= 0. ? 0. : v, max(dC, 0.) / hg)), wrap);
    vec3 ft = flowTone(p.x - bdS); bnd = vec4(mix(ft, LOW + (ft - LOW) * .3, bdT) + grain * .035, exp(-1.6 * v * v) * .92 * bdA);
  }

  vec4 rng = vec4(0.);
  if (rgA > .002) { float d = r - rgR, v = d < 0. ? d / (rgW * .8) : d / (rgW * 1.25); rng = vec4(flowTone(p.x - bdS + 60.) + grain * .035, exp(-1.6 * v * v) * .92 * rgA * inRing); }

  /* ---- behind the card ---- */
  vec3 col = vec3(.098) * (1. - dimP * (1. - open));
  if (bdReg < .5) col = mix(col, bnd.rgb, bnd.a);
  if (rgReg < .5) col = mix(col, rng.rgb, rng.a);
  float lit = hlF > 0. ? min(hlA, 1.) * smoothstep(-90., 70., p.y - hlY0) : 0.;
  if (hlA > .002 && hlK < .5) {
    float t = max(dC, 0.) / hlH; vec3 tone = haloTone(t); float a = haloFall(t) * .8 * hlA;
    /* the back of the card: the Ask light's own shape, uneven, strongest at the top corners, weakest below */
    if (hlF > 0.) { float up = smoothstep(720., 210., p.y), side = smoothstep(0., 1., pow(abs(p.x / 187.5 - 1.), .8)); tone = mix(LOW, MID, up * (.45 + .4 * sin((p.x - bdS) / 60.)) * (1. - .6 * min(t, 1.))); a = haloFall(t) * hlF * lit * mix(.3, 1., up) * mix(.58, 1., side); }
    col = mix(col, tone + grain * .035, a);
  }
  col *= 1. - (1. - .85 * one * sat(bnd.a / .3)) * .35 * (1. - dimC * (1. - open)) * (1. - .75 * lit) * smoothstep(20., -20., box(pc, CC + vec2(0., 10.), CH, 28.));
  col = mix(col, vec3(.149) * (1. - dimC * (1. - open * (1. - evn))), inCard);

  /* the light the card catches on its edge, and the light it lets through */
  if (rimK > .002) { float y = bdB - pc.y; y = y > 0. ? y / 80. : -y / 130.; col = mix(col, MID, exp(dC / 6.5) * exp(-1.6 * y * y) * rimK * inCard); }
  if (edgK > .002) { float s = along(pc - CC), g = 1. - (1. - glint(s - edgP, edgH, edgT)) * (1. - glint(1546. - s - edgP, edgH, edgT)) * (1. - glint(-s - edgP, edgH, edgT)), in_ = min(dC, 0.), w = mix(1.2, edgW, g); col = mix(col, mix(MID, HI, edgC * g * exp(in_ / 1.6)), exp(in_ / w) * g * edgK * inCard); }
  if (thru > .002) { vec2 q = (pc - vec2(187.5 + bdS * .5, thY)) / vec2(165., 118.); col = mix(col, mix(LOW, MID, .5) + grain * .05, exp(-1.5 * dot(q, q)) * thru * inCard); }

  /* ---- on the card ---- */
  if (bdReg > .5) col = mix(col, bnd.rgb, bnd.a * (bdReg > 1.5 ? inCard : 1.));
  if (hlA > .002 && hlK > .5) {
    float t, a = .8;
    if (hlK < 1.5) t = -dS / hlH;                                                           /* the edge of the screen, inward */
    else if (hlK < 2.5) t = max(box(p, vec2(tbX, 738.), vec2(tbW * .5, 24.), 16.), 0.) / hlH; /* around the open tab */
    else { vec2 w = p.y > 60. && p.y < 236. ? textureLod(uL, uv, 0.).rg : vec2(0.); t = 1. - sat(w.x * .55 + w.y * hlH * 1.15); a = 1.; } /* around the letters */
    float far = hlK > 1.5 && hlK < 2.5 ? smoothstep(60., 300., hlH) : 0.; vec3 tone = mix(haloTone(sat(t)), mix(flowTone(p.x - bdS + p.y * .35), haloTone(sat(.34 + t * .66)), .55), far);
    col = mix(col, tone + grain * .03, (hlK > 2.5 ? 1. - t : haloFall(max(t, 0.))) * a * hlA * (1. - inCard * under));
  }
  if (rgReg > .5) col = mix(col, rng.rgb, rng.a);
  if (mkA > .002) { float d = mark((p - vec2(mkX, mkY)) / mkS + 24., uD[0], uD[1], uD[2]) * mkS; col = mix(col, vec3(.97), smoothstep(px * .6, -px * .6, d) * mkA * (mkReg > 1.5 ? inCard : 1.)); }

  /* ---- the words ---- */
  float bump = lens > .001 && rgReg > .5 ? exp(-pow((r - rgR) / 44., 2.)) * lens * inRing : 0.;
  vec4 ch = textureLod(uC, (p - dir * bump * 12.) / S, 0.); float a = p.y < 108. ? kTop : p.y < 206. ? kWord : p.y > 700. ? kTabs : 1.; a = max(a, open);
  if (p.y > 700.) {
    float dT = box(p, vec2(tbX, 738.), vec2(tbW * .5, 24.), 16.);
    if (dT < 1. && ch.a > .01) { float ink = sat((ch.r / ch.a - .2) / .68); ch.rgb = mix(ch.rgb, mix(MID, vec3(0.), ink) * ch.a, tabG); }
    col = mix(col, ch.rgb / max(ch.a, 1e-4), ch.a * a);
    float s = 19. / 42., d = mark((p - dir * bump * 12. - vec2(tmX, 738.)) / s + 24., uE[0], uE[1], uE[2]) * s; col = mix(col, mix(vec3(.88), vec3(0.), tabG), smoothstep(px * .6, -px * .6, d) * max(tmA, open));
  } else {
    if (wG > .002 && p.y > 108. && p.y < 206. && p.x < wEnd) ch.rgb = mix(ch.rgb, mix(flowTone(p.x * 1.5 - bdS * 2.4), vec3(1.), .45) * ch.a, smoothstep(wLit, wLit - 24., p.x) * wG);
    if (wordK > .002 && p.y > 60. && p.y < 236.) { vec2 w = textureLod(uL, uv, 0.).rg; float l = sat(bnd.a / .3) * wordK; col = mix(col, MID, sat(w.x * .5 + w.y * .35) * .55 * l); ch.rgb = mix(ch.rgb, vec3(1.) * ch.a, .8 * l * step(108., p.y)); }
    col = mix(col, ch.rgb / max(ch.a, 1e-4), ch.a * a);
  }

  if (pc.y > 236. && (note > .004 || label > .004 || rel > .004)) {
    vec3 t = textureLod(uL, vc, note < .995 && note > .004 ? sharp * .6 + (1. - note) * 1.9 : 0.).rgb;
    col = mix(col, vec3(.40), t.r * note); col = mix(col, vec3(.65), t.g * note);
    if (pc.y < 400.) {
      float f = 44. + write * (lbW + 40.), m = smoothstep(f, f - 34., pc.x), fresh = smoothstep(f - 110., f - 20., pc.x) * step(write, 1.4), q = mod(shim - .5 + 1.2, 2.4) / 2.4 * 1.6 - .3, sx = (pc.x - 48.) / lbW; vec3 ink = mix(vec3(mix(.54, .94, sat(1. - abs(sx - q) / .3))), HI, fresh);
      col = mix(col, ink, textureLod(uL, vc, label < .995 ? sharp * .6 + (1. - label) * 2.4 : 0.).b * m * label * (1. - open * wipe));
    } else col = mix(col, vec3(1.), t.b * rel);
  }
  if (ans > .004) {
    vec4 an; float m = ans; vec3 warm = vec3(0.);
    if (revK > .5 && revK < 1.5) { float k = sat(r / max(rgR, 1.)), bend = lens * (.30 * pow(k, 5.) + .02); an = textureLod(uA, (c + (pc - c) / zoom * (1. + bend)) / S, lens * 3.4 * smoothstep(.62, 1., k)); m *= open; }
    else if (revK > 1.5) { float fr = (revY - pc.y) * (revK > 2.5 ? -1. : 1.); m *= smoothstep(-6., 66., fr); float k = 1. - smoothstep(10., 160., fr); an = textureLod(uA, (pc + vec2(0., 7. * k * k)) / S, max(0., 2.2 * k * k + sharp * .3 * k)); m *= m; warm = (vec3(1.) * an.a - an.rgb) * k * .5 * smoothstep(.4, .74, an.r / max(an.a, .01)); }
    else an = textureLod(uA, vc, ans < .995 ? (1. - ans) * 3.4 : 0.);
    an.rgb += warm; an *= m * inCard; col = col * (1. - an.a) + an.rgb;
  }
  /* the light on the face of the card falls on the tiles too, so they keep their contrast */
  if (wash > .002) { vec2 q = (vec2(abs(pc.x - CC.x), pc.y) - vec2(wsX, wsY)) / vec2(wsW, wsH), q2 = (vec2(abs(pc.x - CC.x), pc.y) - vec2(-wsX, wsY)) / vec2(wsW, wsH); float g = 1. - (1. - exp(-1.5 * dot(q, q))) * (1. - exp(-1.5 * dot(q2, q2))); col = mix(col, mix(LOW, MID, .6), (g + grain * .12 * step(.02, g)) * wash * inCard); }
  if (fo > .004) col = mix(col, vec3(1.), .26 * fo * smoothstep(.7, -.7, length(p - vec2(fx, fy)) - 23. * mix(1.25, 1., fo)));
  float edge = smoothstep(px * .5, -px * .5, dS); col = mix(col, vec3(.165), smoothstep(-1. - px, -1., dS) * .8);
  o = vec4(col * edge, edge);
}
