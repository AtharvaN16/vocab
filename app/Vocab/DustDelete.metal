#include <metal_stdlib>
using namespace metal;

struct DustUniforms {
    float2 viewSize;
    float2 cardOrigin;
    float2 cardSize;
    float2 center;
    float scale;
    float cell;
    float t;
    float dmax;
    uint cols;
    uint rows;
};

static float dustRand(uint2 c, uint k) {
    uint h = c.x * 374761393u + c.y * 668265263u + k * 2246822519u;
    h = (h ^ (h >> 13u)) * 1274126177u;
    h ^= h >> 16u;
    return float(h) * (1.0 / 4294967296.0);
}

static float dustStart(uint2 c, constant DustUniforms& u) {
    float2 p = (float2(c) + 0.5) * u.cell;
    return length(p - u.center) / 1400.0 + 0.03 * dustRand(c, 1u);
}

static float4 dustClip(float2 p, constant DustUniforms& u) {
    return float4(p.x / u.viewSize.x * 2.0 - 1.0, 1.0 - p.y / u.viewSize.y * 2.0, 0.0, 1.0);
}

struct DustQuadOut {
    float4 position [[position]];
    float2 uv;
};

vertex DustQuadOut dustCardVertex(uint vid [[vertex_id]], constant DustUniforms& u [[buffer(0)]]) {
    float2 corner = float2(float(vid & 1u), float(vid >> 1u));
    DustQuadOut o;
    o.position = dustClip(u.cardOrigin + corner * u.cardSize, u);
    o.uv = corner;
    return o;
}

fragment half4 dustCardFragment(DustQuadOut in [[stage_in]], constant DustUniforms& u [[buffer(0)]],
                                texture2d<half> card [[texture(0)]]) {
    uint2 c = uint2(in.uv * u.cardSize / u.cell);
    if (u.t >= dustStart(c, u)) { discard_fragment(); }
    constexpr sampler s(filter::linear, address::clamp_to_edge);
    return card.sample(s, in.uv);
}

struct DustGrainOut {
    float4 position [[position]];
    float size [[point_size]];
    half4 color;
};

vertex DustGrainOut dustGrainVertex(uint vid [[vertex_id]], constant DustUniforms& u [[buffer(0)]],
                                    texture2d<half> card [[texture(0)]]) {
    DustGrainOut o;
    o.position = float4(-2.0, -2.0, 0.0, 1.0);
    o.size = 1.0;
    o.color = half4(0.0h);
    uint2 c = uint2(vid % u.cols, vid / u.cols);
    float life = 0.5 + 0.3 * dustRand(c, 2u);
    float tau = u.t - dustStart(c, u);
    if (tau < 0.0 || tau >= life) { return o; }

    float2 p0 = (float2(c) + 0.5) * u.cell;
    float2 last = float2(card.get_width() - 1, card.get_height() - 1);
    half4 color = card.read(uint2(min(p0 * u.scale, last)));
    if (color.a < 0.03h) { return o; }

    float k = tau / life;
    float2 away = p0 - u.center;
    float d = max(length(away), 0.001);
    away /= d;
    float turn = (dustRand(c, 4u) - 0.5) * 0.6;
    float2 dir = float2(away.x * cos(turn) - away.y * sin(turn), away.x * sin(turn) + away.y * cos(turn));
    float speed = (350.0 + 490.0 * dustRand(c, 3u)) * (1.3 - 0.6 * d / u.dmax);
    float travel = speed / 5.0 * (1.0 - exp(-5.0 * tau));
    float2 p = u.cardOrigin + p0 + dir * travel + float2(0.0, 200.0 * tau * tau);

    o.position = dustClip(p, u);
    o.size = max(1.0, u.cell * u.scale * (1.0 - 0.3 * k));
    o.color = color * half(1.0 - k * k);
    return o;
}

fragment half4 dustGrainFragment(DustGrainOut in [[stage_in]]) {
    return in.color;
}
