#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

static float paperHash(float2 p) {
    float3 q = fract(float3(p.xyx) * float3(0.1031, 0.1030, 0.0973));
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

[[ stitchable ]] half4 islandPaper(float2 position, half4 color, float2 size, float strength,
                                   float start, float end, float tile,
                                   texture2d<half> grain) {
    float y = position.y / max(size.y, 1.0);
    float t = clamp((y - start) / max(end - start, 0.0001), 0.0, 1.0);
    float ramp = t * t * (3.0 - 2.0 * t);
    constexpr sampler wrap(address::repeat, filter::linear);
    float g = float(grain.sample(wrap, position / tile).r);
    float encoded = g * strength * ramp;
    float noise = paperHash(position * 3.0) + paperHash(position * 3.0 + 19.19) - 1.0;
    half v = half(max(0.0, encoded + noise / 255.0));
    return half4(v, v, v, 1.0h);
}
