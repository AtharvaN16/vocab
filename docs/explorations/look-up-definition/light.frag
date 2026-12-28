#version 300 es
precision highp float;
/* The app's GenerateLight.metal, written again for the page. uMode 0: behind the card. 1: on the edge, and the definition through the lens. */
uniform int uMode; uniform vec2 uView; uniform float uPx; uniform vec2 uFrom;
uniform vec4 uCard; uniform float uR, uBase, uHgt, uBelow, uSway, uAlpha, uWrap;
uniform float uRun, uBehind, uStrength, uReach, uBend, uZoom, uText;
uniform sampler2D uDef; uniform vec4 uDefBox;
out vec4 o;
const vec3 LOW = vec3(.5255, .4667, .7059), MID = vec3(.6588, .6039, .8), HI = vec3(.8784, .8588, .9412);
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973)); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float card(vec2 p, vec2 h, float radius) {
  float r = radius * 1.2357; vec2 q = abs(p) - h + r, c = max(q, 0.);
  float corner = c.x > 0. && c.y > 0. ? pow(pow(c.x, 2.6) + pow(c.y, 2.6), 1. / 2.6) : max(c.x, c.y);
  return corner + min(max(q.x, q.y), 0.) - r;
}
vec3 ring(float u) {
  float f = fract(u) * 4., i = floor(f), k = f - i, s = k * k * (3. - 2. * k);
  vec3 a = i < 1. ? LOW : i < 2. ? MID : i < 3. ? HI : MID, b = i < 1. ? MID : i < 2. ? HI : i < 3. ? MID : LOW;
  return mix(a, b, s);
}
vec4 behind(vec2 p) {
  float w = 375., xn = (p.x - w * .5) / (w * .5), hgt = max(uHgt * (1. - .2 * xn * xn), 1.), dy = uBase - p.y;
  float v = dy >= 0. ? dy / hgt : -dy / (hgt * uBelow);
  if (uWrap > 0.) { float d = max(card(p - uCard.xy - uCard.zw * .5, uCard.zw * .5, uR), 0.) / hgt; v = mix(v, length(vec2(dy >= 0. ? 0. : v, d)), uWrap); }
  float a = exp(-1.6 * v * v) * .92 * uAlpha;
  if (a < 1. / 1024.) return vec4(0.);
  vec3 rgb = LOW + (ring((p.x - uSway) / w * .75) - LOW) * .3; vec2 g = floor(p * 2.);
  rgb = mix(rgb, vec3(step(.5, hash(g))), .07 * (.16 + .84 * hash(g + 19.19)));
  return vec4(rgb * a, a);
}
float along(vec2 q, vec2 k, float r) {
  float x = abs(q.x), y = q.y, arc = r * 1.5707963, side = k.x + arc, top = side + 2. * k.y;
  if (x > k.x && y > k.y) return k.x + r * atan(x - k.x, y - k.y);
  if (x > k.x && y < -k.y) return top + r * atan(-y - k.y, x - k.x);
  if (x - k.x > abs(y) - k.y) return side + k.y - y;
  return y > 0. ? x : top + arc + k.x - x;
}
float glint(float d) { float v = d / (d > 0. ? 120. : uBehind); return exp(-1.6 * v * v); }
vec4 edge(vec2 p) {
  vec2 h = uCard.zw * .5, q = p - h; float d = card(q, h, uR);
  if (uStrength <= 0. || d > .5 || d < -14.) return vec4(0.);
  vec2 k = h - uR; float whole = 2. * (k.x + k.y) + uR * 3.14159265, at = mix(70., whole, uRun), s = along(q, k, uR);
  float g = 1. - (1. - glint(s - at)) * (1. - glint(2. * whole - s - at)) * (1. - glint(-s - at)), n = min(d, 0.);
  float a = exp(n / mix(1.2, 2., g)) * g * uStrength * smoothstep(.5, -.5, d);
  return vec4(mix(MID, HI, .1 * g * exp(n / 1.6)) * a, a);
}
vec4 def(vec2 p) { vec2 t = (p - uDefBox.xy) / uDefBox.zw; return any(lessThan(t, vec2(0.))) || any(greaterThan(t, vec2(1.))) ? vec4(0.) : texture(uDef, t); }
vec4 lens(vec2 p) {
  vec2 c = vec2(uCard.z * .5, 2.), d = p - c; float open = (1. - smoothstep(uReach - 110., uReach, length(d))) * uText;
  if (open < 1. / 512.) return vec4(0.);
  float k = clamp(length(d) / max(uReach, 1.), 0., 1.), k2 = k * k;
  vec2 at = c + d / uZoom * (1. + uBend * (.30 * k2 * k2 * k + .02));
  float blur = (exp2(uBend * 3.4 * smoothstep(.62, 1., k)) - 1.) / 6.;
  if (blur < .12) return def(at) * open;
  vec4 sum = def(at); float all = 1.;
  for (int i = 0; i < 12; i++) { float t = (float(i) + .5) / 12., a = float(i) * 2.399963, w = exp(-1.4 * t); sum += def(at + vec2(cos(a), sin(a)) * sqrt(t) * blur * 1.7) * w; all += w; }
  return sum * open / all;
}
void main() {
  vec2 p = uFrom + vec2(gl_FragCoord.x, uView.y - gl_FragCoord.y) / uPx;
  if (uMode == 0) { o = behind(p); return; }
  vec4 t = lens(p), e = edge(p); o = e + t * (1. - e.a);
}
