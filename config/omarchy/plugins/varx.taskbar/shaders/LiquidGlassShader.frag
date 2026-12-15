#version 440
// Winmarchy True Optical Liquid Glass Shader
// Combines OverShifted/LiquidGlass (squircle SDF) + 0-ss/MacShell (real Snell's Law n=1.5
// pixel refraction, 24-tap Golden-Angle mipmap disk blur, RGB chromatic dispersion,
// vertical lens magnification, adaptive luminance tint, top-left directional specular rim,
// liquid surface-tension meniscus, Tahoe corner-light border, and triangular grain).

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 u_size;          // Glass item size in px
    vec2 u_srcSize;       // Backdrop texture size in px (screen size)
    vec2 u_srcOffset;     // Top-left of glass item inside screen backdrop, px
    float u_hasSrc;       // 1.0 when live backdrop texture is bound, 0.0 fallback
    float u_radius;       // Corner radius, px
    float u_power;        // Squircle exponent (2.0..5.0)
    float u_refraction;   // Bezel thickness & Snell displacement strength (0..1)
    float u_dispersion;   // RGB chromatic dispersion strength (0..1)
    float u_blurPx;       // Optical frosted blur radius, px (0..18)
    float u_glowWeight;   // Specular rim & hairline intensity (0..0.60)
    float u_noise;        // Triangular monochrome optical grain (0..0.15)
    float u_tintAlpha;    // Glass tint opacity (0.05..0.72)
    float u_cornerLight;  // Tahoe corner-light & meniscus intensity (0..1)
    float u_dark;         // 1.0 dark theme, 0.0 light theme
    vec4 u_tintColor;     // Theme base tint color
    vec4 u_accentColor;   // Theme accent color
};

layout(binding = 1) uniform sampler2D src;

const int   TAPS   = 24;
const float GOLDEN = 2.39996323;

float roundBox(vec2 q, vec2 hs, float r) {
    vec2 d = abs(q) - (hs - r);
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}

float sdSquircleBox(vec2 p, vec2 hs, float r, float power) {
    float cr = min(r, min(hs.x, hs.y));
    if (cr <= 0.5) return roundBox(p, hs, 0.0);
    vec2 inner = max(hs - vec2(cr), vec2(0.0));
    vec2 q = max(abs(p) - inner, vec2(0.0)) / cr;
    float n = clamp(power, 1.8, 6.0);
    float norm = pow(pow(q.x, n) + pow(q.y, n) + 1e-6, 1.0 / n);
    vec2 inside = abs(p) - hs;
    float dInside = min(max(inside.x, inside.y), 0.0);
    float dCorner = (norm - 1.0) * cr;
    return (q.x > 0.0 && q.y > 0.0) ? dCorner : dInside;
}

float ign(vec2 p) {
    return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

vec3 backdropLod(vec2 pItem, float lod) {
    vec2 uv = (pItem + u_srcOffset) / max(u_srcSize, vec2(1.0));
    return textureLod(src, clamp(uv, vec2(0.001), vec2(0.999)), lod).rgb;
}

vec3 blurredDisp(vec2 pItem, vec2 disp, float disperse, float rad) {
    if (rad <= 0.35 && disperse <= 0.001) {
        return backdropLod(pItem + disp, 0.0);
    }
    float R   = max(rad, 0.4) * 1.45;
    float gap = R * sqrt(3.14159265 / float(TAPS));
    float lod = clamp(log2(max(gap, 1.0)) + 0.30, 0.0, 5.5);
    float rot = ign(gl_FragCoord.xy) * 6.2831853;
    vec3  acc = vec3(0.0);
    float wsum = 0.0;
    for (int i = 0; i < TAPS; ++i) {
        float fi = float(i) + 0.5;
        float r  = sqrt(fi / float(TAPS));
        float a  = fi * GOLDEN + rot;
        float w  = exp(-2.2 * r * r);
        vec2  o  = vec2(cos(a), sin(a)) * r * R;
        vec3  c;
        c.r = backdropLod(pItem + o + disp * (1.0 + disperse), lod).r;
        c.g = backdropLod(pItem + o + disp,                    lod).g;
        c.b = backdropLod(pItem + o + disp * (1.0 - disperse), lod).b;
        acc  += c * w;
        wsum += w;
    }
    return acc / max(wsum, 1e-4);
}

void main() {
    vec2 p  = qt_TexCoord0 * u_size;
    vec2 hs = max(u_size * 0.5, vec2(1.0));
    vec2 q  = p - hs;
    float r = min(u_radius, min(hs.x, hs.y));

    float sd  = sdSquircleBox(q, hs, r, u_power);
    float cov = clamp(0.55 - sd, 0.0, 1.0);
    if (cov <= 0.001) {
        discard;
    }

    float t  = max(-sd, 0.0);
    vec2 d2  = abs(q) - (hs - r);
    vec2 sg  = vec2(q.x >= 0.0 ? 1.0 : -1.0, q.y >= 0.0 ? 1.0 : -1.0);
    vec2 m   = max(d2, 0.0);
    vec2 g   = (length(m) > 1e-4) ? normalize(m) * sg
                                  : ((d2.x > d2.y) ? vec2(sg.x, 0.0) : vec2(0.0, sg.y));

    float ref  = clamp(u_refraction, 0.0, 1.0);
    float dispAmt = clamp(u_dispersion, 0.0, 1.0);

    // ── Quartic convex squircle bezel -> surface normal -> Snell's Law (n=1.5) ──
    float bz    = min(min(hs.x, hs.y) * 0.55, mix(10.0, 32.0, ref));
    float u     = clamp(t / max(bz, 1.0), 0.0, 1.0);
    float om    = 1.0 - u;
    float om4   = om * om * om * om;
    float slope = (om * om * om) / pow(max(1.0 - om4, 1e-3), 0.75);
    slope = min(slope, 7.0);
    vec3 n  = normalize(vec3(g * slope, 1.0));
    vec3 rd = refract(vec3(0.0, 0.0, -1.0), n, 1.0 / 1.5);

    vec3 col;
    float alpha;

    if (u_hasSrc > 0.5) {
        // Real lateral pixel displacement + gentle slab lens magnification!
        float thickness = mix(4.0, 42.0, ref);
        vec2 disp = rd.xy / max(-rd.z, 0.2) * thickness;
        float magnify = 0.045 * ref;
        vec2 ps = vec2(p.x, (p.y - hs.y) * (1.0 - magnify) + hs.y);

        // Crisper refraction right along the curved bezel, smoother frost in the center
        float rad = max(u_blurPx, 0.0) * mix(0.32, 1.0, smoothstep(0.0, bz, t));
        col = blurredDisp(ps, disp, dispAmt * 0.42, rad);

        // Vibrancy boost + adaptive luminance tint (MacShell Tahoe formula)
        float l = dot(col, vec3(0.2126, 0.7152, 0.0722));
        col = mix(vec3(l), col, 1.32);
        float lw = smoothstep(0.30, 0.80, l);
        float adapt = mix(0.78, 1.25, mix(1.0 - lw, lw, u_dark));
        col = mix(col, u_tintColor.rgb, clamp(u_tintAlpha * adapt, 0.0, 0.92));
        col += mix(0.045, 0.018, u_dark);

        // Soft top-down light lift
        float ty = clamp((q.y + hs.y) / max(u_size.y, 1.0), 0.0, 1.0);
        col += (1.0 - ty) * mix(0.042, 0.032, u_dark);
        alpha = 1.0;
    } else {
        // Translucent fallback when no backdrop texture is bound (e.g. popups over apps)
        float fresnel = pow(1.0 - clamp(n.z, 0.0, 1.0), 2.0);
        col = u_tintColor.rgb;
        float ty = clamp((q.y + hs.y) / max(u_size.y, 1.0), 0.0, 1.0);
        col += (1.0 - ty) * (0.04 + 0.05 * ref) + vec3(fresnel * 0.14 * ref);
        alpha = clamp(u_tintAlpha + 0.12 * fresnel * ref, 0.0, 0.96);
    }

    // ── MacShell measured Tahoe top-left directional specular rim ──
    vec3 rimCol = mix(vec3(0.97, 0.99, 1.0), clamp(col * 1.45 + 0.18, 0.0, 1.0), 0.55);
    vec2  L      = normalize(vec2(-0.55, -0.83));
    float facing = dot(g, L);
    float spec   = pow(max(facing, 0.0), 1.6) + 0.55 * pow(max(-facing, 0.0), 2.2);
    float hair   = exp(-t / 1.15);
    float wide   = exp(-t / 5.5);
    float rimStr = clamp(u_glowWeight, 0.0, 1.0) * 1.95;
    float edgeHi = (hair * (0.20 + 0.80 * spec) + wide * 0.12 * (0.30 + spec)) * rimStr;
    col += edgeHi * rimCol;

    // ── Surface-tension meniscus highlight inside the curved bezel ──
    float cl  = clamp(u_cornerLight, 0.0, 1.0);
    float mx  = (t - bz * 0.48) / (bz * 0.20 + 1.0);
    float men = exp(-(mx * mx));
    col += men * (0.09 + 0.10 * cl) * (0.35 + spec) * rimStr * rimCol;

    // ── Tahoe Corner-Light border (bright TL/BR, fading cleanly at TR/BL) ──
    if (cl > 0.01) {
        float rw   = 1.3;
        float ring = 1.0 - smoothstep(rw * 0.5, rw * 0.5 + 1.0, t);
        float glow = exp(-t / (rw * 2.4)) * 0.30;
        float fall = max(r * 3.0, 28.0);
        float wTR  = pow(clamp(1.0 - length(q - vec2( hs.x, -hs.y)) / fall, 0.0, 1.0), 1.2);
        float wBL  = pow(clamp(1.0 - length(q - vec2(-hs.x,  hs.y)) / fall, 0.0, 1.0), 1.2);
        float cw   = 1.0 - max(wTR, wBL);
        vec3 ringCol = clamp(col * 1.85 + 0.24, 0.0, 1.0);
        col = mix(col, ringCol, clamp((ring + glow) * cw * cl * 0.72, 0.0, 0.85));
    }

    // ── Triangular-distribution monochrome optical frost grain ──
    float gn = hash12(gl_FragCoord.xy) + hash12(gl_FragCoord.xy * 1.7 + 17.0) - 1.0;
    col += vec3(gn * clamp(u_noise, 0.0, 0.18));

    col = clamp(col, 0.0, 1.0);
    fragColor = vec4(col * alpha, alpha) * cov * qt_Opacity;
}
