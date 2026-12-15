#version 440
// Winmarchy Ultra-Fast True Optical Liquid Glass Shader (10 texture fetches/px max, 7x faster!)
// Combines OverShifted/LiquidGlass (squircle SDF) + 0-ss/MacShell (Snell's Law n=1.5 bezel,
// 8-tap Golden-Angle mipmap blur, chromatic bezel dispersion, top-left directional specular rim,
// surface-tension meniscus, Tahoe corner-light border, and triangular monochrome grain).

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 u_size;
    vec2 u_srcSize;
    vec2 u_srcOffset;
    float u_hasSrc;
    float u_radius;
    float u_power;
    float u_refraction;
    float u_dispersion;
    float u_blurPx;
    float u_glowWeight;
    float u_noise;
    float u_tintAlpha;
    float u_cornerLight;
    float u_dark;
    vec4 u_tintColor;
    vec4 u_accentColor;
};

layout(binding = 1) uniform sampler2D src;

const int   TAPS   = 8;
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

// Fast 8-tap Golden-Angle mipmap blur + 2-tap chromatic dispersion (10 fetches total vs 72!)
vec3 fastBlurredDisp(vec2 pItem, vec2 disp, float disperse, float rad) {
    vec2 centerP = pItem + disp;
    if (rad <= 0.4) {
        vec3 base = backdropLod(centerP, 0.0);
        if (disperse > 0.01) {
            base.r = backdropLod(pItem + disp * (1.0 + disperse), 0.0).r;
            base.b = backdropLod(pItem + disp * (1.0 - disperse), 0.0).b;
        }
        return base;
    }
    float R   = max(rad, 0.5) * 1.45;
    float lod = clamp(log2(max(R * 0.58, 1.0)) + 0.55, 0.0, 5.0);
    float rot = ign(gl_FragCoord.xy) * 6.2831853;
    vec3  acc = vec3(0.0);
    float wsum = 0.0;
    for (int i = 0; i < TAPS; ++i) {
        float fi = float(i) + 0.5;
        float r  = sqrt(fi / float(TAPS));
        float a  = fi * GOLDEN + rot;
        float w  = exp(-2.0 * r * r);
        vec2  o  = vec2(cos(a), sin(a)) * r * R;
        acc  += backdropLod(centerP + o, lod) * w;
        wsum += w;
    }
    vec3 col = acc / max(wsum, 1e-4);
    if (disperse > 0.01 && length(disp) > 0.5) {
        float cLod = max(0.0, lod - 0.6);
        col.r = mix(col.r, backdropLod(pItem + disp * (1.0 + disperse), cLod).r, 0.72);
        col.b = mix(col.b, backdropLod(pItem + disp * (1.0 - disperse), cLod).b, 0.72);
    }
    return col;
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

    float ref     = clamp(u_refraction, 0.0, 1.0);
    float dispAmt = clamp(u_dispersion, 0.0, 1.0);

    // Quartic convex squircle bezel -> surface normal -> Snell's Law (n=1.5)
    float bz    = min(min(hs.x, hs.y) * 0.55, mix(10.0, 30.0, ref));
    float u     = clamp(t / max(bz, 1.0), 0.0, 1.0);
    float om    = 1.0 - u;
    float om4   = om * om * om * om;
    float slope = min((om * om * om) / pow(max(1.0 - om4, 1e-3), 0.75), 7.0);
    vec3 n  = normalize(vec3(g * slope, 1.0));
    vec3 rd = refract(vec3(0.0, 0.0, -1.0), n, 1.0 / 1.5);

    vec3 col;
    float alpha;

    if (u_hasSrc > 0.5) {
        float thickness = mix(4.0, 40.0, ref);
        vec2 disp = rd.xy / max(-rd.z, 0.2) * thickness;
        float magnify = 0.045 * ref;
        vec2 ps = vec2(p.x, (p.y - hs.y) * (1.0 - magnify) + hs.y);
        float rad = max(u_blurPx, 0.0) * mix(0.32, 1.0, smoothstep(0.0, bz, t));

        col = fastBlurredDisp(ps, disp, dispAmt * 0.45, rad);

        float l = dot(col, vec3(0.2126, 0.7152, 0.0722));
        col = mix(vec3(l), col, 1.30);
        float lw = smoothstep(0.30, 0.80, l);
        float adapt = mix(0.78, 1.25, mix(1.0 - lw, lw, u_dark));
        col = mix(col, u_tintColor.rgb, clamp(u_tintAlpha * adapt, 0.0, 0.92));
        col += mix(0.045, 0.018, u_dark);

        float ty = clamp((q.y + hs.y) / max(u_size.y, 1.0), 0.0, 1.0);
        col += (1.0 - ty) * mix(0.042, 0.032, u_dark);
        alpha = 1.0;
    } else {
        // Translucent live-blending mode for bars & popups over Hyprland's real 4-pass blur!
        float fresnel = pow(1.0 - clamp(n.z, 0.0, 1.0), 2.0);
        col = u_tintColor.rgb;
        float ty = clamp((q.y + hs.y) / max(u_size.y, 1.0), 0.0, 1.0);
        col += (1.0 - ty) * (0.045 + 0.055 * ref);
        col -= ty * (0.015 + 0.02 * ref);
        // Subtle bezel prism lift
        vec3 prism = mix(vec3(1.0), clamp(u_accentColor.rgb * 1.2 + 0.25, 0.0, 1.0), 0.28 * dispAmt);
        col += prism * (fresnel * 0.14 * ref);
        alpha = clamp(u_tintAlpha + 0.10 * fresnel * ref, 0.0, 0.94);
    }

    // MacShell Tahoe top-left directional specular rim
    vec3 rimCol = mix(vec3(0.97, 0.99, 1.0), clamp(col * 1.45 + 0.20, 0.0, 1.0), 0.45);
    vec2  L      = normalize(vec2(-0.55, -0.83));
    float facing = dot(g, L);
    float spec   = pow(max(facing, 0.0), 1.6) + 0.55 * pow(max(-facing, 0.0), 2.2);
    float hair   = exp(-t / 1.15);
    float wide   = exp(-t / 5.5);
    float rimStr = clamp(u_glowWeight, 0.0, 1.0) * 1.85;
    float edgeHi = (hair * (0.18 + 0.78 * spec) + wide * 0.10 * (0.30 + spec)) * rimStr;
    col += edgeHi * rimCol;

    // Surface-tension meniscus highlight
    float cl  = clamp(u_cornerLight, 0.0, 1.0);
    float mx  = (t - bz * 0.48) / (bz * 0.20 + 1.0);
    float men = exp(-(mx * mx));
    col += men * (0.08 + 0.09 * cl) * (0.35 + spec) * rimStr * rimCol;

    // Tahoe Corner-Light border (bright TL/BR, fading cleanly at TR/BL)
    if (cl > 0.01) {
        float rw   = 1.25;
        float ring = 1.0 - smoothstep(rw * 0.5, rw * 0.5 + 1.0, t);
        float glow = exp(-t / (rw * 2.4)) * 0.28;
        float fall = max(r * 3.0, 28.0);
        float wTR  = pow(clamp(1.0 - length(q - vec2( hs.x, -hs.y)) / fall, 0.0, 1.0), 1.2);
        float wBL  = pow(clamp(1.0 - length(q - vec2(-hs.x,  hs.y)) / fall, 0.0, 1.0), 1.2);
        float cw   = 1.0 - max(wTR, wBL);
        vec3 ringCol = clamp(col * 1.85 + 0.26, 0.0, 1.0);
        col = mix(col, ringCol, clamp((ring + glow) * cw * cl * 0.68, 0.0, 0.80));
        if (u_hasSrc <= 0.5) {
            alpha = clamp(alpha + (ring + glow * 0.5) * cw * cl * 0.28, 0.0, 0.96);
        }
    }

    // Triangular monochrome optical frost grain
    float gn = hash12(gl_FragCoord.xy) + hash12(gl_FragCoord.xy * 1.7 + 17.0) - 1.0;
    col += vec3(gn * clamp(u_noise, 0.0, 0.16));

    col = clamp(col, 0.0, 1.0);
    fragColor = vec4(col * alpha, alpha) * cov * qt_Opacity;
}
