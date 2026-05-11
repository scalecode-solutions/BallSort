#include <metal_stdlib>
using namespace metal;

// Procedural glass shader for the tube body. Renders a vertical column with:
//   - a left-edge specular streak (the "wet" highlight on the cylinder),
//   - a soft right-edge gradient (the back of the glass darkening into shadow),
//   - top/bottom rim highlights,
//   - a faint inner sheen across the whole face.
//
// Designed to be drawn on top of (or as a tint inside) a clipped rounded
// rectangle representing the tube wall. The shader expects to be applied via
// `.colorEffect`; the incoming color contributes the global tube tint.

[[ stitchable ]]
half4 glassTube(float2 position, half4 color, float2 size) {
    float2 uv = position / max(size, float2(1.0));
    float x = uv.x;
    float y = uv.y;

    // Left specular streak — narrow Gaussian centered at x≈0.22.
    float leftHL = exp(-pow((x - 0.22) * 6.0, 2.0)) * 0.55;
    // Subtler right specular at x≈0.85, for the bezel of the cylinder.
    float rightHL = exp(-pow((x - 0.85) * 8.0, 2.0)) * 0.28;
    // Back-of-cylinder gradient: darker on the far right edge.
    float backShade = smoothstep(0.70, 1.00, x) * 0.35;
    // Top rim glow.
    float topRim = exp(-pow(y * 8.0, 2.0)) * 0.50;
    // Bottom rim darkening (where the tube floor meets the wall).
    float bottomShade = smoothstep(0.85, 1.0, y) * 0.40;

    half3 tint = color.rgb;
    // Base glass body is mostly transparent — let `colorEffect` use the
    // incoming color as the tint, layered with highlights/shadows.
    half3 lit = tint;
    lit += half3(leftHL) * half3(0.95, 0.98, 1.00);
    lit += half3(rightHL) * half3(0.75, 0.85, 0.95);
    lit += half3(topRim) * half3(0.80, 0.88, 0.98);
    lit -= half3(backShade) * half3(0.50, 0.55, 0.60);
    lit -= half3(bottomShade) * half3(0.30, 0.35, 0.42);

    // Compose alpha from the original color plus the highlight intensity so
    // the highlights add visible brightness even on a transparent tube.
    half hlAlpha = half(max(max(leftHL, rightHL), max(topRim, 0.0)));
    half outA = max(color.a, hlAlpha * 0.55h);
    return half4(lit, outA);
}
