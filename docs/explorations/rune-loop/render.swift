import Foundation
import Metal
import MetalPerformanceShaders
import MetalKit

let shaderSrc = """
#include <metal_stdlib>
using namespace metal;
struct U { float4 p[32]; };

float sdSuper(float2 p, float2 ab, float n) {
    float2 a = max(abs(p) / ab, float2(1e-4));
    float S = max(pow(a.x, n) + pow(a.y, n), 1e-6);
    float F = pow(S, 1.0 / n) - 1.0;
    float k = pow(S, 1.0 / n - 1.0);
    float2 g = float2(pow(a.x, n - 1.0) / ab.x, pow(a.y, n - 1.0) / ab.y) * k;
    return F / max(length(g), 1e-5);
}
float sdRoundBox(float2 p, float2 b, float r) {
    float2 q = abs(p) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

kernel void masks(texture2d<float, access::write> out [[texture(0)]], constant U& u [[buffer(0)]], uint2 gid [[thread_position_in_grid]]) {
    float2 sz = float2(out.get_width(), out.get_height());
    if (gid.x >= uint(sz.x) || gid.y >= uint(sz.y)) return;
    float2 p = float2(gid) + 0.5 - sz * 0.5 - u.p[24].xy;
    float sc = u.p[15].y;
    float hw = u.p[9].x * sc, hh = u.p[9].y * sc, r = u.p[9].z * sc, taper = u.p[9].w;
    float yn = p.y / hh;
    float2 q = float2(p.x / max(1.0 - taper * yn, 0.2), p.y);
    float d = mix(sdSuper(q, float2(hw, hh), r), sdRoundBox(q, float2(hw, hh), u.p[24].w * sc), u.p[24].z);
    int shape = int(u.p[30].z + 0.5);
    float R = sqrt(hw * hh);
    float dCirc = length(q) - R * 0.92;
    float aw = hw * 1.02, top = -hh + aw;
    float dArc = length(q - float2(0, top)) - aw;
    float dArch = q.y < top ? dArc : min(dArc, sdRoundBox(q - float2(0, (top + hh) * 0.5), float2(aw, (hh - top) * 0.5), 28.0 * sc));
    float2 bd = float2(hw * 1.18, hh * 1.12) - 40.0 * sc;
    float2 ad = abs(q);
    float dDiam = (ad.x / bd.x + ad.y / bd.y - 1.0) * (bd.x * bd.y / length(bd)) - 40.0 * sc;
    float2 ah = abs(q.yx);
    float rr = R * 0.98 - 36.0 * sc;
    const float3 kh = float3(-0.866025404, 0.5, 0.577350269);
    ah -= 2.0 * min(dot(kh.xy, ah), 0.0) * kh.xy;
    ah -= float2(clamp(ah.x, -kh.z * rr, kh.z * rr), rr);
    float dHex = length(ah) * sign(ah.y) - 36.0 * sc;
    if (shape == 1) d = dCirc;
    if (shape == 2) d = dArch;
    if (shape == 3) d = dDiam;
    if (shape == 4) d = dHex;
    d = mix(d, dCirc, u.p[31].x);
    d = mix(d, dDiam, u.p[31].y);
    d = mix(d, dArch, u.p[31].z);
    float m = clamp(0.5 - d, 0.0, 1.0);
    float2 pb = u.p[11].xy * sc;
    float dp = sdSuper(p - float2(0, u.p[11].z * sc), pb, 2.6);
    float g = clamp(0.5 - dp, 0.0, 1.0);
    out.write(float4(m, g, 0, 1), gid);
}

float3 oklabToLinear(float3 c) {
    float l_ = c.x + 0.3963377774 * c.y + 0.2158037573 * c.z;
    float m_ = c.x - 0.1055613458 * c.y - 0.0638541728 * c.z;
    float s_ = c.x - 0.0894841775 * c.y - 1.2914855480 * c.z;
    float l = l_ * l_ * l_, m = m_ * m_ * m_, s = s_ * s_ * s_;
    return float3(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
                 -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
                 -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s);
}
float toLinear(float c) { c = clamp(c, 0.0, 1.0); return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4); }
float3 linearToOklab(float3 c) {
    float l = 0.4122214708 * c.x + 0.5363325363 * c.y + 0.0514459929 * c.z;
    float m = 0.2119034982 * c.x + 0.6806995451 * c.y + 0.1073969566 * c.z;
    float s = 0.0883024619 * c.x + 0.2817188376 * c.y + 0.6299787005 * c.z;
    l = pow(max(l, 0.0), 1.0 / 3.0); m = pow(max(m, 0.0), 1.0 / 3.0); s = pow(max(s, 0.0), 1.0 / 3.0);
    return float3(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s, 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s, 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s);
}
float toSrgb(float x) { x = clamp(x, 0.0, 1.0); return x <= 0.0031308 ? 12.92 * x : 1.055 * pow(x, 1.0 / 2.4) - 0.055; }

float3 crs(float3 p0, float3 p1, float3 p2, float3 p3, float t) {
    float t2 = t * t, t3 = t2 * t;
    return 0.5 * (2.0 * p1 + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3);
}
float ease(float t) { t = clamp(t, 0.0, 1.0); return t * 0.45 + t * t * (3.0 - 2.0 * t) * 0.55; }
float3 ramp4(float w, float3 a, float3 b, float3 c, float3 d, float sa, float sb) {
    w = clamp(w, 0.0, 1.0);
    if (w < sa) return mix(a, b, ease(w / sa));
    if (w < sb) return mix(b, c, ease((w - sa) / (sb - sa)));
    return mix(c, d, ease((w - sb) / (1.0 - sb)));
}
float segD(float2 p, float2 a, float2 b) { float2 pa = p - a, ba = b - a; float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0); return length(pa - ba * h); }
float hash(float2 p) { float3 p3 = fract(float3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }

kernel void compose(texture2d<float> tSoft [[texture(0)]], texture2d<float> tHalo [[texture(1)]],
                    texture2d<float> tCore [[texture(2)]], texture2d<float> tPlume [[texture(3)]],
                    texture2d<float> tSoft2 [[texture(4)]], texture2d<float> tEdge [[texture(5)]],
                    texture2d<float> tTop [[texture(6)]], texture2d<float, access::write> out [[texture(7)]], constant U& u [[buffer(0)]], uint2 gid [[thread_position_in_grid]]) {
    float2 sz = float2(out.get_width(), out.get_height());
    if (gid.x >= uint(sz.x) || gid.y >= uint(sz.y)) return;
    constexpr sampler s(filter::linear, address::clamp_to_edge, coord::pixel);
    float2 pix = float2(gid) + 0.5;
    float2 p = pix - sz * 0.5 - u.p[24].xy;
    float sc = u.p[15].y;
    float yn = p.y / (u.p[9].y * sc);
    float2 uv = pix / sz;
    float w = mix(tSoft.sample(s, pix).r, tSoft2.sample(s, pix).r, u.p[18].z * smoothstep(u.p[18].w, u.p[18].w - 0.75, yn));
    float crisp = u.p[29].x;
    w = mix(w, smoothstep(0.44, 0.56, w), crisp);
    float3 bg = mix(u.p[0].xyz, u.p[1].xyz, smoothstep(0.0, 1.0, uv.y));
    float cr = length(uv * 2.0 - 1.0);
    bg = mix(bg, u.p[13].xyz, u.p[13].w * smoothstep(0.85, 1.4, cr));
    bg = mix(bg, float3(0.0, 0.0, 0.0), u.p[30].y);
    float hb = tHalo.sample(s, pix).r * mix(1.0, smoothstep(-1.3, 1.0, yn), u.p[15].x);
    float3 outside = mix(bg, u.p[2].xyz, u.p[2].w * u.p[29].z * smoothstep(0.0, 0.35, hb));
    float pl = tPlume.sample(s, pix).g;
    outside = mix(outside, u.p[3].xyz, u.p[3].w * u.p[30].w * mix(smoothstep(0.0, 0.75, pl), smoothstep(0.3, 0.4, pl), crisp));
    float c = tCore.sample(s, pix - float2(0, u.p[7].w * sc)).r;
    float cw = smoothstep(u.p[10].y, u.p[10].z, c);
    cw = mix(cw, mix(0.5 * smoothstep(0.30, 0.36, cw) + 0.5 * smoothstep(0.64, 0.70, cw), smoothstep(0.47, 0.53, cw), u.p[30].x), crisp);
    float3 body = ramp4(cw, u.p[6].xyz, u.p[14].xyz, u.p[20].xyz, u.p[7].xyz, u.p[21].x, u.p[21].y);
    float mt = u.p[18].z * smoothstep(u.p[18].w, u.p[18].w - 0.75, yn);
    float ct = tTop.sample(s, pix - float2(0, u.p[18].x * sc)).r;
    float topW = u.p[8].w * (1.0 - smoothstep(u.p[10].x - 0.1, u.p[10].x + 0.6, ct)) * smoothstep(0.6, -0.2, yn);
    float gl = smoothstep(0.12, 0.42, tSoft.sample(s, pix).r - tEdge.sample(s, pix).r);
    gl = mix(gl, smoothstep(0.4, 0.5, gl), crisp);
    gl *= mix(1.0, smoothstep(0.7, -0.9, yn), u.p[18].y);
    gl *= mix(1.0, smoothstep(0.5, 0.95, abs(p.x) / (u.p[9].x * sc)), u.p[16].z);
    float3 topHi = mix(u.p[8].xyz, u.p[19].xyz, u.p[19].w);
    float3 topLo = float3(u.p[8].x * 0.6, u.p[8].y * 0.9, u.p[8].z * 0.9);
    topW = mix(topW, u.p[8].w * smoothstep(0.42, 0.52, topW / max(u.p[8].w, 1e-3)), crisp);
    float tt = topW / max(u.p[8].w, 1e-3);
    float3 bandRamp = mix(body, ramp4(tt, body, mix(body, u.p[8].xyz, 0.55), u.p[8].xyz, topHi, 0.45, 0.8), min(u.p[8].w, 1.0));
    body = mix(mix(body, u.p[8].xyz, topW), bandRamp, clamp(u.p[19].w * 2.0, 0.0, 1.0));
    body = mix(body, u.p[17].xyz, u.p[17].w * gl);
    float es = max(u.p[18].y * 0.0 + 6.0, 6.0);
    float exr = tEdge.sample(s, pix + float2(es, 0)).r, exl = tEdge.sample(s, pix - float2(es, 0)).r;
    float eyd = tEdge.sample(s, pix + float2(0, es)).r, eyu = tEdge.sample(s, pix - float2(0, es)).r;
    float2 grad = float2(exr - exl, eyd - eyu) / (2.0 * es);
    float3 nrm = normalize(float3(-grad * u.p[23].w, 1.0));
    float3 hv = normalize(float3(-0.35, -0.75, 0.0) + float3(0.0, 0.0, 1.6));
    float spec = pow(max(dot(nrm, hv), 0.0), 40.0) * smoothstep(0.02, 0.12, length(grad) * u.p[23].w);
    float rimShade = smoothstep(0.0, 0.5, dot(nrm.xy, float2(0.35, 0.75))) * smoothstep(0.02, 0.15, length(grad) * u.p[23].w);
    body = mix(body, float3(min(body.x + 0.35, 0.99), body.y * 0.4, body.z * 0.4), clamp(spec * u.p[23].z, 0.0, 1.0));
    body = float3(body.x * (1.0 - 0.35 * rimShade * u.p[23].z), body.yz);
    float lowW = u.p[12].w * smoothstep(u.p[16].x, 1.05, yn);
    lowW = mix(lowW, u.p[12].w * smoothstep(0.45, 0.55, lowW / max(u.p[12].w, 1e-3)), crisp);
    body = mix(body, u.p[12].xyz, lowW);
    float mtC = mt * smoothstep(-0.25, -0.85, yn);
    float3 fa = mix(u.p[4].xyz, u.p[3].xyz, mtC), fb = mix(u.p[5].xyz, u.p[19].xyz, mtC);
    float fk = u.p[23].y;
    fa = mix(mix(outside, body, u.p[4].w), fa, fk); fb = mix(mix(outside, body, u.p[5].w), fb, fk);
    float3 col = ramp4(w, outside, fa, fb, body, u.p[4].w, u.p[5].w);
    if (u.p[26].w > 0.001 || u.p[27].w > 0.001) {
        float2 rp = pix - sz * 0.5 - u.p[26].xy;
        float rs = u.p[26].z / 64.0;
        float rd = segD(rp, float2(0, -32.0 * rs), float2(0, 32.0 * rs));
        rd = min(rd, segD(rp, float2(-20.0 * rs, -20.0 * rs), float2(20.0 * rs, 20.0 * rs)));
        rd = min(rd, segD(rp, float2(20.0 * rs, -20.0 * rs), float2(-20.0 * rs, 20.0 * rs)));
        float lw = u.p[26].z * 0.085 * 0.5;
        float glow = exp(-max(rd - lw, 0.0) / max(u.p[28].w, 0.5)) * u.p[27].w;
        col = mix(col, u.p[28].xyz, clamp(glow, 0.0, 1.0));
        col = mix(col, u.p[27].xyz, clamp(lw + 0.75 - rd, 0.0, 1.0) * u.p[26].w);
    }
    float3 lin = oklabToLinear(col);
    float n = (hash(pix + u.p[16].y * 97.0) - 0.5) / 255.0;
    out.write(float4(toSrgb(lin.x) + n, toSrgb(lin.y) + n, toSrgb(lin.z) + n, 1), gid);
}

kernel void post(texture2d<float> src [[texture(0)]], texture2d<float, access::write> out [[texture(1)]], texture2d<float> bloom [[texture(2)]], texture2d<float> shot [[texture(3)]], constant U& u [[buffer(0)]], uint2 gid [[thread_position_in_grid]]) {
    float2 sz = float2(out.get_width(), out.get_height());
    if (gid.x >= uint(sz.x) || gid.y >= uint(sz.y)) return;
    constexpr sampler s(filter::linear, address::clamp_to_edge, coord::pixel);
    float2 pix = float2(gid) + 0.5;
    if (u.p[25].y > 0.5) pix.y = sz.y - pix.y;
    float2 dir = (pix - sz * 0.5) / (sz.y * 0.5);
    float k = u.p[10].w;
    float r = src.sample(s, pix + dir * k).r;
    float g = src.sample(s, pix).g;
    float b = src.sample(s, pix - dir * k).b;
    float baseL = dot(float3(r, g, b), float3(0.2126, 0.7152, 0.0722));
    float3 bl = bloom.sample(s, pix).rgb * u.p[23].x * (1.0 - 0.85 * smoothstep(0.45, 0.9, baseL));
    float3 sc3 = 1.0 - (1.0 - float3(r, g, b)) * (1.0 - bl);
    r = sc3.r; g = sc3.g; b = sc3.b;
    if (u.p[22].x > 1.5 && u.p[22].x < 2.5) {
        float3 lab = linearToOklab(float3(toLinear(r), toLinear(g), toLinear(b)));
        float L = lab.x, C = length(lab.yz);
        float hh = fmod(atan2(lab.z, lab.y) * 57.29578 + 360.0, 360.0);
        const float H[8] = {4.2, 18.8, 45.4, 74.0, 88.3, 161.7, 269.6, 364.2};
        const float CC[8] = {0.147, 0.182, 0.113, 0.136, 0.145, 0.110, 0.158, 0.147};
        if (hh < 4.2) hh += 360.0;
        int i = 0;
        for (int j = 0; j < 7; j++) { if (hh >= H[j]) i = j; }
        float ts = smoothstep(0.0, 1.0, (hh - H[i]) / (H[i + 1] - H[i]));
        float hT = mix(H[i], H[i + 1], ts) * 0.0174533, cT = mix(CC[i], CC[i + 1], ts);
        float L1 = mix(0.0, 0.95, pow(smoothstep(0.06, 1.0, L), 1.1));
        float pres = smoothstep(0.015, 0.07, C);
        float L2 = mix(L1, max(L1, 0.5 + 0.45 * L1), smoothstep(0.02, 0.12, C) * smoothstep(0.12, 0.5, L1) * u.p[29].w);
        float2 uv = pix / sz;
        L2 = clamp(L2 + u.p[29].y * (0.5 - (uv.x + uv.y) * 0.5) * smoothstep(0.1, 0.3, L2), 0.0, 0.97);
        float C2 = cT * 1.1 * pres * smoothstep(0.05, 0.35, L2) * (1.0 - 0.5 * smoothstep(0.8, 0.95, L2));
        float3 o = oklabToLinear(float3(L2, C2 * cos(hT), C2 * sin(hT)));
        out.write(float4(toSrgb(o.x), toSrgb(o.y), toSrgb(o.z), 1), gid);
        return;
    }
    if (u.p[22].x > 0.5) {
        float3 lin = float3(toLinear(r), toLinear(g), toLinear(b));
        float3 lab = linearToOklab(lin);
        float L = lab.x, C = length(lab.yz), h = atan2(lab.z, lab.y);
        float hDeg = h * 57.29578;
        float hc = u.p[22].y, hs = u.p[22].z;
        float h2 = (hc + hs * sin((hDeg + 60.0) * 0.0174533) * smoothstep(0.015, 0.07, C)) * 0.0174533;
        bool motifGlow = u.p[22].x > 2.5;
        if (motifGlow) {
            const float H[8] = {4.2, 18.8, 45.4, 74.0, 88.3, 161.7, 269.6, 364.2};
            float hh = fmod(hDeg + 360.0, 360.0);
            if (hh < 4.2) hh += 360.0;
            int i = 0;
            for (int j = 0; j < 7; j++) { if (hh >= H[j]) i = j; }
            float ts = smoothstep(0.0, 1.0, (hh - H[i]) / (H[i + 1] - H[i]));
            h2 = mix(H[i], H[i + 1], ts) * 0.0174533;
        }
        float t = pow(smoothstep(0.1, 1.08, L), 1.2);
        float L2 = mix(0.03, 0.965, t);
        float C2 = clamp(C * 0.8 + 0.04, 0.0, 0.2);
        C2 *= smoothstep(0.02, 0.2, L2) * (1.0 - 0.55 * smoothstep(0.8, 0.965, L2));
        if (!motifGlow) h2 += (L2 - 0.85) * 0.5 * smoothstep(0.78, 0.95, L2);
        if (motifGlow) C2 *= u.p[31].w;
        if (motifGlow) { float hd = h2 * 57.29578; float warm = smoothstep(52.0, 64.0, hd) * (1.0 - smoothstep(100.0, 130.0, hd)); h2 = (hd - warm * (1.0 - smoothstep(0.55, 0.82, L2)) * (hd - 48.0)) * 0.0174533; }
        float3 lab2 = float3(L2, C2 * cos(h2), C2 * sin(h2));
        float3 o = oklabToLinear(lab2);
        out.write(float4(toSrgb(o.x), toSrgb(o.y), toSrgb(o.z), 1), gid);
        return;
    }
    if (u.p[25].x > 0.001) {
        constexpr sampler ns(filter::linear, address::clamp_to_edge, coord::normalized);
        float3 sh = shot.sample(ns, pix / sz).rgb;
        float3 o = mix(float3(r, g, b), sh, u.p[25].x);
        r = o.r; g = o.g; b = o.b;
    }
    out.write(float4(r, g, b, 1), gid);
}
"""

func srgbToLinear(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
func hexToOklab(_ h: String) -> [Double] {
    let v = UInt32(h.replacingOccurrences(of: "#", with: ""), radix: 16)!
    let r = srgbToLinear(Double(v >> 16 & 255) / 255), g = srgbToLinear(Double(v >> 8 & 255) / 255), b = srgbToLinear(Double(v & 255) / 255)
    let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
    let m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
    let s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
    return [0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
            1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
            0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s]
}

let args = CommandLine.arguments
let json = try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: args[1]))) as! [String: Any]
let L = json["length"] as? Double ?? 12
let defaults = json["defaults"] as! [String: Any]
let rawKeys = json["keys"] as! [[String: Any]]
func value(_ any: Any) -> [Double] { if let s = any as? String { return hexToOklab(s) } else { return [(any as! NSNumber).doubleValue] } }
var keyVals: [(t: Double, v: [String: [Double]])] = []
var prev = defaults
for k in rawKeys {
    var merged = prev
    for (kk, vv) in k { merged[kk] = vv }
    prev = merged
    var vals: [String: [Double]] = [:]
    for (kk, vv) in merged where kk != "t" && kk != "mid2" { vals[kk] = value(vv) }
    if let m2 = k["mid2"] { vals["mid2"] = value(m2) } else { let a = vals["mid"]!, b = vals["core"]!; vals["mid2"] = zip(a, b).map { ($0 + $1) / 2 } }
    keyVals.append((t: (k["t"] as! NSNumber).doubleValue, v: vals))
}

func keyTime(_ k: Int) -> Double {
    let n = keyVals.count
    if noLoop { let c = min(max(k, 0), n - 1); return keyVals[c].t + Double(k - c) }
    let wraps = Int(floor(Double(k) / Double(n)))
    let idx = ((k % n) + n) % n
    return keyVals[idx].t + Double(wraps) * L
}
func keyVal(_ k: Int, _ name: String) -> [Double] { let n = keyVals.count; if noLoop { return keyVals[min(max(k, 0), n - 1)].v[name]! }; return keyVals[((k % n) + n) % n].v[name]! }
func slope(_ k: Int, _ name: String, _ c: Int) -> Double {
    let tl = keyTime(k) - keyTime(k - 1), tr = keyTime(k + 1) - keyTime(k)
    let dl = (keyVal(k, name)[c] - keyVal(k - 1, name)[c]) / tl
    let dr = (keyVal(k + 1, name)[c] - keyVal(k, name)[c]) / tr
    if dl * dr <= 0 { return 0 }
    let w1 = 2 * tr + tl, w2 = tr + 2 * tl
    return (w1 + w2) / (w1 / dl + w2 / dr)
}
func sample(_ name: String, _ T: Double) -> [Double] {
    let n = keyVals.count
    var i = n - 1
    for j in 0..<n where keyVals[j].t <= T { i = j }
    let t0 = keyTime(i), t1 = keyTime(i + 1)
    let TT = T < t0 ? T + L : T
    let h = t1 - t0
    let u = (TT - t0) / h
    let u2 = u * u, u3 = u2 * u
    let h00 = 2 * u3 - 3 * u2 + 1, h10 = u3 - 2 * u2 + u, h01 = -2 * u3 + 3 * u2, h11 = u3 - u2
    let P1 = keyVal(i, name), P2 = keyVal(i + 1, name)
    return (0..<P1.count).map { c in
        h00 * P1[c] + h10 * h * slope(i, name, c) + h01 * P2[c] + h11 * h * slope(i + 1, name, c)
    }
}

let lilacMode = CommandLine.arguments.count > 3 && CommandLine.arguments[3] == "lilac"
let motifMode = CommandLine.arguments.count > 3 && CommandLine.arguments[3] == "motif"
let motifGlowMode = CommandLine.arguments.count > 3 && CommandLine.arguments[3] == "motifglow"
let crispAmt = Double(ProcessInfo.processInfo.environment["CRISP"] ?? "0")!
let sweepAmt = Double(ProcessInfo.processInfo.environment["SWEEP"] ?? "0")!
let haloK = Double(ProcessInfo.processInfo.environment["HALOK"] ?? "1")!
let liftAmt = Double(ProcessInfo.processInfo.environment["LIFT"] ?? "0")!
let twoTone = ProcessInfo.processInfo.environment["TWOTONE"] != nil
let bgDark = Double(ProcessInfo.processInfo.environment["BGDARK"] ?? "0")!
let plumeK = Double(ProcessInfo.processInfo.environment["PLUMEK"] ?? "1")!
let chromaAmt = Double(ProcessInfo.processInfo.environment["CHROMA"] ?? "1")!
let shapeIdx = Double(["card": 0, "circle": 1, "arch": 2, "diamond": 3, "hexagon": 4][ProcessInfo.processInfo.environment["SHAPE"] ?? "card"]!)
let softFloor = Double(ProcessInfo.processInfo.environment["SOFT"] ?? "0")!
let bloomAmt = Double(ProcessInfo.processInfo.environment["BLOOM"] ?? "0")!
let fringeAmt = Double(ProcessInfo.processInfo.environment["FRINGE"] ?? "1")!
let hueCenter = Double(ProcessInfo.processInfo.environment["HUE"] ?? "293")!
let hueSpread = Double(ProcessInfo.processInfo.environment["SPREAD"] ?? "26")!
let specAmt = Double(ProcessInfo.processInfo.environment["SPEC"] ?? "0")!
let specBump = Double(ProcessInfo.processInfo.environment["BUMP"] ?? "60")!
let caScale = Double(ProcessInfo.processInfo.environment["CA"] ?? "1")!
let W = Int(ProcessInfo.processInfo.environment["W"] ?? "720")!, H = Int(ProcessInfo.processInfo.environment["H"] ?? "900")!
let frameCount = Int(ProcessInfo.processInfo.environment["FRAMES"] ?? "360")!
let flipY = ProcessInfo.processInfo.environment["FLIPY"] != nil
let timeScale = Double(ProcessInfo.processInfo.environment["TIMESCALE"] ?? "1")!
var runeOff = false
var runeInk: [Double]? = nil
var inkMix = 0.0
let runeAuto = ProcessInfo.processInfo.environment["RUNEAUTO"] != nil
let noLoop = ProcessInfo.processInfo.environment["NOLOOP"] != nil
let dev = MTLCreateSystemDefaultDevice()!
let lib = try! dev.makeLibrary(source: shaderSrc, options: nil)
func pipe(_ n: String) -> MTLComputePipelineState { try! dev.makeComputePipelineState(function: lib.makeFunction(name: n)!) }
let pMasks = pipe("masks"), pCompose = pipe("compose"), pPost = pipe("post")
func tex(_ f: MTLPixelFormat) -> MTLTexture {
    let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: f, width: W, height: H, mipmapped: false)
    d.usage = [.shaderRead, .shaderWrite]; d.storageMode = .shared
    return dev.makeTexture(descriptor: d)!
}
let tMask = tex(.rgba16Float), tSoft = tex(.rgba16Float), tHalo = tex(.rgba16Float), tCore = tex(.rgba16Float), tPlume = tex(.rgba16Float), tSoft2 = tex(.rgba16Float), tEdge = tex(.rgba16Float), tTop = tex(.rgba16Float), tBloom = tex(.rgba16Float), tCol = tex(.rgba16Float), tOut = tex(.rgba8Unorm)
let tShot: MTLTexture = {
    if let path = ProcessInfo.processInfo.environment["SHOT"] {
        return try! MTKTextureLoader(device: dev).newTexture(URL: URL(fileURLWithPath: path), options: [.SRGB: false, .textureUsage: MTLTextureUsage.shaderRead.rawValue])
    }
    return tex(.rgba8Unorm)
}()
let queue = dev.makeCommandQueue()!
let tg = MTLSize(width: 16, height: 16, depth: 1), grid = MTLSize(width: (W + 15) / 16, height: (H + 15) / 16, depth: 1)

func hasKey(_ k: String) -> Bool { keyVals.first?.v[k] != nil }
func render(_ T: Double, frameIndex: Int) -> Data {
    var P = [Float](repeating: 0, count: 128)
    func set(_ i: Int, _ v: [Double], _ w: Double? = nil) { for (k, x) in v.prefix(3).enumerated() { P[i * 4 + k] = Float(x) }; if let w { P[i * 4 + 3] = Float(w) } }
    func n(_ k: String) -> Double { sample(k, T)[0] }
    set(0, sample("bgTop", T)); set(1, sample("bgBot", T))
    set(2, sample("halo", T), n("haloAmt")); set(3, sample("plume", T), n("plumeAmt"))
    set(4, sample("fA", T), n("fa")); set(5, sample("fB", T), n("fb"))
    set(6, sample("rim", T)); set(7, sample("core", T), n("coreShift"))
    set(8, sample("top", T), n("topAmt"))
    set(9, [n("hw"), n("hh"), n("rad")], n("taper"))
    set(10, [n("topEnd"), n("coreLo"), n("coreHi")], n("ca") * caScale)
    set(23, [bloomAmt, fringeAmt, specAmt], specBump)
    set(24, [n("dx"), n("dy"), n("boxMix")], n("boxR"))
    set(25, [n("shot"), flipY ? 1 : 0, 0])
    set(26, [n("runeX"), n("runeY"), n("runeSize")], runeOff ? 0 : n("runeAmt"))
    set(27, runeInk ?? sample("runeCol", T), runeOff ? 0 : n("runeGlow"))
    set(28, sample("runeGlowCol", T), n("runeGlowSize"))
    set(11, [n("plumeW"), n("plumeH"), n("plumeY")])
    set(12, sample("low", T), n("lowAmt"))
    set(13, sample("corner", T), n("cornerAmt"))
    set(14, sample("mid", T))
    set(15, [n("haloBias"), n("scale"), 0])
    set(16, [n("lowStart"), Double(frameIndex), n("glossSide")])
    set(17, sample("gloss", T), n("glossAmt"))
    set(18, [n("topOff"), n("glossTop"), n("topMelt")], n("meltY"))
    set(19, sample("top2", T), n("top2Amt"))
    set(20, sample("mid2", T))
    set(21, [n("s1"), n("s2"), 0])
    set(22, [motifGlowMode ? 3 : (motifMode ? 2 : (lilacMode ? 1 : 0)), hueCenter, hueSpread])
    set(31, [hasKey("circ") ? n("circ") : 0, hasKey("diam") ? n("diam") : 0, hasKey("arch") ? n("arch") : 0], chromaAmt)
    set(29, [crispAmt, sweepAmt, haloK], liftAmt)
    set(30, [twoTone ? 1 : 0, hasKey("bgDark") ? n("bgDark") : bgDark, shapeIdx], plumeK)
    let buf = dev.makeBuffer(bytes: P, length: P.count * 4, options: .storageModeShared)!
    let cb = queue.makeCommandBuffer()!
    var e = cb.makeComputeCommandEncoder()!
    e.setComputePipelineState(pMasks); e.setTexture(tMask, index: 0); e.setBuffer(buf, offset: 0, index: 0)
    e.dispatchThreadgroups(grid, threadsPerThreadgroup: tg); e.endEncoding()
    for (t, sigma) in [(tSoft, max(n("soft"), softFloor)), (tHalo, n("haloSize")), (tCore, n("coreSize")), (tPlume, n("plumeSize")), (tSoft2, n("soft2")), (tEdge, n("edgeSize")), (tTop, n("topSize"))] {
        MPSImageGaussianBlur(device: dev, sigma: Float(max(sigma, 0.4))).encode(commandBuffer: cb, sourceTexture: tMask, destinationTexture: t)
    }
    e = cb.makeComputeCommandEncoder()!
    e.setComputePipelineState(pCompose)
    for (i, t) in [tSoft, tHalo, tCore, tPlume, tSoft2, tEdge, tTop, tCol].enumerated() { e.setTexture(t, index: i) }
    e.setBuffer(buf, offset: 0, index: 0); e.dispatchThreadgroups(grid, threadsPerThreadgroup: tg); e.endEncoding()
    MPSImageGaussianBlur(device: dev, sigma: 22).encode(commandBuffer: cb, sourceTexture: tCol, destinationTexture: tBloom)
    e = cb.makeComputeCommandEncoder()!
    e.setComputePipelineState(pPost); e.setTexture(tCol, index: 0); e.setTexture(tOut, index: 1); e.setTexture(tBloom, index: 2); e.setTexture(tShot, index: 3); e.setBuffer(buf, offset: 0, index: 0)
    e.dispatchThreadgroups(grid, threadsPerThreadgroup: tg); e.endEncoding()
    cb.commit(); cb.waitUntilCompleted()
    var bytes = [UInt8](repeating: 0, count: W * H * 4)
    tOut.getBytes(&bytes, bytesPerRow: W * 4, from: MTLRegionMake2D(0, 0, W, H), mipmapLevel: 0)
    return Data(bytes)
}

func renderAuto(_ T: Double, frameIndex: Int) -> Data {
    guard runeAuto else { return render(T, frameIndex: frameIndex) }
    runeOff = true
    let plain = render(T, frameIndex: frameIndex)
    runeOff = false
    let rs = sample("runeSize", T)[0], rx = sample("runeX", T)[0], ry = sample("runeY", T)[0]
    var sum = 0.0, cnt = 0.0
    plain.withUnsafeBytes { (b: UnsafeRawBufferPointer) in
        let cx = Double(W) / 2 + rx, cy = Double(H) / 2 + ry, half = rs * 0.55
        var y = cy - half
        while y <= cy + half {
            var x = cx - half * 0.7
            while x <= cx + half * 0.7 {
                let i = (Int(y) * W + Int(x)) * 4
                sum += 0.2126 * Double(b[i]) / 255 + 0.7152 * Double(b[i + 1]) / 255 + 0.0722 * Double(b[i + 2]) / 255
                cnt += 1; x += 4
            }
            y += 4
        }
    }
    let lum = sum / max(cnt, 1)
    let target = min(max((lum - 0.5) / 0.18, 0), 1)
    inkMix = frameIndex == 0 ? target : inkMix + (target - inkMix) * 0.2
    let k = inkMix * inkMix * (3 - 2 * inkMix)
    let white = hexToOklab("f8f6fe"), dark = hexToOklab("100a1c")
    runeInk = zip(white, dark).map { $0 + ($1 - $0) * k }
    let r = render(T, frameIndex: frameIndex)
    runeInk = nil
    return r
}

let out = FileHandle.standardOutput
if args[2] == "video" {
    if runeAuto { for f in 0..<min(frameCount, 60) { _ = renderAuto(Double(frameCount - 60 + f) / 30 * timeScale, frameIndex: f) } }
    for f in 0..<frameCount { out.write(renderAuto(Double(f) / 30 * timeScale, frameIndex: f == 0 && runeAuto ? 1 : f)) }
} else {
    for (i, s) in args[2].split(separator: ",").enumerated() { out.write(render(Double(s)!, frameIndex: i)) }
}
