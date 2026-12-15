#version 440
// Winmarchy Liquid Glass Shader — synthesizing OverShifted/LiquidGlass (squircle SDF)
// and 0-ss/MacShell (macOS Tahoe quartic bezel normal, Snell's Law refraction,
// top-left directional specular hairline + pooled glow, surface-tension meniscus,
// corner-light border, and triangular-distribution monochrome optical grain).

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 u_size;          // Item size in px
    float u_radius;       // Corner radius in px
    float u_power;        // Squircle exponent (2.0..5.0)
    float u_refraction;   // Bezel thickness & Snell lensing (0..1)
    float u_glowWeight;   // Specular rim & hairline intensity (0..0.60)
    float u_noise;        // Triangular monochrome optical grain (0..0.15)
    float u_tintAlpha;    // Base glass tint opacity (0.08..0.72)
    float u_cornerLight;  // Tahoe corner-light & meniscus intensity (0..1)
    vec4 u_tintColor;     // Base theme surface color
    vec4 u_accentColor;   // Theme accent for chromatic bezel dispersion
};

float roundBox(vec2 q, vec2 hs, float r) {
    vec2 d = abs(q) - (hs - r);
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}

// Smooth superellipse-blended rounded rect SDF
float sdSquircleBox(vec2 p, vec2 hs, float r, float power) {
    float cr = min(r, min(hs.x, hs.y));
    if (cr <= 0.5) {
        return roundBox(p, hs, 0.0);
    }
    vec2 inner = max(hs - vec2(cr), vec2(0.0));
    vec2 q = max(abs(p) - inner, vec2(0.0)) / cr;
    float n = clamp(power, 1.8, 6.0);
    float norm = pow(pow(q.x, n) + pow(q.y, n) + 1e-6, 1.0 / n);
    vec2 inside = abs(p) - hs;
    float dInside = min(max(inside.x, inside.y), 0.0);
    float dCorner = (norm - 1.0) * cr;
    return (q.x > 0.0 && q.y > 0.0) ? dCorner : dInside;
}

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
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

    // Distance inward from edge + outward edge normal direction (MacShell exact method)
    float t  = max(-sd, 0.0);
    vec2 d2  = abs(q) - (hs - r);
    vec2 sg  = vec2(q.x >= 0.0 ? 1.0 : -1.0, q.y >= 0.0 ? 1.0 : -1.0);
    vec2 m   = max(d2, 0.0);
    vec2 g   = (length(m) > 1e-4) ? normalize(m) * sg
                                  : ((d2.x > d2.y) ? vec2(sg.x, 0.0) : vec2(0.0, sg.y));

    float ref = clamp(u_refraction, 0.0, 1.0);

    // ── Quartic convex squircle bezel -> surface normal -> Snell's Law (n=1.5) ──
    float bz    = mix(8.0, 26.0, ref);
    float u     = clamp(t / bz, 0.0, 1.0);
    float om    = 1.0 - u;
    float om4   = om * om * om * om;
    float slope = (om * om * om) / pow(max(1.0 - om4, 1e-3), 0.75);
    slope = min(slope, 7.0);
    vec3 n  = normalize(vec3(g * slope, 1.0));
    vec3 rd = refract(vec3(0.0, 0.0, -1.0), n, 1.0 / 1.5);

    // Optical Fresnel & refractive bezel curvature brightness
    float fresnel = pow(1.0 - clamp(n.z, 0.0, 1.0), 2.0);
    float bendMag = length(rd.xy) * ref;

    // ── Base glass body + subtle top-down dome lift (clear Tahoe glass, not smoked) ──
    vec3 col = u_tintColor.rgb;
    float ty = clamp((q.y + hs.y) / max(u_size.y, 1.0), 0.0, 1.0);
    col += (1.0 - ty) * (0.032 + 0.055 * ref);
    col -= ty * (0.015 + 0.025 * ref);

    // Subtle chromatic bezel dispersion (accent-harmonized light bending along curved rim)
    vec3 prismCol = mix(vec3(0.96, 0.98, 1.0), clamp(u_accentColor.rgb * 1.25 + 0.22, 0.0, 1.0), 0.28);
    col += prismCol * (fresnel * 0.14 * ref + bendMag * 0.09);

    // ── MacShell measured Tahoe top-left directional specular rim ──
    vec2  L      = normalize(vec2(-0.55, -0.83));
    float facing = dot(g, L);
    float spec   = pow(max(facing, 0.0), 1.6) + 0.55 * pow(max(-facing, 0.0), 2.2);
    float hair   = exp(-t / 1.15);
    float wide   = exp(-t / 5.2);
    float rimStr = clamp(u_glowWeight, 0.0, 1.0) * 1.85;
    float edgeHi = (hair * (0.18 + 0.78 * spec) + wide * 0.11 * (0.30 + spec)) * rimStr;
    col += edgeHi * prismCol;

    // ── Surface-tension meniscus: soft secondary liquid highlight inside the bezel ──
    float cl  = clamp(u_cornerLight, 0.0, 1.0);
    float mx  = (t - bz * 0.50) / (bz * 0.20 + 1.0);
    float men = exp(-(mx * mx));
    col += men * (0.08 + 0.10 * cl) * (0.35 + spec) * rimStr * prismCol;

    // ── Tahoe Corner-Light border (bright around TL/BR, gracefully fading at TR & BL) ──
    if (cl > 0.01) {
        float rw   = 1.25;
        float ring = 1.0 - smoothstep(rw * 0.5, rw * 0.5 + 1.0, t);
        float glow = exp(-t / (rw * 2.4)) * 0.28;
        float fall = max(r * 3.0, 28.0);
        float wTR  = pow(clamp(1.0 - length(q - vec2( hs.x, -hs.y)) / fall, 0.0, 1.0), 1.2);
        float wBL  = pow(clamp(1.0 - length(q - vec2(-hs.x,  hs.y)) / fall, 0.0, 1.0), 1.2);
        float cw   = 1.0 - max(wTR, wBL);
        vec3 ringCol = mix(vec3(0.95, 0.97, 1.0), clamp(u_accentColor.rgb * 1.15 + 0.35, 0.0, 1.0), 0.25);
        col = mix(col, ringCol, clamp((ring + glow) * cw * cl * 0.65, 0.0, 0.75));
    }

    // ── Triangular-distribution monochrome optical frost grain (MacShell) ──
    float gn = hash12(gl_FragCoord.xy) + hash12(gl_FragCoord.xy * 1.7 + 17.0) - 1.0;
    col += vec3(gn * clamp(u_noise, 0.0, 0.20));

    float alpha = clamp(
        u_tintAlpha
        + 0.11 * fresnel * ref
        + 0.28 * hair * rimStr
        + 0.12 * cl * (1.0 - smoothstep(0.6, 1.8, t)),
        0.0,
        0.99
    );

    col = clamp(col, 0.0, 1.0);
    fragColor = vec4(col * alpha, alpha) * cov * qt_Opacity;
}
