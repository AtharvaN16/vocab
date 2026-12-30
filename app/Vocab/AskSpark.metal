#include <metal_stdlib>
using namespace metal;

static float2 sparkMul(float2 a, float2 b) {
    return float2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x);
}

static float sparkOutline(float2 p) {
    const float c = 24.9, r = 25.2;
    float2 q = abs(p);
    float a = length(q - float2(c, c)) - r;
    float b = length(q - float2(c, -c)) - r;
    float d = length(q - float2(-c, c)) - r;
    return min(min(a, min(b, d)), (21.6 - q.x - q.y) * 0.707);
}

static float4 sparkField(float3 p) {
    const float s = 25.0, t = 23.0;
    float2 z = p.xy / s;
    float2 z2 = sparkMul(z, z), z3 = sparkMul(z2, z), w = sparkMul(z2, z2);
    float2 f = sparkMul(w, float2(0.265276, 0.0) + sparkMul(w, float2(-0.128538, 0.0)
             + sparkMul(w, float2(0.0788226, 0.0) - 0.0748119 * w)));
    float2 g = sparkMul(z3, float2(1.061104, 0.0) + sparkMul(w, float2(-1.028304, 0.0)
             + sparkMul(w, float2(0.9458712, 0.0) - 1.1969904 * w)));
    float height = 0.0708268 + f.x - dot(z, z) * 0.25, u = p.z / t;
    float3 slope = float3(-2.0 * (g.x - 0.5 * z.x) / s, 2.0 * (g.y + 0.5 * z.y) / s, 2.0 * u / t);
    return float4(slope, u * u - 2.0 * height);
}

static float sparkDistance(float3 p) {
    float s = sparkOutline(p.xy / 1.19) * 1.19;
    if (s < -1.4) { return max(-s - 0.6, abs(p.z) - 14.0); }
    float4 field = sparkField(p);
    return field.w / (length(field.xyz) + 0.0015);
}

static float sparkLamp(float height, float around, float reach, float width, float e) {
    float2 d = float2(max(abs(around) - reach, 0.0) * cos(height), height + 0.42);
    return 1.0 - smoothstep(-e, e, length(d) - width);
}

static float sparkSoft(float x) {
    x = clamp(x, 0.0, 1.0);
    return x * x * (3.0 - 2.0 * x);
}

static float4 sparkAt(float2 p, float3x3 spin, float e, float grey, float3 hi, float3 mid, float3 low, float3 deep) {
    const float eye = 130.0;
    if (dot(p, p) > 500.0) { return float4(0.0); }
    float3 d = normalize(float3(p, -eye));
    float3 from = float3(0.0, 0.0, eye) * spin, along = d * spin;
    float t = eye - 23.0;
    bool hit = false;
    for (int i = 0; i < 72; i++) {
        float g = sparkDistance(from + along * t);
        if (g < 0.012) { hit = true; break; }
        t += g * 0.72;
        if (t > eye + 23.0) { break; }
    }
    if (!hit) { return float4(0.0); }
    float3 s = from + along * t;
    float3 n = spin * normalize(sparkField(s).xyz);
    float3 r = reflect(d, n);
    float height = asin(clamp(r.z, -1.0, 1.0));
    float2 q = float2(r.x + r.y, r.y - r.x) * 0.7071;
    float light = max(sparkLamp(height, atan2(q.y, q.x + 1e-6), 0.80, 0.17, e),
                      0.92 * sparkLamp(height, atan2(-q.y, -q.x + 1e-6), 0.74, 0.12, e));
    float slant = clamp((s.x - s.y) / 58.0 + 0.5, 0.0, 1.0);
    float3 tip = slant < 0.5 ? mix(hi * 1.04, mid, slant * 2.0) : mix(mid, low * 1.05, slant * 2.0 - 1.0);
    float3 c = mix(mix(low, deep, 0.6) * 1.12, tip, sparkSoft((length(s.xy + float2(-2.0, 2.0)) - 3.0) / 13.0));
    c *= 0.97 + 0.12 * n.y;
    c = mix(c, hi, pow(1.0 - clamp(-dot(n, d), 0.0, 1.0), 3.0) * 0.3) + light;
    c = mix(c, float3(dot(c, float3(0.3, 0.5, 0.2))), grey);
    return float4(clamp(c, 0.0, 1.0), 1.0);
}

[[ stitchable ]] half4 askSpark(float2 position, half4 color, float2 centre, float size, float turn, float grey,
                                float pixel, float3 hi, float3 mid, float3 low, float3 deep) {
    float unit = 48.0 / max(size, 1.0);
    float2 p = (position - centre) * float2(unit, -unit);
    if (max(abs(p.x), abs(p.y)) > 23.0) { return half4(0.0h); }
    float3 a = normalize(float3(0.13, 1.0, 0.0));
    float c = cos(turn), s = sin(turn), k = 1.0 - c;
    float3x3 spin = float3x3(float3(c + a.x * a.x * k, a.y * a.x * k, -a.y * s),
                             float3(a.x * a.y * k, c + a.y * a.y * k, a.x * s),
                             float3(a.y * s, -a.x * s, c));
    float step = pixel * unit;
    float4 sum = float4(0.0);
    for (int i = 0; i < 4; i++) {
        float2 j = i == 0 ? float2(-0.125, -0.375) : i == 1 ? float2(0.375, -0.125)
                 : i == 2 ? float2(-0.375, 0.125) : float2(0.125, 0.375);
        sum += sparkAt(p + j * step, spin, 0.02 + 0.08 * step, grey, hi, mid, low, deep);
    }
    return half4(sum * 0.25);
}
