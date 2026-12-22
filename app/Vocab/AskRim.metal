#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

static float rimErf(float x) {
    float s = sign(x);
    x = abs(x);
    float t = 1.0 / (1.0 + 0.3275911 * x);
    float y = 1.0 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * exp(-x * x);
    return s * y;
}

static float rimStroke(float d, float y, float end, bool side, float width, float sigma) {
    float k = 1.0 / (sigma * 1.41421356);
    float hw = width * 0.5;
    float i = 0.5 * (rimErf((hw - d) * k) + rimErf((hw + d) * k));
    if (side) { i *= 0.5 * (1.0 + rimErf((end - y) * k)); }
    return i;
}

[[ stitchable ]] half4 askRim(float2 position, half4 color, float2 size,
                              float radius, float drop, float tone, float sigmaK,
                              half4 low, half4 mid, half4 hi) {
    float x = position.x, y = position.y;
    float w = size.x, r = radius, e = 1.5;
    float end = r + drop;
    float reach = 32.0 + 3.0 * sigmaK * 30.0;
    if (y > end + reach) { return half4(0.0); }
    float d = 1e6;
    bool side = false;
    if (y >= r) {
        d = min(abs(x - e), abs(x - (w - e)));
        side = true;
    }
    if (x >= r && x <= w - r) {
        float dt = abs(y - e);
        if (dt < d) { d = dt; side = false; }
    }
    float dy = y - r;
    if (dy <= 0.0) {
        if (x <= r) {
            float da = abs(length(float2(x - r, dy)) - (r - e));
            if (da < d) { d = da; side = false; }
        }
        if (x >= w - r) {
            float da = abs(length(float2(x - (w - r), dy)) - (r - e));
            if (da < d) { d = da; side = false; }
        }
    }
    if (d > reach) { return half4(0.0); }
    float3 c = float3(0.0);
    float a = 0.0;
    float al = 0.3 * tone * rimStroke(d, y, end, side, 64.0, max(0.5, sigmaK * 30.0));
    c = float3(low.rgb) * al + c * (1.0 - al); a = al + a * (1.0 - al);
    float am = 0.28 * tone * rimStroke(d, y, end, side, 34.0, max(0.5, sigmaK * 16.0));
    c = float3(mid.rgb) * am + c * (1.0 - am); a = am + a * (1.0 - am);
    float ah = 0.2 * tone * rimStroke(d, y, end, side, 14.0, max(0.5, sigmaK * 8.0));
    c = float3(hi.rgb) * ah + c * (1.0 - ah); a = ah + a * (1.0 - ah);
    return half4(half3(c), half(a));
}
