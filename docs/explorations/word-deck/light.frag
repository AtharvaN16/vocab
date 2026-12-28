#version 300 es
precision highp float;
/* uMode 0: the face of a card (opaque). 1: the Generate light behind the card (see generate-light, "On the edge, quieter") */
uniform vec2 uR; uniform int uMode; uniform float uG[10];
out vec4 o;
const vec2 CH = vec2(163.5, 235.), CC = vec2(187.5, 476.);
const vec3 LOW = vec3(.525, .467, .706), MID = vec3(.659, .604, .8), HI = vec3(.878, .859, .941);
float sat(float x) { return clamp(x, 0., 1.); }
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973)); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float bell(float x) { return exp(-x * x); }
float box(vec2 p, vec2 c, vec2 h, float r) { vec2 q = abs(p - c) - h + r; return length(max(q, 0.)) + min(max(q.x, q.y), 0.) - r; }
/* how far along the edge, from the middle of the bottom (0) up either side to the middle of the top (773) */
float along(vec2 q) { float x = abs(q.x), y = q.y; vec2 k = vec2(135.5, 207.);
  if (x > k.x && y > k.y) return 135.5 + 28. * atan(x - k.x, y - k.y);
  if (x > k.x && y < -k.y) return 593.5 + 28. * atan(-y - k.y, x - k.x);
  if (x - k.x > abs(y) - k.y) return 179.5 + k.y - y;
  return y > 0. ? x : 773. - x; }
float glint(float d, float head, float tail) { d /= d > 0. ? head : tail; return exp(-1.6 * d * d); }
vec3 flowTone(float x) { float f = fract(x / 375. * .75) * 4., i = floor(f), k = smoothstep(0., 1., f - i); vec3 a = i < 1. ? LOW : i < 2. ? MID : i < 3. ? HI : MID, b = i < 1. ? MID : i < 2. ? HI : i < 3. ? MID : LOW; return mix(a, b, k); }

void main() {
  vec2 uv = gl_FragCoord.xy / uR; uv.y = 1. - uv.y; float grain = hash(floor(gl_FragCoord.xy)) - .5;
  if (uMode == 1) {
    vec2 p = uv * vec2(375., 812.), pc = (p - CC + vec2(0., 5. * uG[9])) / (1. + .022 * uG[9]) + CC; float dC = box(pc, CC, CH, 28.), xn = (p.x - 187.5) / 187.5;
    float hg = max(uG[2] * (1. - .2 * xn * xn), 1.), dy = uG[1] - p.y, v = dy >= 0. ? dy / hg : -dy / (hg * uG[3]); v = mix(v, length(vec2(dy >= 0. ? 0. : v, max(dC, 0.) / hg)), uG[5]);
    vec3 ft = flowTone(p.x - uG[4]); float a = exp(-1.6 * v * v) * .92 * uG[0]; a = sat(a + grain * .008 * smoothstep(0., .02, a)); o = vec4((LOW + (ft - LOW) * .3 + grain * .035) * a, a); return;
  }
  vec2 p = uv * vec2(327., 470.); vec3 col = vec3(.149);
  if (uG[6] > .002) { float s = along(p - CH), g = 1. - (1. - glint(s - uG[7], 120., uG[8])) * (1. - glint(1546. - s - uG[7], 120., uG[8])) * (1. - glint(-s - uG[7], 120., uG[8])), d = min(box(p, CH, CH, 28.), 0.); col = mix(col, mix(MID, HI, .1 * g * exp(d / 1.6)), exp(d / mix(1.2, 2., g)) * g * uG[6]); }
  o = vec4(col + grain * .0045, 1.);
}
