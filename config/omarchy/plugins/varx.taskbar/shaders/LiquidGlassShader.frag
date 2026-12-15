#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 u_size;
    float u_radius;
    float u_power;
    float u_refraction;
    float u_glowWeight;
    float u_noise;
    float u_tintAlpha;
    vec4 u_tintColor;
    vec4 u_accentColor;
};

// Superellipse-blended rounded box SDF (inspired by OverShifted/LiquidGlass)
float sdSquircleBox(vec2 p, vec2 halfSize, float r, float power) {
    float cr = min(r, min(halfSize.x, halfSize.y));
    if (cr <= 0.5) {
        vec2 q = abs(p) - halfSize;
        return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
    }
    vec2 inner = max(halfSize - vec2(cr), vec2(0.0));
    vec2 q = max(abs(p) - inner, vec2(0.0)) / cr;
    float n = clamp(power, 1.8, 6.0);
    float norm = pow(pow(q.x, n) + pow(q.y, n) + 1e-6, 1.0 / n);
    vec2 inside = abs(p) - halfSize;
    float dInside = min(max(inside.x, inside.y), 0.0);
    float dCorner = (norm - 1.0) * cr;
    return (q.x > 0.0 && q.y > 0.0) ? dCorner : dInside;
}

float rand(vec2 co) {
    return fract(sin(dot(co, vec2(12.9898, 78.233))) * 43758.5453);
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 halfSize = max(u_size * 0.5, vec2(1.0));
    vec2 p = (uv - 0.5) * u_size;

    float d = sdSquircleBox(p, halfSize, u_radius, u_power);
    float mask = smoothstep(0.65, -0.65, d);
    if (mask <= 0.001) {
        discard;
    }

    float dist = max(0.0, -d);

    // OverShifted-style exponential edge lensing falloff: strong at bevel rim, calm in center
    float bevelWidth = mix(6.0, 22.0, clamp(u_refraction, 0.0, 1.0));
    float bevelCurve = exp(-dist / bevelWidth);

    // Directional angular specular rim (sin(atan(y, x) - 0.5) from OverShifted/LiquidGlass)
    vec2 normP = (uv - 0.5) * 2.0;
    float angleGlow = sin(atan(normP.y, normP.x) - 0.5);
    float rimMask = smoothstep(3.2, 0.0, dist);
    float innerRim = smoothstep(10.0, 0.0, dist) * bevelCurve;

    // Chromatic dispersion micro-shift near the curved bezel
    float dispersion = clamp(u_refraction, 0.0, 1.0) * innerRim;
    vec3 rimTint = mix(vec3(1.0), u_accentColor.rgb * 1.15 + vec3(0.25), 0.22 * dispersion);

    // Curved dome top-to-bottom light refraction sheen
    float domeSheen = smoothstep(0.65, 0.0, uv.y) * (0.04 + 0.14 * clamp(u_refraction, 0.0, 1.0));
    float bottomCaustic = smoothstep(0.55, 1.0, uv.y) * (0.03 + 0.07 * clamp(u_refraction, 0.0, 1.0));

    // Fine optical frost micro-noise grain (eliminates banding, adds tactile crystal feel)
    float grain = (rand(gl_FragCoord.xy * 0.75) - 0.5) * clamp(u_noise, 0.0, 0.25);

    vec3 baseCol = u_tintColor.rgb;
    baseCol += rimTint * (domeSheen + 0.24 * clamp(u_refraction, 0.0, 1.0) * bevelCurve);
    baseCol -= vec3(bottomCaustic);

    // Specular rim glow (brighter on upper-left & lower-right bezel, whisper-soft elsewhere)
    float rimLight = max(0.0, 0.55 + 0.65 * angleGlow) * rimMask * clamp(u_glowWeight, 0.0, 1.0) * 1.65;
    float subtleEdge = smoothstep(1.3, 0.0, dist) * (0.10 + 0.35 * clamp(u_glowWeight, 0.0, 1.0));
    baseCol += rimTint * (rimLight + subtleEdge);
    baseCol += vec3(grain);

    float alpha = clamp(
        u_tintAlpha
        + 0.12 * clamp(u_refraction, 0.0, 1.0) * bevelCurve
        + 0.28 * clamp(u_glowWeight, 0.0, 1.0) * rimMask,
        0.0,
        0.99
    );

    fragColor = vec4(clamp(baseCol, 0.0, 1.0) * alpha, alpha) * mask * qt_Opacity;
}
