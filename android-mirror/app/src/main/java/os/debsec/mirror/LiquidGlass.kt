package os.debsec.mirror

import android.graphics.RenderEffect
import android.graphics.RuntimeShader
import android.os.Build
import android.view.View
import android.annotation.TargetApi

/**
 * Liquid glass lens for ONE surface (design rule 22: use sparingly).
 * AGSL port of the shell's liquidglass.frag, itself ported from liquidGL by NaughtyDuk (MIT).
 *
 * The effect is applied to the background view and only changes pixels inside the
 * rounded rectangle of [surface]; everything else passes through untouched.
 * Android < 13 has no RuntimeShader: the surface keeps its flat background instead.
 */
object LiquidGlass {
    // Same model as shell/shaders/liquidglass.frag: displacement at the rim (real refraction),
    // 3 dp readability blur, saturation 150 %, fill, light edge, rim glow, grain.

    private const val AGSL = """
        uniform shader content;
        uniform float4 box;        // left, top, width, height in px (background coordinates)
        uniform float radius;
        uniform float edgePx;      // refraction edge zone (10 dp)
        uniform float softPx;      // soft knee (4 dp)
        uniform float strengthPx;  // displacement scale (36 dp -> max 18 dp)
        uniform float blurPx;      // readability blur (3 dp)
        uniform float saturation;  // 1.5
        uniform float highlight;   // top light edge (.16)
        uniform float glow;        // rim glow (.06)
        uniform float glowPx;      // rim glow reach (14 dp)
        uniform float grain;       // .03
        uniform half4 fill;        // rgb + strength (.44 dark)

        float sdRoundBox(float2 p, float2 b, float r) {
            float2 q = abs(p) - b + r;
            return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
        }

        float2 boxNormal(float2 p, float2 b, float r) {
            float e = 0.5;
            float2 g = float2(sdRoundBox(p + float2(e, 0.0), b, r) - sdRoundBox(p - float2(e, 0.0), b, r),
                              sdRoundBox(p + float2(0.0, e), b, r) - sdRoundBox(p - float2(0.0, e), b, r));
            float l = length(g);
            return l > 0.0 ? g / l : float2(0.0, -1.0);
        }

        float hash(float2 st) {
            return fract(sin(dot(st, float2(12.9898, 78.233))) * 43758.5453123);
        }

        half4 main(float2 coord) {
            float2 size = box.zw;
            float2 b = 0.5 * size;
            float2 p = coord - box.xy - b;
            float r = min(radius, min(b.x, b.y));
            float d = sdRoundBox(p, b, r);
            if (d > 0.5) return content.eval(coord);
            float inShape = 1.0 - smoothstep(-0.5, 0.5, d);
            float depth = -d;
            float2 n = boxNormal(p, b, r);

            // displacement: 1 at the rim -> 0 at edgePx, soft knee, centre untouched
            float t = clamp(depth / max(edgePx, 0.001), 0.0, 1.0);
            float knee = 1.0 - smoothstep(max(edgePx - softPx, 0.0), edgePx, depth);
            float amount = 0.5 * strengthPx * (1.0 - t) * (1.0 - t) * knee;
            float2 at = coord + n * amount;

            half4 col = content.eval(at);
            for (int i = 1; i <= 8; i++) {          // golden-angle disk, radius blurPx
                float fi = float(i);
                float a = fi * 2.39996323;
                float rr = sqrt(fi / 8.0) * blurPx;
                col += content.eval(at + float2(cos(a), sin(a)) * rr);
            }
            col /= 9.0;

            half lum = dot(col.rgb, half3(0.2126, 0.7152, 0.0722));
            col.rgb = mix(half3(lum), col.rgb, half(saturation));
            col.rgb = mix(col.rgb, fill.rgb, fill.a);
            float light = highlight * (1.0 - smoothstep(0.0, 1.0, depth)) * clamp(-n.y, 0.0, 1.0);
            float rim = glow * (1.0 - smoothstep(1.0, 1.0 + glowPx, depth));
            float noise = (hash(coord) - 0.5) * grain;
            col.rgb = clamp(col.rgb + half3(light + rim + noise), 0.0, 1.0);
            return mix(content.eval(coord), col, inShape);
        }
    """

    /** Returns true when glass is active, false when the flat fallback stays in place. */
    fun attach(background: View, surface: View, radiusPx: Float, tintArgb: Int, eco: Boolean): Boolean {
        if (eco || Build.VERSION.SDK_INT < 33) return false
        Api33.attach(background, surface, radiusPx, tintArgb)
        return true
    }

    @TargetApi(33)
    private object Api33 {
        fun attach(background: View, surface: View, radiusPx: Float, tintArgb: Int) {
            val shader = RuntimeShader(AGSL)
            val res = background.resources
            // All values come from theme/tokens/tokens.json via res/values/tokens.xml (generated)
            shader.setFloatUniform("edgePx", res.getDimension(R.dimen.glass_edge))
            shader.setFloatUniform("softPx", res.getDimension(R.dimen.glass_edgeSoft))
            shader.setFloatUniform("strengthPx", res.getDimension(R.dimen.glass_strength))
            shader.setFloatUniform("blurPx", res.getDimension(R.dimen.glass_blur))
            shader.setFloatUniform("glowPx", res.getDimension(R.dimen.glass_rimGlowReach))
            shader.setFloatUniform("saturation", res.getFloat(R.dimen.glass_saturation))
            shader.setFloatUniform("highlight", res.getFloat(R.dimen.glass_highlight))
            shader.setFloatUniform("glow", res.getFloat(R.dimen.glass_rimGlow))
            shader.setFloatUniform("grain", res.getFloat(R.dimen.glass_grain))
            shader.setFloatUniform("radius", radiusPx)
            shader.setFloatUniform(
                "fill",
                ((tintArgb shr 16) and 0xFF) / 255f, ((tintArgb shr 8) and 0xFF) / 255f,
                (tintArgb and 0xFF) / 255f, res.getFloat(R.dimen.glass_fillAlpha)
            )
            val update = {
                val bg = IntArray(2).also(background::getLocationInWindow)
                val sf = IntArray(2).also(surface::getLocationInWindow)
                shader.setFloatUniform(
                    "box", (sf[0] - bg[0]).toFloat(), (sf[1] - bg[1]).toFloat(),
                    surface.width.toFloat(), surface.height.toFloat()
                )
                background.setRenderEffect(RenderEffect.createRuntimeShaderEffect(shader, "content"))
            }
            surface.addOnLayoutChangeListener { _, _, _, _, _, _, _, _, _ -> update() }
            surface.post { update() }
        }
    }
}
