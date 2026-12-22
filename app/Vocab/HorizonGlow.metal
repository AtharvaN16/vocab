#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

static float horizonHash(float2 p) {
    float3 q = fract(float3(p.xyx) * float3(0.1031, 0.1030, 0.0973));
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

static float3 horizonRing(float u, float3 a, float3 b, float3 c) {
    u = fract(u);
    float f = u * 4.0;
    float i = floor(f);
    float k = f - i;
    float s = k * k * (3.0 - 2.0 * k);
    float3 from = i < 1.0 ? a : (i < 2.0 ? b : (i < 3.0 ? c : b));
    float3 to = i < 1.0 ? b : (i < 2.0 ? c : (i < 3.0 ? b : a));
    return mix(from, to, s);
}

[[ stitchable ]] half4 horizonGlow(float2 position, half4 color, float2 size,
                                   float base, float height, float below,
                                   float flow, float sway, float alpha,
                                   float edge, float core, float scale,
                                   half4 deep, half4 rose, half4 peach, half4 coreColor) {
    float w = max(size.x, 1.0);
    float xn = (position.x - w * 0.5) / (w * 0.5);
    float hgt = max(height * (1.0 - 0.2 * xn * xn), 1.0);
    float dy = base - position.y;
    float v = dy >= 0.0 ? dy / hgt : -dy / (hgt * below);
    float intensity = exp(-1.6 * v * v);
    float a = clamp(intensity * 0.92 * alpha, 0.0, 1.0);
    if (a < 1.0 / 1024.0) { return half4(0.0h); }
    float e = 0.0;
    if (edge > 0.0) {
        float span = 17.0 * scale * edge;
        float ve = dy >= 0.0 ? dy / span : -dy / (span * below);
        e = exp(-ve * ve);
    }
    float3 ring = horizonRing((position.x - sway) / w * 0.75 + flow,
                              float3(deep.rgb), float3(rose.rgb), float3(peach.rgb));
    float3 rgb = mix(ring, float3(coreColor.rgb), clamp(e * 0.45 + core * 0.55, 0.0, 1.0));
    float2 p = floor(position * 2.0);
    float h1 = horizonHash(p);
    float h2 = horizonHash(p + 19.19);
    rgb = mix(rgb, float3(step(0.5, h1)), 0.07 * (0.16 + 0.84 * h2));
    return half4(half3(rgb * a), half(a));
}
