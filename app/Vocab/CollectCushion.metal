#include <metal_stdlib>
using namespace metal;

static float cushionSoft(float x) {
    x = clamp(x, 0.0, 1.0);
    return x * x * (3.0 - 2.0 * x);
}

static float cushionLeast(float a, float b, float k) {
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

static float cushionOutline(float2 p) {
    float r = p.y < 0.0 ? 1.6 : 5.0;
    float2 d = abs(p) - float2(13.0, 19.0) + r;
    float plate = r - length(max(d, 0.0)) - min(max(d.x, d.y), 0.0);
    float notch = (p.y + 10.0 + (sqrt(p.x * p.x + 1.2) - 1.1) * 0.6923) * 0.822;
    return cushionLeast(plate, notch, 0.9);
}

static float cushionPlus(float2 p) {
    float2 a = abs(p - float2(0.0, 4.0));
    float across = 2.25 - length(float2(max(a.x - 5.75, 0.0), a.y));
    float down = 2.25 - length(float2(a.x, max(a.y - 5.75, 0.0)));
    return -cushionLeast(-across, -down, 0.7);
}

struct CushionForm {
    float inside;
    float edge;
    float thick;
};

static CushionForm cushionForm(float2 p, float fat, float hole) {
    float grown = cushionSoft((fat - 0.16) * 3.0), width = mix(0.7, 4.6, cushionSoft((fat - 0.16) * 1.3));
    float2 e = p / float2(15.5, 23.0), c = p - float2(0.0, 4.0);
    float hill = max(0.04, (1.0 - e.x * e.x) * (1.0 - e.y * e.y));
    CushionForm form;
    form.inside = cushionLeast(cushionOutline(p), (9.0 * (1.0 - hole) - cushionPlus(p)) * 4.4, 1.0);
    form.edge = max(width - form.inside, 0.0) / width;
    form.thick = 5.4 * fat * mix(1.0, 0.34 + 0.66 * hill - 0.2 * exp(-dot(c, c) / 60.0), grown);
    return form;
}

static float cushionLevel(float2 p, float z, float fat, float hole) {
    CushionForm form = cushionForm(p, fat, hole);
    return form.edge * form.edge + z * z / (form.thick * form.thick);
}

static float4 cushionAt(float2 p, float fat, float hole, float grey, float3 top, float3 bottom, float3 rest) {
    const float eye = 130.0, e = 0.05;
    float2 q = p;
    float z = 0.0;
    CushionForm form = cushionForm(q, fat, hole);
    for (int i = 0; i < 3; i++) {
        z = form.thick * sqrt(max(0.0, 1.0 - form.edge * form.edge));
        q = p * (1.0 - z / eye);
        form = cushionForm(q, fat, hole);
    }
    if (form.inside <= 0.0) { return float4(0.0); }
    z = form.thick * sqrt(max(0.0, 1.0 - form.edge * form.edge));
    float3 n = normalize(float3(
        cushionLevel(q + float2(e, 0.0), z, fat, hole) - cushionLevel(q - float2(e, 0.0), z, fat, hole),
        cushionLevel(q + float2(0.0, e), z, fat, hole) - cushionLevel(q - float2(0.0, e), z, fat, hole),
        4.0 * e * z / (form.thick * form.thick) + 1e-5));
    float light = dot(n - float3(0.0, 0.0, 1.0), normalize(float3(-0.3, 0.85, 0.4)));
    light = light < 0.0 ? 0.5 * (exp(light / 0.5) - 1.0) : light * 0.72;
    float solid = 1.0 - grey + grey * grey;
    float3 paper = mix(mix(top, bottom, clamp((24.0 - q.y) / 48.0, 0.0, 1.0)), rest, grey * grey / solid);
    float3 c = clamp(paper * (1.0 + 0.62 * light * cushionSoft((fat - 0.16) * 3.0)), 0.0, 1.0);
    return float4(c, 1.0) * solid;
}

[[ stitchable ]] half4 collectCushion(float2 position, half4 color, float2 centre, float size, float fill, float hole,
                                      float grey, float pixel, half4 top, half4 bottom, half4 rest) {
    float unit = 48.0 / max(size, 1.0), step = pixel * unit, fat = 0.16 + 1.05 * max(fill, 0.0);
    float2 p = (position - centre) * float2(unit, -unit);
    if (abs(p.x) > 14.0 || abs(p.y) > 20.0) { return half4(0.0h); }
    float4 sum = float4(0.0);
    for (int i = 0; i < 4; i++) {
        float2 j = i == 0 ? float2(-0.125, -0.375) : i == 1 ? float2(0.375, -0.125)
                 : i == 2 ? float2(-0.375, 0.125) : float2(0.125, 0.375);
        sum += cushionAt(p + j * step, fat, clamp(hole, 0.0, 1.0), grey, float3(top.rgb), float3(bottom.rgb), float3(rest.rgb));
    }
    return half4(sum * 0.25);
}
