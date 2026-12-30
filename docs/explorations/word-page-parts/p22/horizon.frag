#version 300 es
/* The app's own light while AI writes: app/Vocab/HorizonGlow.metal, line for line, in Theme.aiGlow */
precision highp float;
uniform vec2 uSize; uniform float uBase, uHeight, uSway, uAlpha;
out vec4 o;
const vec3 LOW = vec3(.525, .467, .706), MID = vec3(.659, .604, .8), HI = vec3(.878, .859, .941);
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973)); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
vec3 ring(float u) { float f = fract(u) * 4., i = floor(f), k = f - i, s = k * k * (3. - 2. * k); vec3 a = i < 1. ? LOW : i < 2. ? MID : i < 3. ? HI : MID, b = i < 1. ? MID : i < 2. ? HI : i < 3. ? MID : LOW; return mix(a, b, s); }
void main() {
  vec2 p = vec2(gl_FragCoord.x, uSize.y - gl_FragCoord.y) * 375. / uSize.x;
  float xn = (p.x - 187.5) / 187.5, h = max(uHeight * (1. - .2 * xn * xn), 1.), dy = uBase - p.y, v = dy >= 0. ? dy / h : -dy / (h * 1.45), a = clamp(exp(-1.6 * v * v) * .92 * uAlpha, 0., 1.);
  vec3 c = ring((p.x - uSway) / 375. * .75); vec2 g = floor(p * 2.);
  c = mix(c, vec3(step(.5, hash(g))), .07 * (.16 + .84 * hash(g + 19.19)));
  o = vec4(c * a, a);
}
