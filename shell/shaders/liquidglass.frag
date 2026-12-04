// DebSecOS "Linse" – real liquid glass (Qt 6 RHI, compile with qsb).
// Refraction model ported and simplified from liquidGL v3.0.0 by NaughtyDuk (MIT), see THIRD_PARTY.md.
//
// What makes it glass and not frosted CSS: the backdrop is DISPLACED, not just blurred.
// Inside a 10 px edge zone the backdrop is pulled outward along the surface normal, up to
// strength/2 px at the rim (SVG feDisplacementMap semantics: scale 36 → ±18 px), easing to
// zero at the inner edge with a 4 px soft knee; the centre stays undistorted. A 3 px blur only
// keeps text readable. Then: saturation 150 %, fill, 1 px top light edge, inner rim glow, 3 % grain.
//
// mode 0 = refract the wallpaper texture (nothing between surface and wallpaper)
// mode 1 = overlay only: fill + light edge + glow + grain with alpha; Hyprland blurs what is
//          behind (windows). Used when a window lies under the surface – the shell cannot
//          sample other clients' pixels, only the compositor can.
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 bounds;        // xy = surface origin in source UV, zw = surface size in source UV
    vec4 fill;          // rgb fill colour, a = fill strength (.44 dark / .56 light)
    vec2 boxSize;       // surface size in px
    vec2 texSize;       // source texture size in px
    float radius;       // corner radius in px
    float edgePx;       // refraction edge zone, px (10)
    float softPx;       // soft knee at the inner end of the zone, px (4)
    float strengthPx;   // displacement scale, px (36 → max 18 px offset)
    float blurPx;       // readability blur radius, px (3)
    float saturation;   // 1.5
    float highlight;    // top light edge alpha (.16)
    float glow;         // inner rim glow alpha (.06)
    float glowPx;       // rim glow reach, px (14)
    float grain;        // noise amplitude (.03)
    float mode;         // 0 refract, 1 overlay
};

layout(binding = 1) uniform sampler2D source;

float sdRoundBox(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// Outward normal of the rounded box (gradient of the SDF, numerically)
vec2 boxNormal(vec2 p, vec2 b, float r) {
    const float e = 0.5;
    vec2 g = vec2(sdRoundBox(p + vec2(e, 0.0), b, r) - sdRoundBox(p - vec2(e, 0.0), b, r),
                  sdRoundBox(p + vec2(0.0, e), b, r) - sdRoundBox(p - vec2(0.0, e), b, r));
    float l = length(g);
    return l > 0.0 ? g / l : vec2(0.0, -1.0);
}

float hash(vec2 st) {
    return fract(sin(dot(st, vec2(12.9898, 78.233))) * 43758.5453123);
}

void main() {
    vec2 b = 0.5 * boxSize;
    vec2 p = (qt_TexCoord0 - 0.5) * boxSize;     // px, centre origin, y down
    float r = min(radius, min(b.x, b.y));
    float d = sdRoundBox(p, b, r);               // < 0 inside
    float inShape = 1.0 - smoothstep(-0.5, 0.5, d);
    if (inShape <= 0.0) { fragColor = vec4(0.0); return; }
    float depth = -d;                            // px from the rim, inward
    vec2 n = boxNormal(p, b, r);

    // light edge: 1 px line along the upper rim (inset 0 1px 0), strongest where the rim faces up
    float lineMask = 1.0 - smoothstep(0.0, 1.0, depth);
    float topFacing = clamp(-n.y, 0.0, 1.0);
    float light = highlight * lineMask * topFacing;
    // inner rim glow (inset 0 0 14px 1px): full for the first px, then fades over glowPx
    float rimGlow = glow * (1.0 - smoothstep(1.0, 1.0 + glowPx, depth));
    float noise = (hash(qt_TexCoord0 * boxSize) - 0.5) * grain;

    if (mode > 0.5) {
        // Overlay: premultiplied fill + light; the compositor provides the blurred backdrop.
        float a = clamp(fill.a + light + rimGlow, 0.0, 1.0);
        vec3 rgb = fill.rgb * fill.a + vec3(light + rimGlow) + vec3(noise) * a;
        fragColor = vec4(rgb, a) * inShape * qt_Opacity;
        return;
    }

    // Refraction: displacement profile 1 at the rim → 0 at edgePx, soft knee at the inner end
    float t = clamp(depth / max(edgePx, 0.001), 0.0, 1.0);
    float knee = 1.0 - smoothstep(max(edgePx - softPx, 0.0), edgePx, depth);
    float amount = 0.5 * strengthPx * (1.0 - t) * (1.0 - t) * knee;
    vec2 texel = 1.0 / texSize;
    vec2 mapped = bounds.xy + qt_TexCoord0 * bounds.zw;
    vec2 uv = clamp(mapped + n * amount * texel, 0.0, 1.0);

    // readability blur: 12 taps on a golden-angle disk of radius blurPx (fixed pattern, no sparkle)
    vec4 col = texture(source, uv);
    if (blurPx > 0.0) {
        vec4 sum = col;
        const int TAPS = 12;
        for (int i = 1; i <= TAPS; i++) {
            float fi = float(i);
            float a = fi * 2.39996323;
            float rr = sqrt(fi / float(TAPS)) * blurPx;
            sum += texture(source, clamp(uv + vec2(cos(a), sin(a)) * rr * texel, 0.0, 1.0));
        }
        col = sum / float(TAPS + 1);
    }

    float lum = dot(col.rgb, vec3(0.2126, 0.7152, 0.0722));
    col.rgb = mix(vec3(lum), col.rgb, saturation);
    col.rgb = mix(col.rgb, fill.rgb, fill.a);
    col.rgb += vec3(light + rimGlow + noise);
    fragColor = vec4(clamp(col.rgb, 0.0, 1.0), 1.0) * inShape * qt_Opacity;
}
