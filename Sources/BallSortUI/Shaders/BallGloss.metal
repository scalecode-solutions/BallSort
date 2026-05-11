#include <metal_stdlib>
using namespace metal;

// Shades a circular ball as a glossy dome (faux-3D Lambert + specular).
// Applied via SwiftUI `.colorEffect` to a Circle filled with the ball's tint.
// Pixels outside the inscribed circle become transparent so the tube glass
// behind shows through cleanly.

[[ stitchable ]]
half4 ballGloss(float2 position, half4 color, float2 size) {
    float2 center = size * 0.5;
    float radius = min(size.x, size.y) * 0.5;
    float2 d = (position - center) / radius;
    float r2 = dot(d, d);
    if (r2 > 1.0) {
        return half4(0.0);
    }
    float z = sqrt(max(0.0, 1.0 - r2));
    float3 normal = normalize(float3(d.x, d.y, z));

    // Top-left key light; modern ball-sort apps use this orientation.
    float3 lightDir = normalize(float3(-0.40, -0.55, 0.75));
    float lambert = max(dot(normal, lightDir), 0.0);
    float spec = pow(lambert, 32.0);

    // Bright pinpoint specular slightly up-left of center.
    float2 highlightCenter = float2(-0.30, -0.40);
    float hd = length(d - highlightCenter);
    float pinpoint = exp(-hd * hd * 14.0) * 0.65;

    // Soft rim highlight where the dome curls away from the camera.
    float rim = pow(1.0 - z, 2.5) * 0.30;

    half3 base = color.rgb;
    half3 lit = base * half(0.32 + 0.62 * lambert)
              + half3(spec * 0.55)
              + half3(pinpoint)
              + base * half(rim * 0.25);

    // Slight darkening at the very edge to fake a contact shadow.
    float edge = smoothstep(0.92, 1.0, sqrt(r2));
    lit *= half(1.0 - edge * 0.30);

    half alpha = color.a * half(1.0 - smoothstep(0.985, 1.0, sqrt(r2)));
    return half4(lit, alpha);
}
