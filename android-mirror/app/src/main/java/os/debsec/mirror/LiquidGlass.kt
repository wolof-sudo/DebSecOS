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

    private const val AGSL = """
        uniform shader content;
        uniform float4 box;        // left, top, width, height in px (background coordinates)
        uniform float radius;
        uniform float refraction;  // px
        uniform float bevelDepth;  // px
        uniform float bevelWidth;  // fraction of min(width, height)
        uniform half4 tint;        // rgb + strength

        float udRoundBox(float2 p, float2 b, float r) {
            return length(max(abs(p) - b + r, 0.0)) - r;
        }

        float2 cornerNormal(float2 p, float2 b, float r, float2 fallback) {
            float2 q = abs(p) - b + r;
            float2 m = max(q, 0.0);
            float l = length(m);
            if (l <= 0.0) return fallback;
            float w = smoothstep(0.0, max(r * 0.5, 1.0), min(m.x, m.y));
            if (w <= 0.0) return fallback;
            float2 s = float2(p.x < 0.0 ? -1.0 : 1.0, p.y < 0.0 ? -1.0 : 1.0);
            return normalize(mix(fallback, s * (m / l), w));
        }

        half4 main(float2 coord) {
            float2 size = box.zw;
            float2 p = coord - box.xy - 0.5 * size;
            float2 b = 0.5 * size;
            float d = udRoundBox(p, b, radius);
            if (d > 0.5) return content.eval(coord);
            float inShape = 1.0 - smoothstep(-0.5, 0.5, d);

            float bevelPx = bevelWidth * min(size.x, size.y);
            float edge = 1.0 - smoothstep(0.0, bevelPx, -d);
            float amount = edge * refraction + pow(edge, 10.0) * bevelDepth;
            float2 pn = p / size.y;
            float centreBlend = smoothstep(0.15, 0.45, length(pn));
            float2 dir = cornerNormal(p, b, radius, normalize(pn + float2(0.000001)));
            float2 sampleAt = coord + dir * amount * centreBlend;

            half4 col = (content.eval(sampleAt)
                       + content.eval(sampleAt + float2(1.5, 0.0))
                       + content.eval(sampleAt - float2(1.5, 0.0))
                       + content.eval(sampleAt + float2(0.0, 1.5))
                       + content.eval(sampleAt - float2(0.0, 1.5))) / 5.0;
            col.rgb = mix(col.rgb, tint.rgb, tint.a);
            float rim = (1.0 - smoothstep(0.0, 1.5, -d)) * smoothstep(0.0, -b.y, p.y) * 0.18;
            col.rgb += half3(rim);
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
            val density = background.resources.displayMetrics.density
            shader.setFloatUniform("refraction", 10f * density)
            shader.setFloatUniform("bevelDepth", 40f * density)
            shader.setFloatUniform("bevelWidth", 0.16f)
            shader.setFloatUniform("radius", radiusPx)
            shader.setFloatUniform(
                "tint",
                ((tintArgb shr 16) and 0xFF) / 255f, ((tintArgb shr 8) and 0xFF) / 255f,
                (tintArgb and 0xFF) / 255f, 0.35f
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
