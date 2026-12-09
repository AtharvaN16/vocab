#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

[[ stitchable ]] half4 askDither(float2 position, half4 color, float amount) {
    if (color.a <= 0.0h) { return color; }
    float h = fract(sin(dot(floor(position), float2(12.9898, 78.233))) * 43758.5453);
    half a = clamp(color.a + half((h - 0.5) * amount), 0.0h, 1.0h);
    return half4(color.rgb / color.a * a, a);
}
