#include <metal_stdlib>
using namespace metal;

// Keep these three in step with Uniforms.swift.
struct Optics {
    float4 rotation;     // 2x2, picture space to source space
    float4 crop;         // origin.xy, size.xy in source uv
    float4 rotation2;
    float4 crop2;
    float4 frame;        // width, height, aspect, corner shade in stops
    float4 lens;         // softness, edgeSoftness, fringing, distortion
    float4 falloff;      // vignette, shape, flash falloff, exposure (all stops but shape)
    float4 gain;         // white balance gains, headroom
    float4 gel;          // colour, strength
    float4 attachment;   // kind, second exposure weight, weave.xy
    float4 levels;       // first exposure weight, 1 if scene linear, source pixels per output pixel (x2)
};

struct Emulsion {
    float4 frame;        // width, height, aspect, seed
    float4 contrast;     // rgb, toe
    float4 grey;         // rgb, shoulder
    float4 black;        // rgb, saturation
    float4 white;        // rgb, fade
    float4 balance;      // rgb stops, 1 if mono
    float4 separation0;
    float4 separation1;
    float4 separation2;
    float4 couplers0;
    float4 couplers1;
    float4 couplers2;
    float4 mono;
    float4 shadowTint;   // rgb, contrast adjust
    float4 highlightTint;// rgb, highlights adjust
    float4 grain;        // amount, cell in px, chroma, shadows
    float4 halation;     // tint, amount
    float4 glow;         // bloom, star, shadows adjust, sharpness
    float4 leak;         // strength, hue, kind, seed
    float4 debris;       // dust, hairs, scratches, frame index
    float4 stamp;        // colour, mode (0 none, 1 light on film, 2 overlay)
    float4 hues[6];      // hue in turns, saturation, lightness, 0
};

struct Signal {
    float4 frame;        // width, height, style, time
    float4 a;            // lines, sharpen, chroma noise, smear
    float4 b;            // bleed, wear, scan, seed
};

struct Layout {
    float4 canvas;       // width, height, count, style
    float4 cells[4];     // pixel rects: x, y, w, h
    float4 color;        // rgb, corner in px
    float4 detail;       // wobble px, seed, perforation, long edge direction (1 = portrait)
};

constexpr sampler bilinear(coord::normalized, address::clamp_to_edge, filter::linear, mip_filter::linear);

// MARK: Noise

static inline uint mixbits(uint x) {
    x ^= x >> 16; x *= 0x7feb352du;
    x ^= x >> 15; x *= 0x846ca68bu;
    return x ^ (x >> 16);
}
static inline uint hash3(int3 p) {
    return mixbits(uint(p.x) * 0x9E3779B1u ^ mixbits(uint(p.y) * 0x85EBCA77u ^ mixbits(uint(p.z) * 0xC2B2AE3Du + 0x27D4EB2Fu)));
}
static inline float rnd(int3 p) { return float(hash3(p) >> 8) * (1.0 / 16777216.0); }
static inline float3 rnd3(int3 p) {
    uint h = hash3(p);
    uint a = mixbits(h + 1u), b = mixbits(h + 2u);
    return float3(h >> 8, a >> 8, b >> 8) * (1.0 / 16777216.0);
}
// Roughly normal, zero mean, unit variance.
static inline float3 gauss3(int3 p) {
    float3 s = rnd3(p) + rnd3(p + int3(0, 0, 7919)) + rnd3(p + int3(0, 0, 15838));
    return (s - 1.5) * 2.0;
}
static float noise(float2 p, int z) {
    int2 i = int2(floor(p));
    float2 f = p - floor(p);
    f = f * f * (3 - 2 * f);
    return mix(mix(rnd(int3(i, z)), rnd(int3(i + int2(1, 0), z)), f.x),
               mix(rnd(int3(i + int2(0, 1), z)), rnd(int3(i + 1, z)), f.x), f.y);
}
static float fbm(float2 p, int z) {
    float s = 0, a = 0.5;
    for (int i = 0; i < 4; i++) {
        s += a * noise(p, z + i);
        p = float2x2(1.6, 1.2, -1.2, 1.6) * p;
        a *= 0.5;
    }
    return s / 0.9375;
}
// Smoothly interpolated Gaussian field, renormalised so that variance stays
// even between lattice points. This is what makes grain read as clumps.
static float3 grainField(float2 p, int z) {
    int2 i = int2(floor(p));
    float2 f = p - floor(p);
    float2 g = f * f * (3 - 2 * f);
    float4 w = float4((1 - g.x) * (1 - g.y), g.x * (1 - g.y), (1 - g.x) * g.y, g.x * g.y);
    float3 s = gauss3(int3(i, z)) * w.x + gauss3(int3(i + int2(1, 0), z)) * w.y
             + gauss3(int3(i + int2(0, 1), z)) * w.z + gauss3(int3(i + 1, z)) * w.w;
    return s / sqrt(dot(w, w));
}

// MARK: Colour

static inline float luma(float3 c) { return dot(c, float3(0.2126, 0.7152, 0.0722)); }
static float3 toHSV(float3 c) {
    float mx = max3(c.r, c.g, c.b), mn = min3(c.r, c.g, c.b), d = mx - mn;
    float h = 0;
    if (d > 1e-5) {
        if (mx == c.r) h = (c.g - c.b) / d;
        else if (mx == c.g) h = 2 + (c.b - c.r) / d;
        else h = 4 + (c.r - c.g) / d;
        h = fract(h / 6 + 1);
    }
    return float3(h, mx > 1e-5 ? d / mx : 0, mx);
}

// MARK: Pass 1, light through the lens

// Disc blur over the mip chain. Radius is in source pixels.
static float3 sampleDisc(texture2d<float> t, float2 uv, float radius) {
    float2 px = 1.0 / float2(t.get_width(), t.get_height());
    if (radius < 0.35) return t.sample(bilinear, uv, level(0)).rgb;
    float lod = max(0.0, log2(radius) - 1.0);
    float3 s = t.sample(bilinear, uv, level(lod)).rgb;
    float w = 1;
    for (int i = 1; i < 13; i++) {
        float r = sqrt(float(i) / 12.0);
        float a = float(i) * 2.39996;
        float k = exp(-1.2 * r * r);
        s += k * t.sample(bilinear, uv + float2(cos(a), sin(a)) * r * radius * px, level(lod)).rgb;
        w += k;
    }
    return s / w;
}

static inline float2 toSource(float2 q, float aspect, float4 rot, float4 crop) {
    // q is centred: it runs -aspect...aspect across and -1...1 down.
    float2 n = q / float2(aspect, 1);                 // -1...1
    n = float2(rot.x * n.x + rot.y * n.y, rot.z * n.x + rot.w * n.y);
    return crop.xy + (n * 0.5 + 0.5) * crop.zw;
}

static float3 readLens(texture2d<float> t, float2 q, constant Optics &u, float4 rot, float4 crop, float sourceScale, float edge) {
    float aspect = u.frame.z;
    float shortEdge = min(u.frame.x, u.frame.y);
    float radius = (u.lens.x + u.lens.y * edge * edge) * 0.001 * shortEdge * sourceScale;
    float shift = u.lens.z * 0.002 * edge * (shortEdge / u.frame.y);
    if (shift < 1e-5) return sampleDisc(t, toSource(q, aspect, rot, crop), radius);
    float3 c;
    c.r = sampleDisc(t, toSource(q * (1 + shift), aspect, rot, crop), radius).r;
    c.g = sampleDisc(t, toSource(q, aspect, rot, crop), radius).g;
    c.b = sampleDisc(t, toSource(q * (1 - shift), aspect, rot, crop), radius).b;
    return c;
}

kernel void optics(texture2d<float> first [[texture(0)]],
                   texture2d<float> second [[texture(1)]],
                   texture2d<float, access::write> out [[texture(2)]],
                   constant Optics &u [[buffer(0)]],
                   uint2 gid [[thread_position_in_grid]]) {
    float aspect = u.frame.z;
    float2 p = (float2(gid) + 0.5) / u.frame.xy;
    float2 q = (p * 2 - 1) * float2(aspect, 1) + u.attachment.zw * 2 * min(aspect, 1.0);
    float corner = length(float2(aspect, 1));
    float edge = length(q) / corner;
    int kind = int(u.attachment.x);

    float mask = 1;
    float3 rim = 0;
    float2 s = q;
    s *= (1 + u.lens.w * edge * edge) / (1 + max(u.lens.w, 0.0));

    if (kind == 1) {
        // Fills the frame: strong barrel that still reaches the corners.
        float k = 1.15;
        s = q / max(length(q), 1e-5) * tan(edge * k) / tan(k) * corner * 0.98;
    } else if (kind == 2) {
        // Whole image circle, sized to the short edge and a little over it.
        float R = min(aspect, 1.0) * 1.1;
        float r = length(q) / R;
        float k = 1.25;
        float reach = min(aspect, 1.0) * 0.98;
        s = q / max(length(q), 1e-5) * tan(min(r, 1.0) * k) / tan(k) * reach;
        edge = min(r, 1.0);
        mask = 1 - smoothstep(0.965, 1.0, r);
        // Internal reflection: a thin cool band just inside the edge, warm outside it.
        float band = exp(-pow((r - 0.975) / 0.016, 2.0));
        float halo = exp(-max(r - 1.0, 0.0) * 26) * step(1.0, r);
        rim = band * float3(0.20, 0.26, 0.42) + halo * float3(0.16, 0.055, 0.015);
    }

    float3 c = readLens(first, s, u, u.rotation, u.crop, u.levels.z, edge);

    if (kind == 4) {
        // Faceted glass: a clear centre and offset copies that fade in around it.
        float ring = smoothstep(0.18, 0.62, edge);
        float3 copies = 0;
        for (int i = 0; i < 5; i++) {
            float a = 0.35 + float(i) * 6.28318 / 5;
            float2 d = float2(cos(a), sin(a)) * 0.34 * min(aspect, 1.0);
            float spread = 0.02;
            float3 k;
            k.r = first.sample(bilinear, toSource(s * 0.92 + d * (1 - spread), aspect, u.rotation, u.crop), level(1)).r;
            k.g = first.sample(bilinear, toSource(s * 0.92 + d, aspect, u.rotation, u.crop), level(1)).g;
            k.b = first.sample(bilinear, toSource(s * 0.92 + d * (1 + spread), aspect, u.rotation, u.crop), level(1)).b;
            float facing = 0.35 + 0.65 * saturate(dot(normalize(q + 1e-4), -float2(cos(a), sin(a))));
            copies += k * facing;
        }
        c = mix(c, c * 0.45 + copies * 0.24, ring * 0.85);
    }

    // A display-referred picture has its highlights squeezed into the last few
    // percent. Open them back up so bright lights behave like bright lights.
    // Going by the weakest channel leaves strong colours alone: going by the
    // brightest one turns a vivid green towards orange.
    float headroom = u.gain.w;
    if (u.levels.y < 0.5) {
        float m = saturate(min3(c.r, c.g, c.b));
        c *= 1 + (headroom - 1) * m * m * m * m;
    }
    c *= u.levels.x;

    if (u.attachment.y > 0) {
        float3 d = readLens(second, s, u, u.rotation2, u.crop2, u.levels.w, edge);
        float m = saturate(min3(d.r, d.g, d.b));
        if (u.levels.y < 0.5) d *= 1 + (headroom - 1) * m * m * m * m;
        c += d * u.attachment.y;
    }

    c = max(c * u.gain.rgb, 0.0);

    if (u.gel.w > 0) {
        // The gel only colours what the flash reaches: near and lit things
        // take the colour, the far background barely does.
        float l = luma(c);
        float reach = smoothstep(0.004, 0.12, l) * mix(1.0, 0.55, edge * edge);
        float3 lit = u.gel.rgb * (l * 1.5 + 0.004);
        c = mix(c * mix(float3(1), u.gel.rgb, 0.6), lit, saturate(reach * u.gel.w));
    }

    float stops = u.falloff.w - u.falloff.x * pow(edge, u.falloff.y) - u.falloff.z * edge * edge
                - u.frame.w * pow(max(edge - 0.8, 0.0) / 0.2, 1.5);
    c = c * exp2(stops) * mask + rim * 0.18;
    out.write(float4(min(c, 64.0), 1), gid);
}

// MARK: Pass 2, light that spreads

// Bright areas only, at quarter resolution, energy preserving.
kernel void highlights(texture2d<float> scene [[texture(0)]],
                       texture2d<float, access::write> out [[texture(1)]],
                       uint2 gid [[thread_position_in_grid]]) {
    float2 size = float2(out.get_width(), out.get_height());
    float2 uv = (float2(gid) + 0.5) / size;
    float2 px = 1.0 / float2(scene.get_width(), scene.get_height());
    float3 c = 0;
    for (int y = -1; y <= 1; y += 2)
        for (int x = -1; x <= 1; x += 2)
            c += scene.sample(bilinear, uv + float2(x, y) * px).rgb;
    c *= 0.25;
    float m = max3(c.r, c.g, c.b);
    float knee = smoothstep(0.55, 2.2, m);
    out.write(float4(c * knee, m), gid);
}

// One arm of a starburst. Each pass reaches four times further than the last.
kernel void streak(texture2d<float> in [[texture(0)]],
                   texture2d<float, access::write> out [[texture(1)]],
                   constant float4 &u [[buffer(0)]],       // direction in px, attenuation, pass
                   uint2 gid [[thread_position_in_grid]]) {
    float2 size = float2(out.get_width(), out.get_height());
    float2 uv = (float2(gid) + 0.5) / size;
    float b = pow(4.0, u.w);
    float3 s = 0;
    for (int i = 0; i < 4; i++) {
        float w = pow(u.z, b * float(i));
        s += w * in.sample(bilinear, uv + u.xy * b * float(i) / size, level(0)).rgb;
    }
    out.write(float4(s, 1), gid);
}

// Only small, very bright points should flare: subtract the local average so a
// white sky does not turn into haze.
kernel void sparkle(texture2d<float> bright [[texture(0)]],
                    texture2d<float> soft [[texture(1)]],
                    texture2d<float, access::write> out [[texture(2)]],
                    uint2 gid [[thread_position_in_grid]]) {
    float3 a = bright.read(gid).rgb;
    float3 b = soft.read(gid).rgb;
    float3 d = max(a - b * 1.9, 0.0);
    out.write(float4(d * smoothstep(0.5, 1.8, luma(d)), 1), gid);
}

kernel void accumulate(texture2d<float> in [[texture(0)]],
                       texture2d<float, access::read_write> sum [[texture(1)]],
                       constant float4 &tint [[buffer(0)]],
                       uint2 gid [[thread_position_in_grid]]) {
    sum.write(float4(sum.read(gid).rgb + in.read(gid).rgb * tint.rgb, 1), gid);
}

// MARK: Pass 3, the emulsion

static float3 leakLight(float2 p, float aspect, float hue, int kind, int seed) {
    float r1 = rnd(int3(seed, 1, 0)), r2 = rnd(int3(seed, 2, 0)), r3 = rnd(int3(seed, 3, 0));
    float2 q = p * float2(aspect, 1);
    // Leaks come in at the long sides of the frame, where the film door is.
    float2 d = aspect >= 1 ? float2(p.x, r1 < 0.5 ? p.y : 1 - p.y) : float2(p.y, r1 < 0.5 ? p.x : 1 - p.x);
    float wander = fbm(q * 1.7 + r2 * 31, seed) - 0.5;
    float t = 0;
    if (kind == 0) {            // burn along one side
        float depth = 0.16 + 0.26 * r2;
        t = exp(-max(d.y + wander * 0.22, 0.0) / depth * 1.9);
        t *= smoothstep(0.0, 0.5, noise(float2(d.x * 2.2 + r3 * 9, 0.5), seed + 5) + 0.18);
    } else if (kind == 1) {     // band across the frame
        float at = 0.15 + 0.7 * r2, w = 0.05 + 0.1 * r3;
        float x = (d.x - at + wander * 0.16 + (d.y - 0.5) * (r1 - 0.5) * 0.3) / w;
        t = exp(-x * x) * mix(0.55, 1.0, 1 - d.y);
    } else {                    // bloom from a corner
        float2 c = float2(r2 < 0.5 ? 0.0 : aspect, r3 < 0.5 ? 0.0 : 1.0);
        float x = length(q - c) / (0.55 + 0.35 * r1) + wander * 0.5;
        t = exp(-x * x * 2.6);
    }
    t = saturate(t);
    // Stray light reaches the red layer first, then green, then blue. That is
    // why leaks run red, orange, yellow, white from the outside in.
    float3 e = float3(t, pow(t, 2.1) * 0.62, pow(t, 4.2) * 0.3);
    e.g *= exp2(hue * 1.1);
    e.b *= exp2(-hue * 1.6);
    return e;
}

static float speck(float2 px, float cell, float odds, int seed, float scale) {
    float2 g = px / cell;
    int2 i = int2(floor(g));
    float best = 0;
    for (int y = -1; y <= 1; y++)
        for (int x = -1; x <= 1; x++) {
            int2 c = i + int2(x, y);
            float3 r = rnd3(int3(c, seed));
            if (r.z > odds) continue;
            float3 s = rnd3(int3(c, seed + 101));
            float2 d = (g - float2(c) - r.xy) * cell / scale;
            float a = s.x * 6.283;
            d = float2(cos(a) * d.x - sin(a) * d.y, (sin(a) * d.x + cos(a) * d.y) * (1 + 2.5 * s.y));
            float radius = mix(0.35, 1.5, s.z * s.z * s.z);
            float ragged = 0.75 + 0.5 * noise(d * 2 + 40, seed + c.x);
            best = max(best, (1 - smoothstep(radius * ragged * 0.6, radius * ragged, length(d))) * mix(0.35, 1.0, s.y));
        }
    return best;
}

static float hair(float2 px, float cell, float odds, int seed, float scale) {
    float2 g = px / cell;
    int2 i = int2(floor(g));
    float best = 0;
    for (int y = -1; y <= 1; y++)
        for (int x = -1; x <= 1; x++) {
            int2 c = i + int2(x, y);
            float3 r = rnd3(int3(c, seed));
            if (r.z > odds) continue;
            float3 s = rnd3(int3(c, seed + 57));
            float2 d = (g - float2(c) - r.xy) * cell / scale;
            float a = s.x * 6.283;
            d = float2(cos(a) * d.x - sin(a) * d.y, sin(a) * d.x + cos(a) * d.y);
            float len = mix(5.0, 16.0, s.y);
            float bend = (s.z - 0.5) * 0.12;
            float y0 = bend * d.x * d.x + sin(d.x * 0.5 + s.x * 6) * 0.6;
            float slope = 2 * bend * d.x;
            float dist = abs(d.y - y0) / sqrt(1 + slope * slope);
            best = max(best, (1 - smoothstep(0.18, 0.5, dist)) * (1 - smoothstep(len * 0.8, len, abs(d.x))) * 0.75);
        }
    return best;
}

kernel void emulsion(texture2d<float> scene [[texture(0)]],
                     texture2d<float> bloom [[texture(1)]],
                     texture2d<float> halo [[texture(2)]],
                     texture2d<float> star [[texture(3)]],
                     texture2d<float> stamp [[texture(4)]],
                     texture2d<float> curve [[texture(5)]],
                     texture2d<float, access::write> out [[texture(6)]],
                     constant Emulsion &u [[buffer(0)]],
                     uint2 gid [[thread_position_in_grid]]) {
    float2 size = u.frame.xy;
    float2 p = (float2(gid) + 0.5) / size;
    float aspect = u.frame.z;
    int seed = as_type<int>(u.frame.w);
    float shortEdge = min(size.x, size.y);

    float3 e = scene.read(gid).rgb;

    if (abs(u.glow.w) > 0.001) {
        uint2 lim = uint2(size) - 1;
        float3 n = scene.read(uint2(gid.x, gid.y > 0 ? gid.y - 1 : 0)).rgb
                 + scene.read(uint2(gid.x, min(gid.y + 1, lim.y))).rgb
                 + scene.read(uint2(gid.x > 0 ? gid.x - 1 : 0, gid.y)).rgb
                 + scene.read(uint2(min(gid.x + 1, lim.x), gid.y)).rgb;
        // Work on ratios so the halo strength does not depend on brightness.
        float l = luma(e) + 1e-3, a = luma(n) * 0.25 + 1e-3;
        e *= clamp(pow(l / a, u.glow.w * 1.6), 0.6, 1.7);
    }

    float3 soft = bloom.sample(bilinear, p, level(0)).rgb;
    e = mix(e, soft, saturate(u.glow.x) * 0.5) + soft * u.glow.x * 0.35;
    e += star.sample(bilinear, p, level(0)).rgb * u.glow.y;
    // Halation adds red around a highlight but not inside it, where the red
    // layer is already saturated.
    float3 h = halo.sample(bilinear, p, level(0)).rgb;
    e += max(luma(h) - luma(e) * 0.25, 0.0) * u.halation.rgb * u.halation.w;

    if (u.leak.x > 0) {
        e += leakLight(p, aspect, u.leak.y, int(u.leak.z), as_type<int>(u.leak.w)) * u.leak.x * 2.6;
    }

    float ink = 0;
    if (u.stamp.w > 0.5) {
        ink = stamp.sample(bilinear, p, level(0)).r;
        if (u.stamp.w < 1.5) {
            float glow = stamp.sample(bilinear, p, level(3)).r * 0.55 + stamp.sample(bilinear, p, level(5)).r * 0.45;
            e = e * (1 - ink * 0.35) + u.stamp.rgb * (ink * 2.4 + glow * 0.55);
        }
    }

    if (u.balance.w > 0.5) e = float3(max(dot(e, u.mono.rgb), 0.0));

    e = float3(dot(u.separation0.rgb, e), dot(u.separation1.rgb, e), dot(u.separation2.rgb, e));

    // Stops from middle grey, then the couplers and the characteristic curve.
    float3 x = log2(max(e, 0.0002) / 0.18) + u.balance.rgb;
    x = float3(dot(u.couplers0.rgb, x), dot(u.couplers1.rgb, x), dot(u.couplers2.rgb, x));
    float adjust = 1 + u.shadowTint.w * 0.6;
    x *= adjust;
    x += u.glow.z * 1.5 * exp(-pow((x + 3.0) / 1.9, 2.0));
    x += u.highlightTint.w * 1.5 * exp(-pow((x - 2.2) / 1.5, 2.0));

    float3 up = max(u.white.rgb - u.grey.rgb, 1e-3), down = max(u.grey.rgb - u.black.rgb, 1e-3);
    float3 th = u.contrast.rgb * max(x, 0.0) / up, tl = u.contrast.rgb * max(-x, 0.0) / down;
    float ps = u.grey.w, pt = u.contrast.w;
    float3 y = u.grey.rgb + up * th / pow(1 + pow(th, ps), 1 / ps) - down * tl / pow(1 + pow(tl, pt), 1 / pt);

    float l = luma(y);
    y = l + (y - l) * u.black.w;

    // Selective colour.
    if (u.balance.w < 0.5) {
        float3 hsv = toHSV(saturate(y));
        float3 shift = 0;
        for (int i = 0; i < 6; i++) {
            float d = abs(fract(hsv.x - float(i) / 6 + 0.5) - 0.5) * 6;
            shift += u.hues[i].xyz * (d < 1 ? 0.5 + 0.5 * cos(d * M_PI_F) : 0.0);
        }
        if (any(abs(shift) > 1e-4)) {
            float weight = smoothstep(0.02, 0.2, hsv.y);
            // Lightness follows how vivid the colour is. If it did not, almost
            // grey areas would break into patches as their hue wanders.
            float vivid = min(2 * hsv.y * hsv.z, 1.0);
            float a = shift.x * weight * 2 * M_PI_F;
            // Rotate around the grey axis: keeps lightness steadier than HSV would.
            float3 k = float3(0.57735);
            float3 v = y - l;
            v = v * cos(a) + cross(k, v) * sin(a) + k * dot(k, v) * (1 - cos(a));
            y = l + v * (1 + shift.y * weight) + shift.z * vivid * 0.5 * (1 - abs(2 * l - 1));
        }
    }

    l = saturate(luma(y));
    y += u.shadowTint.rgb * (1 - l) * (1 - l) + u.highlightTint.rgb * l * l;
    y = saturate(y);
    y = float3(curve.sample(bilinear, float2((y.r * 255 + 0.5) / 256, 0.5), level(0)).r,
               curve.sample(bilinear, float2((y.g * 255 + 0.5) / 256, 0.5), level(0)).g,
               curve.sample(bilinear, float2((y.b * 255 + 0.5) / 256, 0.5), level(0)).b);
    y = mix(y, y * 0.8 + 0.12, u.white.w);

    if (u.grain.x > 0) {
        // Below a pixel the grain averages out, so it gets weaker instead of finer.
        float cell = max(u.grain.y, 1.0);
        float amount = u.grain.x * min(u.grain.y / cell, 1.0);
        float2 g = float2(gid) + 0.5;
        float2 g2 = float2x2(0.8, 0.6, -0.6, 0.8) * g;
        float3 n = grainField(g / cell, seed) * 0.72 + grainField(g2 / (cell * 1.9) + 77, seed + 13) * 0.55;
        n = mix(float3(n.g), n, u.grain.z);
        // Mixing two fields averages some of the grain away. Put it back.
        n.rb /= length(float2(1 - u.grain.z, u.grain.z));
        l = luma(y);
        float mid = sqrt(saturate(4 * l * (1 - l)));
        float dark = (1 - l) * smoothstep(0.0, 0.12, l);
        y += n * amount * mix(mid, dark * 1.5, u.grain.w);
    }

    float2 px = float2(gid);
    float unit = shortEdge / 900;
    int still = as_type<int>(u.debris.w);
    if (u.debris.x > 0) {
        float d = speck(px, 58 * unit, 0.07 * u.debris.x, still + 11, 1.5 * unit);
        y = mix(y, float3(0.93, 0.92, 0.88), d * 0.8);
        float k = speck(px, 90 * unit, 0.05 * u.debris.x, still + 23, 1.7 * unit);
        y *= 1 - k * 0.6;
    }
    if (u.debris.y > 0) {
        float d = hair(px, 260 * unit, 0.16 * u.debris.y, still + 31, 2.4 * unit);
        y = mix(y, float3(0.9, 0.89, 0.85), d * 0.7);
    }
    if (u.debris.z > 0) {
        for (int i = 0; i < 4; i++) {
            // Scratches stay near one place for a second or so and tremble.
            float3 r = rnd3(int3(i, still / 14, 991));
            if (r.z > u.debris.z) continue;
            float at = r.x * size.x + (rnd(int3(i, still, 17)) - 0.5) * 3 * unit;
            float line = 1 - smoothstep(0.35 * unit, 1.1 * unit, abs(px.x - at));
            line *= smoothstep(0.25, 0.7, noise(float2(px.y / (size.y * 0.4), r.y * 50), still));
            y = mix(y, float3(0.85, 0.88, 0.8), line * 0.4);
        }
    }

    if (u.stamp.w > 1.5) {
        float shade = stamp.sample(bilinear, p + float2(-0.0015, -0.002), level(1)).r;
        y = mix(y * (1 - shade * 0.35), u.stamp.rgb, ink);
    }
    out.write(float4(saturate(y), 1), gid);
}

// MARK: Pass 4, electronics

static inline float3 toYIQ(float3 c) {
    return float3(dot(c, float3(0.299, 0.587, 0.114)), dot(c, float3(0.596, -0.274, -0.322)), dot(c, float3(0.211, -0.523, 0.312)));
}
static inline float3 fromYIQ(float3 c) {
    return float3(c.x + 0.956 * c.y + 0.621 * c.z, c.x - 0.272 * c.y - 0.647 * c.z, c.x - 1.106 * c.y + 1.703 * c.z);
}

kernel void electronics(texture2d<float> in [[texture(0)]],
                        texture2d<float> smear [[texture(1)]],
                        texture2d<float, access::write> out [[texture(2)]],
                        constant Signal &u [[buffer(0)]],
                        uint2 gid [[thread_position_in_grid]]) {
    float2 size = u.frame.xy;
    float2 p = (float2(gid) + 0.5) / size;
    int style = int(u.frame.z);
    int tick = int(u.frame.w * 30);
    int seed = as_type<int>(u.b.w);
    float lines = u.a.x > 0 ? min(u.a.x, size.y) : size.y;
    float step = size.y / lines;                 // output pixels per line
    float lod = max(0.0, log2(step) - 0.25);
    float2 texel = float2(step) / size;

    if (style == 1) {
        float3 c = in.sample(bilinear, p, level(lod)).rgb;
        if (u.a.y > 0) {
            float3 n = in.sample(bilinear, p + float2(texel.x, 0), level(lod)).rgb
                     + in.sample(bilinear, p - float2(texel.x, 0), level(lod)).rgb
                     + in.sample(bilinear, p + float2(0, texel.y), level(lod)).rgb
                     + in.sample(bilinear, p - float2(0, texel.y), level(lod)).rgb;
            float d = luma(c) - luma(n) * 0.25;
            c += clamp(d * u.a.y * 2.2, -0.14, 0.14);
        }
        if (u.a.w > 0) c += smear.sample(bilinear, p, level(0)).rgb * u.a.w * float3(0.9, 0.85, 1.0);
        if (u.a.z > 0) {
            float2 cell = float2(gid) / step;
            float3 fine = gauss3(int3(int2(cell), seed + tick));
            float3 blot = grainField(cell / 5.5, seed + tick + 3);
            float l = luma(c), dark = mix(1.0, 0.35, smoothstep(0.05, 0.75, l));
            float3 yiq = toYIQ(c);
            yiq.x += fine.x * 0.022 * u.a.z * dark;
            yiq.yz += (blot.xy * 0.034 + fine.yz * 0.018) * u.a.z * dark;
            c = fromYIQ(yiq);
        }
        out.write(float4(saturate(c), 1), gid);
        return;
    }

    // Tape. Everything happens per scan line.
    float row = floor(p.y * lines);
    float wear = u.b.y;
    float y = (row + 0.5) / lines;
    float shift = (noise(float2(row * 0.09, tick * 0.7), seed) - 0.5) * 0.0035 * wear
                + (rnd(int3(int(row), tick, seed)) - 0.5) * 0.0011 * wear;
    // The heads switch just above the bottom edge and the picture tears there.
    float tear = smoothstep(0.972, 0.995, y);
    shift += tear * (0.03 + 0.05 * noise(float2(row * 0.6, tick * 0.9), seed + 2)) * wear;
    // Every few seconds a crease rolls up the picture.
    float roll = fract(u.frame.w * 0.11 + rnd(int3(seed, 5, 5)));
    float crease = exp(-pow((y - (1.15 - roll * 3.2)) / 0.018, 2.0)) * wear;
    shift += crease * (noise(float2(row * 0.8, tick), seed + 4) - 0.5) * 0.06;

    float2 q = float2(p.x + shift, y);
    float w = u.b.x;
    float3 a = toYIQ(in.sample(bilinear, q, level(lod)).rgb);
    float3 left = toYIQ(in.sample(bilinear, q - float2(texel.x * 1.5, 0), level(lod)).rgb);
    float3 right = toYIQ(in.sample(bilinear, q + float2(texel.x * 1.5, 0), level(lod)).rgb);
    float Y = (a.x * 2 + left.x + right.x) * 0.25;
    // Peaking overshoots to the right of an edge, never to the left.
    Y += clamp((a.x - left.x) * u.a.y, -0.16, 0.16);

    float2 iq = 0;
    float total = 0;
    for (int i = -5; i <= 5; i++) {
        float k = exp(-float(i * i) / 11.0);
        float2 at = q + float2((float(i) / 5 - 0.45) * w, (i & 1) ? texel.y : 0);
        iq += k * toYIQ(in.sample(bilinear, at, level(lod + 1.5)).rgb).yz;
        total += k;
    }
    iq /= total;

    float2 cell = float2(p.x * lines * size.x / size.y, row);
    float3 fine = gauss3(int3(int2(cell), tick + seed));
    float2 blot = grainField(float2(cell.x / 34, row / 3.0), tick + seed + 9).xy;
    Y += fine.x * 0.02 * u.a.z * (1.2 - Y);
    iq += blot * 0.02 * u.a.z;

    float3 c = fromYIQ(float3(Y, iq));
    if (u.a.w > 0) c += smear.sample(bilinear, p, level(0)).rgb * u.a.w;

    float snow = rnd(int3(int(cell.x / 5), int(row), tick + seed));
    c = mix(c, float3(snow), saturate(tear * 0.55 * wear));
    c = mix(c, float3(0.85), crease * smoothstep(0.62, 0.9, noise(float2(cell.x / 16, row), tick + seed)) * 0.8);
    float drop = rnd(int3(int(row), tick, seed + 44));
    if (drop < 0.0016 * wear) {
        float at = rnd(int3(int(row), tick, seed + 45));
        c = mix(c, float3(0.92), smoothstep(0.0, 0.004, p.x - at) * (1 - smoothstep(0.02, 0.09, p.x - at)) * 0.9);
    }
    c *= 1 - u.b.z * 0.16 * (0.5 + 0.5 * cos(p.y * lines * 2 * M_PI_F)) * smoothstep(1.4, 2.4, step);
    // Black borders where the active picture ends.
    c *= smoothstep(0.0, 0.004, p.x) * smoothstep(0.0, 0.004, 1 - p.x);
    out.write(float4(saturate(c), 1), gid);
}

// MARK: Pass 5, the print

static float roundedBox(float2 p, float2 half_, float r) {
    float2 d = abs(p) - half_ + r;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}

kernel void layout(array<texture2d<float>, 4> cells [[texture(0)]],
                   texture2d<float, access::write> out [[texture(4)]],
                   constant Layout &u [[buffer(0)]],
                   uint2 gid [[thread_position_in_grid]]) {
    float2 px = float2(gid) + 0.5;
    int style = int(u.canvas.w), seed = as_type<int>(u.detail.y);
    float2 size = u.canvas.xy;
    float unit = min(size.x, size.y) / 1000;
    float3 paper = u.color.rgb;

    if (style == 1) {
        // Instant print: faint tooth in the white plastic, light from the top left.
        float tooth = (fbm(px / (7 * unit), seed) - 0.5) * 0.012 + (noise(px / (1.6 * unit), seed) - 0.5) * 0.008;
        float2 n = px / size;
        paper += tooth + (0.5 - n.y) * 0.022 + (0.5 - n.x) * 0.01;
        float outer = -roundedBox(px - size * 0.5, size * 0.5, 0);
        paper *= 1 - 0.06 * exp(-outer / (5 * unit));
    } else if (style == 3) {
        // Slide mount: pressed card with visible fibres.
        float fibre = fbm(float2(px.x / (3 * unit), px.y / (15 * unit)), seed);
        paper += (fibre - 0.5) * 0.045 + (noise(px / (1.8 * unit), seed) - 0.5) * 0.025;
    }

    float3 c = paper;
    float corner = u.color.w, wobble = u.detail.x;
    for (int i = 0; i < int(u.canvas.z); i++) {
        float4 r = u.cells[i];
        float2 half_ = r.zw * 0.5, center = r.xy + half_;
        float2 d = px - center;
        float e = roundedBox(d, half_, corner);
        if (wobble > 0) e += (fbm(px / (70 * unit), seed + i) - 0.5) * wobble * 2.2 + (noise(px / (9 * unit), seed) - 0.5) * wobble * 0.35;
        float inside = 1 - smoothstep(-0.7, 0.7, e);
        if (style == 1 || style == 3) {
            // The picture sits below the surface.
            float lip = exp(-max(e, 0.0) / (2.2 * unit)) * (e > 0 ? 1 : 0);
            c *= 1 - lip * (d.y < 0 ? 0.2 : 0.08);
        }
        if (inside > 0) {
            float2 uv = (px - r.xy) / r.zw;
            float3 v = cells[i].sample(bilinear, uv, level(0)).rgb;
            if (style == 1) v *= 1 - 0.16 * exp(e / (5 * unit));
            if (style == 2) v = mix(v, v * float3(0.7, 0.45, 0.3), exp(e / (3 * unit)) * 0.7);
            c = mix(c, v, inside);
        }
    }

    if (style == 2 && u.detail.z > 0.5) {
        // One perforation beside the frame, on the leading edge of the film.
        float4 r = u.cells[0];
        bool tall = u.detail.w > 0.5;
        float room = tall ? r.y : r.x;
        float2 half_ = tall ? float2(r.z * 0.075, room * 0.30) : float2(room * 0.30, r.w * 0.11);
        float2 at = tall ? float2(r.x + r.z * 0.5, room * 0.46) : float2(room * 0.46, r.y + r.w * 0.5);
        float e = roundedBox(px - at, half_, min(half_.x, half_.y) * 0.45) + (noise(px / (22 * unit), seed) - 0.5) * 2.5 * unit;
        float hole = 1 - smoothstep(-1.0, 1.0, e);
        c = mix(c + float3(0.32, 0.15, 0.05) * exp(-max(e, 0.0) / (7 * unit)), float3(0.965, 0.955, 0.93), hole);
    }
    out.write(float4(saturate(c), 1), gid);
}

// MARK: Screen

struct Quad {
    float4 position [[position]];
    float2 uv;
};
vertex Quad quadVertex(uint i [[vertex_id]], constant float4 &rect [[buffer(0)]], constant int &turns [[buffer(1)]]) {
    float2 p = float2(i & 1, i >> 1);
    Quad q;
    q.position = float4(mix(rect.xy, rect.zw, p), 0, 1);
    float2 uv = float2(p.x, 1 - p.y);
    for (int k = 0; k < turns; k++) uv = float2(uv.y, 1 - uv.x);
    q.uv = uv;
    return q;
}
fragment float4 quadFragment(Quad q [[stage_in]], texture2d<float> t [[texture(0)]]) {
    return float4(t.sample(bilinear, q.uv).rgb, 1);
}
