/// The GPU code, kept as text and compiled when the app starts.
///
/// A `.metal` file would need Xcode's build system and a resource bundle. Text
/// works the same from `swift build`, from tests, from the app and, later, from
/// the screensaver. It costs a few milliseconds at launch.
let shaderSource = """
#include <metal_stdlib>
using namespace metal;

struct Layer { float4 fraction; int4 cell; };

struct Uniforms {
    float2x2 stretch;
    float4 boundaries;
    float4 crispness;
    Layer layers[7];
    float2 extent;
    float2 tilt;
    float bands;
    float flow;
    float softness;
    float grain;
};

struct Varying { float4 position [[position]]; float2 uv; };

// One triangle that covers the whole screen.
vertex Varying fullscreen(uint id [[vertex_id]]) {
    float2 uv = float2((id << 1) & 2, id & 2);
    return { float4(uv * 2 - 1, 0, 1), float2(uv.x, 1 - uv.y) };
}

static uint scramble(uint x) {
    x ^= x >> 16; x *= 0x21f0aaadu;
    x ^= x >> 15; x *= 0x735a2d97u;
    return x ^ (x >> 15);
}

static float corner(int3 cell, float3 toPoint) {
    uint3 c = uint3(cell & 255);
    uint h = scramble(c.x | (c.y << 8) | (c.z << 16));
    float3 g = float3(h & 1023, (h >> 10) & 1023, (h >> 20) & 1023) / 511.5 - 1;
    return dot(g, toPoint);
}

// Smooth random hills, roughly -1 to 1. Repeats every 256 cells.
static float hills(float2 p, constant Layer &layer) {
    float3 q = float3(p, 0) + layer.fraction.xyz;
    float3 whole = floor(q), f = q - whole;
    int3 i = int3(whole) + layer.cell.xyz;
    float3 s = f * f * f * (f * (f * 6 - 15) + 10);
    float4 low, high;
    for (int k = 0; k < 4; k++) {
        int3 o = int3(k & 1, k >> 1, 0);
        low[k]  = corner(i + o, f - float3(o));
        o.z = 1;
        high[k] = corner(i + o, f - float3(o));
    }
    float4 z = mix(low, high, s.z);
    float2 y = mix(z.xy, z.zw, s.y);
    return mix(y.x, y.y, s.x) * 1.5;
}

// The colour field, drawn small. It is smooth, so it scales up cleanly.
fragment float4 field(Varying in [[stage_in]],
                      constant Uniforms &u [[buffer(0)]],
                      texture2d<float> palette [[texture(0)]]) {
    constexpr sampler smooth(filter::linear, address::clamp_to_edge);
    float2 p = (in.uv - 0.5) * u.extent;
    float2 s = u.stretch * p;

    // Bend space, then bend it again by the result. That folds shapes over
    // themselves the way ink does.
    float2 a = float2(hills(s * 0.9, u.layers[0]), hills(s * 0.9, u.layers[1]));
    float2 q = s + a * 0.60 * u.flow;
    float2 b = float2(hills(q * 1.15, u.layers[2]), hills(q * 1.15, u.layers[3]));
    float2 r = q + b * 0.46 * u.flow;

    float height = hills(r * 0.85, u.layers[4]) * 1.15 + dot(p + 0.45 * b, u.tilt) * 0.85;
    // Spread the heights evenly, so each colour covers its share.
    float x = 0.5 + 0.5 * tanh(height * 1.55);

    // Edges range from tight folds to smoke, and change along their length.
    float smoke = smoothstep(-0.45, 0.55, hills(q * 0.8 + 3.7, u.layers[5]));
    float width = mix(0.035, 0.20, smoke) * u.softness;

    float position = 0, rim = 0;
    for (int k = 0; k < int(u.bands); k++) {
        float d = (x - u.boundaries[k]) * u.crispness[k] / width;
        position += smoothstep(-1.0, 1.0, d);
        // Light on the near side of an edge, deep on the far side.
        rim -= d * exp(-0.5 * d * d);
    }
    float shade = rim * 0.75 + hills(r * 0.9 + 1.3, u.layers[6]) * 0.9;

    float2 at = float2(position / u.bands, 0.5 + 0.5 * clamp(shade, -1.0, 1.0));
    float2 size = float2(palette.get_width(), palette.get_height());
    return palette.sample(smooth, (at * (size - 1) + 0.5) / size);
}

// Lays the outgoing picture over the new one while a crossfade runs.
fragment float4 fade(Varying in [[stage_in]],
                     constant float &strength [[buffer(1)]],
                     texture2d<float> old [[texture(0)]]) {
    constexpr sampler smooth(filter::linear, address::clamp_to_edge);
    return float4(old.sample(smooth, in.uv).rgb, strength);
}

// Scales the field to full size and adds grain.
fragment float4 finish(Varying in [[stage_in]],
                       constant Uniforms &u [[buffer(0)]],
                       texture2d<float> small [[texture(0)]]) {
    constexpr sampler smooth(filter::linear, address::clamp_to_edge);
    // Bicubic scaling in four samples. Plain linear scaling shows a faint grid.
    float2 size = float2(small.get_width(), small.get_height());
    float2 t = in.uv * size - 0.5;
    float2 f = fract(t);
    t -= f;
    float2 f2 = f * f, f3 = f2 * f;
    float2 w0 = (1 - f) * (1 - f) * (1 - f) / 6;
    float2 w1 = (4 - 6 * f2 + 3 * f3) / 6;
    float2 w3 = f3 / 6;
    float2 w2 = 1 - w0 - w1 - w3;
    float2 g0 = w0 + w1, g1 = w2 + w3;
    float2 h0 = (t - 0.5 + w1 / g0) / size, h1 = (t + 1.5 + w3 / g1) / size;
    float3 color =
        g0.y * (g0.x * small.sample(smooth, h0).rgb + g1.x * small.sample(smooth, float2(h1.x, h0.y)).rgb) +
        g1.y * (g0.x * small.sample(smooth, float2(h0.x, h1.y)).rgb + g1.x * small.sample(smooth, h1).rgb);

    // Grain stays put: moving grain reads as video noise. The one-step dither
    // hides banding even with grain turned off.
    uint2 pixel = uint2(in.position.xy);
    uint h = scramble(pixel.x + scramble(pixel.y));
    float noise = float(h & 0xffff) / 65535 + float(h >> 16) / 65535 - 1;
    return float4(color + noise * (u.grain + 1.0 / 255), 1);
}
"""
