/* The app's own light, from AskHalo.metal, AskRim.metal and AskGlow.swift, as one shader. "reach" of the halo and "turn" of the star are new. */
const VERT = 'attribute vec2 a; varying vec2 v; void main(){ v = a; gl_Position = vec4(a, 0., 1.); }';
const LIGHT = `precision highp float; varying vec2 v;
uniform float edge, halo, rim, top, side, drop, ring, haloRing, spread;
const vec3 HI = vec3(224.,219.,240.)/255., MID = vec3(168.,154.,204.)/255., LOW = vec3(134.,119.,180.)/255.; const vec2 S = vec2(375., 812.); const float R = 39.;
float ss(float x){ x = clamp(x,0.,1.); return x*x*(3.-2.*x); }
float erf(float x){ float s = sign(x); x = abs(x); float t = 1./(1.+.3275911*x); return s*(1.-((((1.061405429*t-1.453152027)*t+1.421413741)*t-.284496736)*t+.254829592)*t*exp(-x*x)); }
float stroke(float d, float y, float end, bool sd, float w, float g){ float k = 1./(g*1.41421356), h = w*.5, i = .5*(erf((h-d)*k)+erf((h+d)*k)); if (sd) i *= .5*(1.+erf((end-y)*k)); return i; }
vec4 over(vec4 a, vec4 b){ return vec4(a.rgb + b.rgb*(1.-a.a), a.a + b.a*(1.-a.a)); }
float sideAt(float i){ return ss(pow(abs(i/6.-1.), .8)); }
vec4 haloAt(vec2 p){
  if (halo < .001) return vec4(0.);
  float up = ss(p.y/max(edge,1.)), lv = .5625+.4375*up; vec3 tone = mix(MID, HI, up);
  float qx = abs(p.x-187.5)-(163.5-28.), qy = p.y-(edge-28.), d = length(max(vec2(qx,qy),0.))+min(max(qx,qy),0.)-28., a = lv;
  if (d > 0.) { float t = d/300., c = min(t,1.); tone = c < .4 ? mix(HI,MID,c/.4) : mix(MID,LOW,(c-.4)/.6); a = t >= 1. ? 0. : lv*exp(-3.2*t*t)*(1.-ss(t)); }
  a *= halo*.8; if (a <= 0.) return vec4(0.);
  float h = fract(sin(dot(floor(p*2.), vec2(12.9898,78.233)))*43758.5453), g = clamp(p.x/375.,0.,1.)*12., i = min(floor(g),11.);
  a = clamp(a+(h-.5)*3./255.,0.,1.)*(spread+(1.-spread)*mix(sideAt(i),sideAt(i+1.),g-i));
  a *= 1.-smoothstep(haloRing-300., haloRing, distance(p, vec2(187.5, 15.)));
  return vec4(tone*a, a);
}
vec4 rimAt(vec2 p){
  if (rim < .002) return vec4(0.);
  float end = R+drop, e = 1.5, d = 1e6, dy = p.y-R; bool sd = false; vec4 c = vec4(0.), band = vec4(0.);
  if (p.y < 120.) { float t = p.y/120., a = .5*(1.-ss(t)); vec3 s = t < .4 ? mix(HI,MID,t/.4) : mix(MID,LOW,(t-.4)/.6); band = vec4(s*a, a); }
  if (p.y >= R) { d = min(abs(p.x-e), abs(p.x-(S.x-e))); sd = true; }
  if (p.x >= R && p.x <= S.x-R && abs(p.y-e) < d) { d = abs(p.y-e); sd = false; }
  if (dy <= 0.) { float q = 1e6; if (p.x <= R) q = abs(length(vec2(p.x-R,dy))-(R-e)); if (p.x >= S.x-R) q = min(q, abs(length(vec2(p.x-S.x+R,dy))-(R-e))); if (q < d) { d = q; sd = false; } }
  if (d <= 121. && p.y <= end+121.) { float a = .3*stroke(d,p.y,end,sd,64.,27.3); c = vec4(LOW*a,a); a = .28*stroke(d,p.y,end,sd,34.,14.56); c = over(vec4(MID*a,a),c); a = .2*stroke(d,p.y,end,sd,14.,7.28); c = over(vec4(HI*a,a),c); }
  c = over(c, band);
  float y = p.y, m = y < R*.9 ? mix(top,(top+side)*.5,y/(R*.9)) : y < R+drop*.3 ? mix((top+side)*.5,side,(y-R*.9)/(R*.1+drop*.3)) : y < R+drop*.55 ? mix(side,.6*side,(y-R-drop*.3)/(drop*.25)) : y < R+drop*.8 ? mix(.6*side,.18*side,(y-R-drop*.55)/(drop*.25)) : mix(.18*side,0.,clamp((y-R-drop*.8)/(drop*.2),0.,1.));
  return c*m*rim*(1.-smoothstep(max(0.,ring-140.), ring, distance(p, vec2(187.5,15.))));
}
void main(){ vec2 p = vec2(v.x*.5+.5, .5-v.y*.5)*S; gl_FragColor = over(rimAt(p), haloAt(p)); }`;

const STAR = `precision highp float; varying vec2 v; /* one unit is one point of a star of 42 points */
uniform float tilt, turn, body, shine, grey, alpha, px;
const vec3 HI = vec3(224.,219.,240.)/255., MID = vec3(168.,154.,204.)/255., LOW = vec3(134.,119.,180.)/255.; const float C = 24.9, R = 25.2;
float inside(vec2 p, float k){ vec2 q = abs(p); float a = length(q-vec2(C))-R, b = length(q-vec2(C,-C))-R, c = length(q-vec2(-C,C))-R, m = min(b,c); if (k > .01) { float h = clamp(.5+.5*(m-a)/k,0.,1.); a = mix(m,a,h)-k*h*(1.-h); h = clamp(.5+.5*(min(b,c)-a)/k,0.,1.); } else a = min(a,m); return min(a, (21.-q.x-q.y)*.707); }
float solid(vec3 p){ float s = inside(p.xy, 2.*body), u = (10.-s)/10.; return (length(vec2(max(u,0.), p.z/7.))-1.)*7.; }
mat2 rot(float a){ float c = cos(a), s = sin(a); return mat2(c,-s,s,c); }
vec4 at(vec2 p){
  vec2 q = rot(tilt)*p; vec3 tint = mix(mix(HI,LOW,clamp((q.x-q.y)/96.+.5,0.,1.)), vec3(.56), grey);
  if (body < .01) return vec4(tint, smoothstep(-px, px, inside(q,0.)));
  mat2 T = rot(turn); vec3 o = vec3(q, 24.), d = vec3(0.,0.,-1.); o.xz = T*o.xz; d.xz = T*d.xz; float t = 0.; bool hit = false;
  for (int i = 0; i < 56; i++) { float g = solid(o+d*t); if (g < .02) { hit = true; break; } t += g; if (t > 48.) break; }
  if (!hit) return vec4(0.);
  vec3 s = o+d*t; vec2 e = vec2(.12,0.); vec3 n = normalize(vec3(solid(s+e.xyy)-solid(s-e.xyy), solid(s+e.yxy)-solid(s-e.yxy), solid(s+e.yyx)-solid(s-e.yyx))); n.xz = n.xz*T;
  float rimmed = pow(1.-clamp(n.z,0.,1.), 2.5), a = pow(max(dot(n, normalize(vec3(.50,.72,.58))),0.), 60.), b = pow(max(dot(n, normalize(vec3(-.62,-.62,.60))),0.), 70.);
  vec3 lit = mix(tint, mix(HI,LOW,clamp(.5-.55*n.y+.35*n.x,0.,1.)), .7); lit = mix(lit, LOW*.55, rimmed*.65) + vec3(1.)*(a+.55*b);
  return vec4(mix(tint, lit, shine), 1.);
}
void main(){ vec4 c = vec4(0.); for (int i = 0; i < 4; i++) { vec2 j = (vec2(mod(float(i),2.), floor(float(i)*.5))-.5)*.5*px; vec4 s = at(v*30.+j); c += vec4(s.rgb*s.a, s.a); } c *= .25*alpha; gl_FragColor = c; }`;

function program(canvas, frag) {
  const gl = canvas.getContext('webgl', { premultipliedAlpha: true, alpha: true, antialias: false, preserveDrawingBuffer: true }), p = gl.createProgram();
  for (const [type, src] of [[gl.VERTEX_SHADER, VERT], [gl.FRAGMENT_SHADER, frag]]) { const s = gl.createShader(type); gl.shaderSource(s, src); gl.compileShader(s); if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) throw Error(gl.getShaderInfoLog(s)); gl.attachShader(p, s); }
  gl.linkProgram(p); gl.useProgram(p); gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]), gl.STATIC_DRAW); gl.enableVertexAttribArray(0); gl.bindAttribLocation(p, 0, 'a'); gl.vertexAttribPointer(gl.getAttribLocation(p, 'a'), 2, gl.FLOAT, false, 0, 0);
  const at = {}; return { gl, set(o) { for (const k in o) gl.uniform1f(at[k] ??= gl.getUniformLocation(p, k), o[k]); }, clear() { gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT); }, paint() { gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4); } };
}
