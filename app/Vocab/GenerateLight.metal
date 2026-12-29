#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

static float lightHash(float2 p) {
    float3 q = fract(float3(p.xyx) * float3(0.1031, 0.1030, 0.0973));
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

static float lightCard(float2 p, float2 half_, float radius) {
    float r = radius * 1.2357;
    float2 q = abs(p) - half_ + r;
    float2 o = max(q, 0.0);
    float corner = o.x > 0.0 && o.y > 0.0 ? pow(pow(o.x, 2.6) + pow(o.y, 2.6), 1.0 / 2.6) : max(o.x, o.y);
    return corner + min(max(q.x, q.y), 0.0) - r;
}

static float3 lightRing(float u, float3 a, float3 b, float3 c) {
    float f = fract(u) * 4.0;
    float i = floor(f);
    float k = f - i;
    float s = k * k * (3.0 - 2.0 * k);
    float3 from = i < 1.0 ? a : (i < 2.0 ? b : (i < 3.0 ? c : b));
    float3 to = i < 1.0 ? b : (i < 2.0 ? c : (i < 3.0 ? b : a));
    return mix(from, to, s);
}

[[ stitchable ]] half4 lightBehind(float2 position, half4 color, float2 size, float4 card, float radius,
                                   float base, float height, float below, float sway, float alpha, float wrap,
                                   half4 low, half4 mid, half4 high) {
    float w = max(size.x, 1.0);
    float xn = (position.x - w * 0.5) / (w * 0.5);
    float hgt = max(height * (1.0 - 0.2 * xn * xn), 1.0);
    float dy = base - position.y;
    float v = dy >= 0.0 ? dy / hgt : -dy / (hgt * below);
    if (wrap > 0.0) {
        float out = max(lightCard(position - card.xy - card.zw * 0.5, card.zw * 0.5, radius), 0.0) / hgt;
        v = mix(v, length(float2(dy >= 0.0 ? 0.0 : v, out)), wrap);
    }
    float a = exp(-1.6 * v * v) * 0.92 * alpha;
    if (a < 1.0 / 1024.0) { return half4(0.0h); }
    float3 deep = float3(low.rgb);
    float3 ring = lightRing((position.x - sway) / w * 0.75, deep, float3(mid.rgb), float3(high.rgb));
    float3 rgb = mix(deep, ring, mix(0.3, 1.0, smoothstep(0.2, 0.9, alpha)));
    float2 p = floor(position * 2.0);
    rgb = mix(rgb, float3(step(0.5, lightHash(p))), 0.07 * (0.16 + 0.84 * lightHash(p + 19.19)));
    return half4(half3(rgb * a), half(a));
}

static float lightAlong(float2 q, float2 straight, float radius) {
    float x = abs(q.x), y = q.y;
    float arc = radius * M_PI_2_F;
    float side = straight.x + arc;
    float top = side + 2.0 * straight.y;
    if (x > straight.x && y > straight.y) { return straight.x + radius * atan2(x - straight.x, y - straight.y); }
    if (x > straight.x && y < -straight.y) { return top + radius * atan2(-y - straight.y, x - straight.x); }
    if (x - straight.x > abs(y) - straight.y) { return side + straight.y - y; }
    return y > 0.0 ? x : top + arc + straight.x - x;
}

static float lightGlint(float d, float ahead, float behind) {
    float v = d / (d > 0.0 ? ahead : behind);
    return exp(-1.6 * v * v);
}

[[ stitchable ]] half4 lightOnEdge(float2 position, half4 color, float2 size, float radius,
                                   float start, float run, float ahead, float behind, float strength,
                                   half4 mid, half4 high) {
    float2 q = position - size * 0.5;
    float d = lightCard(q, size * 0.5, radius);
    if (d > 0.5 || d < -14.0) { return half4(0.0h); }
    float2 straight = size * 0.5 - radius;
    float whole = 2.0 * (straight.x + straight.y) + radius * M_PI_F;
    float at = mix(start, whole, run);
    float s = lightAlong(q, straight, radius);
    float g = 1.0 - (1.0 - lightGlint(s - at, ahead, behind)) * (1.0 - lightGlint(2.0 * whole - s - at, ahead, behind))
        * (1.0 - lightGlint(-s - at, ahead, behind));
    float in = min(d, 0.0);
    float a = exp(in / mix(1.2, 2.0, g)) * g * strength * smoothstep(0.5, -0.5, d);
    float3 rgb = mix(float3(mid.rgb), float3(high.rgb), 0.1 * g * exp(in / 1.6));
    return half4(half3(rgb * a), half(a));
}

static float lightOpen(float2 d, float reach, float soft, float rest) {
    return mix(1.0 - smoothstep(reach - soft, reach, length(d)), 1.0, rest);
}

[[ stitchable ]] half4 lightLens(float2 position, SwiftUI::Layer layer, float2 centre, float reach, float soft,
                                 float bend, float zoom, float text, float rest) {
    float2 d = position - centre;
    float open = lightOpen(d, reach, soft, rest) * text;
    if (open < 1.0 / 512.0) { return half4(0.0h); }
    float k = clamp(length(d) / max(reach, 1.0), 0.0, 1.0);
    float k2 = k * k;
    float2 at = centre + d / zoom * (1.0 + bend * (0.30 * k2 * k2 * k + 0.02));
    float blur = (exp2(bend * 3.4 * smoothstep(0.62, 1.0, k)) - 1.0) / 6.0;
    if (blur < 0.12) { return layer.sample(at) * half(open); }
    half4 sum = layer.sample(at);
    float all = 1.0;
    for (int i = 0; i < 12; i++) {
        float t = (float(i) + 0.5) / 12.0;
        float a = float(i) * 2.399963;
        float weight = exp(-1.4 * t);
        sum += layer.sample(at + float2(cos(a), sin(a)) * sqrt(t) * blur * 1.7) * half(weight);
        all += weight;
    }
    return sum * half(open / all);
}

[[ stitchable ]] half4 lightWipe(float2 position, half4 color, float2 centre, float reach, float soft,
                                 float text, float rest, float label) {
    return color * half(label * (1.0 - lightOpen(position - centre, reach, soft, rest) * text));
}
