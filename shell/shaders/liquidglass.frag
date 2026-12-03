// DebSecOS liquid glass – fragment shader (Qt 6 RHI, compile with qsb).
// Ported and simplified from liquidGL v3.0.0 by NaughtyDuk (MIT), see THIRD_PARTY.md.
// Kept: rounded-box SDF, edge refraction + bevel, corner normals, light frost, tint.
// Dropped: interaction deform, tilt, reveal, stacking, shadows, animated specular.
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 bounds;        // xy = surface origin in source UV, zw = surface size in source UV
    vec2 boxSize;       // surface size in px
    vec2 texSize;       // source texture size in px
    float radius;       // corner radius in px
    float refraction;   // edge offset strength (UV units), e.g. 0.012
    float bevelDepth;   // extra offset at the very edge, e.g. 0.06
    float bevelWidth;   // bevel width as fraction of min(boxSize), e.g. 0.16
    float frost;        // blur radius in texels, 0 = off
    vec4 tint;          // rgb tint, a = strength
};

layout(binding = 1) uniform sampler2D source;

float udRoundBox(vec2 p, vec2 b, float r) {
    return length(max(abs(p) - b + r, 0.0)) - r;
}

vec2 cornerNormal(vec2 p, vec2 b, float r, vec2 fallback) {
    vec2 q = abs(p) - b + r;
    vec2 m = max(q, 0.0);
    float l = length(m);
    if (l <= 0.0) return fallback;
    float w = smoothstep(0.0, max(r * 0.5, 1.0), min(m.x, m.y));
    if (w <= 0.0) return fallback;
    vec2 s = vec2(p.x < 0.0 ? -1.0 : 1.0, p.y < 0.0 ? -1.0 : 1.0);
    return normalize(mix(fallback, s * (m / l), w));
}

float hash(vec2 st) {
    return fract(sin(dot(st, vec2(12.9898, 78.233))) * 43758.5453123);
}

void main() {
    vec2 p_px = (qt_TexCoord0 - 0.5) * boxSize;
    vec2 b_px = 0.5 * boxSize;
    vec2 p = p_px / boxSize.y;

    float d = udRoundBox(p_px, b_px, radius);
    float inShape = 1.0 - smoothstep(-0.5, 0.5, d);
    if (inShape <= 0.0) { fragColor = vec4(0.0); return; }

    float bevelPx = bevelWidth * min(boxSize.x, boxSize.y);
    float edge = 1.0 - smoothstep(0.0, bevelPx, -d);
    float amount = edge * refraction + pow(edge, 10.0) * bevelDepth;
    float centreBlend = smoothstep(0.15, 0.45, length(p));
    vec2 dir = cornerNormal(p_px, b_px, radius, normalize(p + vec2(0.000001)));
    vec2 offset = dir * amount * centreBlend;

    vec2 mapped = bounds.xy + qt_TexCoord0 * bounds.zw;
    vec2 refracted = clamp(mapped + offset, 0.0, 1.0);

    vec2 texel = 1.0 / texSize;
    vec4 col;
    if (frost > 0.0) {
        vec4 sum = vec4(0.0);
        const int SAMPLES = 8;   // liquidGL uses 16; 8 keeps it cheap (hardware budget)
        for (int i = 0; i < SAMPLES; i++) {
            float a = hash(qt_TexCoord0 + float(i)) * 6.283185;
            float r = sqrt(hash(qt_TexCoord0 - float(i))) * frost * 4.0;
            sum += texture(source, refracted + vec2(cos(a), sin(a)) * texel * r);
        }
        col = sum / float(SAMPLES);
    } else {
        col = texture(source, refracted);
    }

    col.rgb = mix(col.rgb, tint.rgb, tint.a);
    // 1 px light rim on top edge (design rule 5)
    float rim = (1.0 - smoothstep(0.0, 1.5, -d)) * smoothstep(0.0, -b_px.y, p_px.y) * 0.18;
    col.rgb += rim;
    col.a = 1.0;
    fragColor = col * inShape * qt_Opacity;
}
