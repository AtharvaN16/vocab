#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

static float askHaloSide(float i) {
    return smoothstep(0.0, 1.0, pow(abs(i / 6.0 - 1.0), 0.8));
}

[[ stitchable ]] half4 askHalo(float2 position, half4 color, float2 card, float edge, float height, float radius,
                               float strength, float3 hi, float3 mid, float3 low, float amount,
                               float width, float spread, float2 source, float ring) {
    float e = max(edge, 1.0);
    float up = smoothstep(0.0, 1.0, position.y / e);
    float level = 0.5625 + 0.4375 * up;
    float3 tone = mix(mid, hi, up);
    float qx = abs(position.x - card.x) - (card.y - radius);
    float qy = position.y - (e - radius);
    float d = length(max(float2(qx, qy), 0.0)) + min(max(qx, qy), 0.0) - radius;
    float a = level;
    if (d > 0.0) {
        float t = d / max(height, 0.001);
        float tc = min(t, 1.0);
        tone = tc < 0.4 ? mix(hi, mid, tc / 0.4) : mix(mid, low, (tc - 0.4) / 0.6);
        a = t >= 1.0 ? 0.0 : level * exp(-3.2 * t * t) * (1.0 - smoothstep(0.0, 1.0, t));
    }
    a *= strength * 0.8 * (1.0 - smoothstep(ring - 300.0, ring, distance(position, source)));
    if (a <= 0.0) { return half4(0.0h); }
    float h = fract(sin(dot(floor(position), float2(12.9898, 78.233))) * 43758.5453);
    float g = clamp(position.x / max(width, 1.0), 0.0, 1.0) * 12.0;
    float i = min(floor(g), 11.0);
    float side = mix(askHaloSide(i), askHaloSide(i + 1.0), g - i);
    a = clamp(a + (h - 0.5) * amount, 0.0, 1.0) * (spread + (1.0 - spread) * side);
    return half4(half3(tone * a), half(a));
}
