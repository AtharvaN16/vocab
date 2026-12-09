#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

[[ stitchable ]] half4 askFog(float2 position, SwiftUI::Layer layer, float origin, float start, float end,
                             float limit, float sigma) {
    float y = position.y + origin;
    if (y > limit) { return layer.sample(position); }
    float s = sigma * smoothstep(start, end, y);
    if (s < 0.05) { return layer.sample(position); }
    float step = s * 0.9;
    float k = 1.0 / (2.0 * s * s);
    half4 sum = half4(0.0h);
    float total = 0.0;
    for (int i = -2; i <= 2; i++) {
        for (int j = -2; j <= 2; j++) {
            float2 d = float2(i, j) * step;
            float w = exp(-dot(d, d) * k);
            sum += layer.sample(position + d) * half(w);
            total += w;
        }
    }
    return sum / half(total);
}
