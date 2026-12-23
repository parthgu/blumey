/// The icon, as a small scene: a bead of glass set into a grey plate, lit by one
/// wide softbox overhead. Each pixel follows light paths through the real shape,
/// so the bend at the rim and the colour on the plate are worked out, not painted.
///
/// The plate is the z = 0 plane and the icon covers -1...1 on x and y.
let studioSource = """
    #include <metal_stdlib>
    using namespace metal;

    /// Matches `Shot` in main.swift, field for field.
    struct Shot { int size, paths, pass, dark, beadOnly; };

    constant float radius = 0.70;     // of the bead
    constant float height = 0.50;     // of its dome above the plate
    constant float floorDepth = 0.20; // where the gradient lies, under the glass

    enum Material { plate, gradient, glass, nothing };

    struct Random {
        uint state;
        float next() {
            state = state * 747796405u + 2891336453u;
            uint word = ((state >> ((state >> 28) + 4)) ^ state) * 277803737u;
            return float(((word >> 22) ^ word) >> 8) / 16777216.0;
        }
        float bell() { return sqrt(-2 * log(max(1e-6, next()))) * cos(2 * M_PI_F * next()); }
        float3 direction() {
            float z = 2 * next() - 1, a = 2 * M_PI_F * next();
            return float3(sqrt(1 - z * z) * float2(cos(a), sin(a)), z);
        }
    };

    static uint mix32(uint x) {
        x ^= x >> 16; x *= 0x7feb352du; x ^= x >> 15; x *= 0x846ca68bu;
        return x ^ (x >> 16);
    }

    static float smoothMax(float a, float b, float k) {
        float h = max(k - abs(a - b), 0.0) / k;
        return max(a, b) + h * h * k * 0.25;
    }

    // Distances to each surface: negative inside.

    static float glassAt(float3 p) {
        float curve = (radius * radius + height * height) / (2 * height);
        float dome = length(p - float3(0, 0, height - curve)) - curve;
        return smoothMax(smoothMax(dome, length(p.xy) - radius, 0.05), -(p.z + 0.6), 0.02);
    }

    /// The plate, with a hole a little wider than the bead and a soft lip.
    static float plateAt(float3 p) {
        float2 q = abs(float2(length(p.xy) - (radius + 0.012 + 10), p.z + 10)) - 10 + 0.03;
        return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.03;
    }

    static float gradientAt(float3 p) { return p.z + floorDepth; }

    template <typename F> static float3 slope(F f, float3 p) {
        float2 e = float2(4e-4, 0);
        return normalize(float3(
            f(p + e.xyy) - f(p - e.xyy), f(p + e.yxy) - f(p - e.yxy), f(p + e.yyx) - f(p - e.yyx)));
    }

    static float within(float x, float low, float high, float soft) {
        return smoothstep(low - soft, low + soft, x) * (1 - smoothstep(high - soft, high + soft, x));
    }

    /// Light arriving from a direction. The glass sees a crisper, brighter softbox
    /// than the plate does: the gloss of an early Mac OS X button.
    static float lightFrom(float3 d, bool mirrored) {
        float elevation = d.z < 0 ? (d.y > 0 ? 100 : -100) : atan2(d.y, max(d.z, 1e-3)) * 180 / M_PI_F;
        float side = d.x / max(1e-3, length(d.yz));
        float room = mix(0.22, 0.62, smoothstep(-1.0, 1.0, d.y));
        if (mirrored) {
            return room + 11 * within(elevation, 62, 99, 1) * (1 - smoothstep(1.0, 3.6, abs(side)))
                * mix(0.45, 1.0, smoothstep(62.0, 97.0, elevation));
        }
        return room + 3.1 * within(elevation, 24, 74, 6) * within(side, -1.1, 1.1, 0.2)
            + 0.7 * within(elevation, -80, -68, 2) * within(side, -0.9, 0.9, 0.1);
    }

    kernel void draw(
        texture2d<float> picture [[texture(0)]], device float4 *sums [[buffer(0)]],
        constant Shot &shot [[buffer(1)]], uint2 pixel [[thread_position_in_grid]])
    {
        constexpr sampler smooth(filter::linear, address::mirrored_repeat);
        Random random { mix32(pixel.x + mix32(pixel.y + mix32(uint(shot.pass)))) };
        float4 sum = 0;
        for (int path = 0; path < shot.paths; path++) {
            float2 at = (float2(pixel) + float2(random.next(), random.next())) / shot.size * 2 - 1;
            float3 from = float3(at.x, -at.y, 4), along = float3(0, 0, -1);
            float3 carried = 1, seen = 0;
            bool inGlass = false, hasScattered = false, hasBounced = false, startsOnGlass = false;

            for (int turn = 0; turn < 10; turn++) {
                float travelled = 0;
                float3 p = from;
                Material hit = nothing;
                for (int step = 0; step < 220 && travelled < 14; step++) {
                    p = from + along * travelled;
                    float toPlate = plateAt(p), toGradient = gradientAt(p), toGlass = abs(glassAt(p));
                    float nearest = min(toGlass, min(toPlate, toGradient));
                    if (nearest < 2e-4) {
                        hit = nearest == toGlass ? glass : nearest == toPlate ? plate : gradient;
                        break;
                    }
                    travelled += nearest * 0.95;
                }
                if (turn == 0) startsOnGlass = hit == glass;

                if (hit == nothing) {
                    // Light that has bounced around inside the glass is dimmed. At
                    // full strength it draws a second reflection, which looks like a smile.
                    seen += carried * lightFrom(along, !hasScattered && !hasBounced) * (hasBounced ? 0.25 : 1);
                    break;
                }
                if (hit == gradient) {
                    // Lit from inside: a little darker at the top and the rim.
                    float3 colour = picture.sample(smooth, 0.5 + p.xy * 1.2 * float2(0.5, -0.5), level(0)).rgb;
                    float light = mix(0.84, 1.16, smoothstep(0.8, -0.8, p.y / radius))
                        * mix(1.0, 0.55, smoothstep(0.84, 1.0, length(p.xy) / radius));
                    seen += carried * colour * light * (hasScattered ? 1.5 : 1.06);
                    break;
                }
                if (hit == glass) {
                    float3 n = slope(glassAt, p);
                    if (dot(along, n) > 0) n = -n;
                    float3 bent = refract(along, n, inGlass ? 1.5 : 1 / 1.5);
                    float reflected = 1;
                    if (dot(bent, bent) > 0) {
                        float facing = inGlass ? abs(dot(bent, n)) : -dot(along, n);
                        reflected = 0.04 + 0.96 * pow(1 - facing, 5.0);
                    }
                    if (random.next() < reflected) {
                        hasBounced = hasBounced || inGlass;
                        along = reflect(along, n);
                        from = p + n * 1.2e-3;
                    } else {
                        inGlass = !inGlass;
                        along = bent;
                        from = p - n * 1.2e-3;
                    }
                    continue;
                }
                float3 n = slope(plateAt, p);
                if (dot(along, n) > 0) n = -n;
                if (random.next() < (shot.dark ? 0.012 : 0.03) + 0.6 * pow(1 - max(0.0, -dot(along, n)), 5.0)) {
                    float3 rough = float3(random.bell(), random.bell(), random.bell());
                    along = reflect(along, normalize(n + 0.22 * rough));
                    if (dot(along, n) <= 0) break;
                } else {
                    float up = smoothstep(-1.0, 1.0, p.y);
                    carried *= shot.dark ? mix(0.008, 0.026, up) : mix(0.50, 0.66, up);
                    along = normalize(n + 0.999 * random.direction());
                }
                hasScattered = true;
                from = p + n * 1.2e-3;
            }
            if (!shot.beadOnly || startsOnGlass) sum += float4(min(seen, 6.0), 1);
        }
        sums[pixel.y * uint(shot.size) + pixel.x] += sum;
    }
    """
